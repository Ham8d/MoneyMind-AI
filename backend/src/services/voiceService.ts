import { getPool, withTransaction } from '../database/pool.js';
import { AppError } from '../middleware/errorHandler.js';
import { listCategories, resolveUserCategory } from './categoryService.js';
import { listFinancialMemories, learnFromCorrection, recordMemoryUsage } from './memoryService.js';
import { getUserSettings } from './settingsService.js';
import {
  extractTransactionsFromTranscript,
  transcribeAudioWithOpenAI,
} from './openaiService.js';
import { getTransactionById, type TransactionDTO } from './transactionService.js';

export interface VoiceDraftDTO {
  tempId: string;
  type: 'expense' | 'income';
  amount: number | null;
  currency: string;
  categoryId: string | null;
  categoryName: string;
  description: string;
  merchantName: string | null;
  transactionDate: string;
  confidence: number;
  matchedMemoryId: string | null;
}

export interface VoiceSessionDTO {
  id: string;
  transcript: string;
  languageDetected: string;
  drafts: VoiceDraftDTO[];
  needsClarification: boolean;
  clarificationQuestion: string | null;
  status: 'pending_review' | 'needs_clarification' | 'confirmed' | 'cancelled';
  durationSeconds: number | null;
  createdAt: string;
  confirmedAt: string | null;
}

async function buildEnrichedDrafts(
  userId: string,
  transcript: string
): Promise<{
  drafts: VoiceDraftDTO[];
  needsClarification: boolean;
  clarificationQuestion: string | null;
}> {
  const [settings, categories, memories] = await Promise.all([
    getUserSettings(userId),
    listCategories(userId),
    listFinancialMemories(userId),
  ]);

  const extracted = await extractTransactionsFromTranscript({
    transcript,
    defaultCurrency: settings.defaultCurrency,
    categories: categories.map((c) => ({ id: c.id, nameAr: c.nameAr, nameEn: c.nameEn, type: c.type })),
    memories: memories.map((m) => ({
      id: m.id,
      memoryType: m.memoryType,
      keyPhrase: m.keyPhrase,
      valueJson: m.valueJson,
    })),
  });

  const drafts: VoiceDraftDTO[] = [];
  for (let i = 0; i < extracted.drafts.length; i++) {
    const d = extracted.drafts[i];
    const resolvedCat = await resolveUserCategory(userId, d.categoryName, d.type);
    if (d.matchedMemoryId) {
      await recordMemoryUsage(userId, d.matchedMemoryId);
    }
    drafts.push({
      tempId: `draft-${i + 1}`,
      type: d.type,
      amount: d.amount,
      currency: d.currency || settings.defaultCurrency,
      categoryId: resolvedCat.id,
      categoryName: resolvedCat.nameAr,
      description: d.description,
      merchantName: d.merchantName,
      transactionDate: d.transactionDate,
      confidence: d.confidence,
      matchedMemoryId: d.matchedMemoryId ?? null,
    });
  }

  return {
    drafts,
    needsClarification: extracted.needsClarification,
    clarificationQuestion: extracted.clarificationQuestion,
  };
}

/**
 * Step 1 (Audio): Receives audio recording -> OpenAI Speech-to-Text -> AI extraction -> returns review session.
 * IMPORTANT: NEVER inserts into `transactions` until user explicitly confirms!
 */
export async function processVoiceAudioSession(
  userId: string,
  input: {
    audioBuffer: Buffer;
    filename: string;
    mimeType: string;
    durationSeconds?: number;
  }
): Promise<VoiceSessionDTO> {
  const { text, language } = await transcribeAudioWithOpenAI(
    input.audioBuffer,
    input.filename,
    input.mimeType
  );

  return createVoiceSessionFromTranscript(userId, text, language, input.durationSeconds);
}

/**
 * Step 1 (Transcript): Parses Arabic/Iraqi transcript -> stores pending review session (never auto-saves).
 */
export async function createVoiceSessionFromTranscript(
  userId: string,
  transcript: string,
  languageDetected: string = 'ar',
  durationSeconds?: number
): Promise<VoiceSessionDTO> {
  const { drafts, needsClarification, clarificationQuestion } = await buildEnrichedDrafts(
    userId,
    transcript
  );

  const status = needsClarification ? 'needs_clarification' : 'pending_review';

  const res = await getPool().query<{
    id: string;
    transcript: string;
    language_detected: string;
    extracted_drafts: VoiceDraftDTO[];
    needs_clarification: boolean;
    clarification_question: string | null;
    status: VoiceSessionDTO['status'];
    duration_seconds: string | null;
    created_at: Date;
    confirmed_at: Date | null;
  }>(
    `INSERT INTO voice_sessions
       (user_id, transcript, language_detected, extracted_drafts, needs_clarification, clarification_question, status, duration_seconds)
     VALUES ($1, $2, $3, $4::jsonb, $5, $6, $7, $8)
     RETURNING id, transcript, language_detected, extracted_drafts, needs_clarification, clarification_question, status, duration_seconds, created_at, confirmed_at`,
    [
      userId,
      transcript.trim(),
      languageDetected,
      JSON.stringify(drafts),
      needsClarification,
      clarificationQuestion,
      status,
      durationSeconds ?? null,
    ]
  );

  const row = res.rows[0];
  return {
    id: row.id,
    transcript: row.transcript,
    languageDetected: row.language_detected,
    drafts: row.extracted_drafts,
    needsClarification: row.needs_clarification,
    clarificationQuestion: row.clarification_question,
    status: row.status,
    durationSeconds: row.duration_seconds ? parseFloat(row.duration_seconds) : null,
    createdAt: row.created_at.toISOString(),
    confirmedAt: row.confirmed_at ? row.confirmed_at.toISOString() : null,
  };
}

/**
 * Allows the user to clarify an ambiguous amount or detail before confirmation.
 */
export async function clarifyVoiceSession(
  userId: string,
  sessionId: string,
  clarificationText: string
): Promise<VoiceSessionDTO> {
  const pool = getPool();
  const existing = await pool.query<{ id: string; transcript: string; status: string }>(
    'SELECT id, transcript, status FROM voice_sessions WHERE id = $1 AND user_id = $2',
    [sessionId, userId]
  );

  if (existing.rows.length === 0) {
    throw new AppError(404, 'VOICE_SESSION_NOT_FOUND', 'جلسة التسجيل الصوتي غير موجودة');
  }
  if (existing.rows[0].status === 'confirmed') {
    throw new AppError(409, 'SESSION_ALREADY_CONFIRMED', 'تم تأكيد هذه الجلسة مسبقاً');
  }

  const combinedTranscript = `${existing.rows[0].transcript} (${clarificationText.trim()})`;
  const { drafts, needsClarification, clarificationQuestion } = await buildEnrichedDrafts(
    userId,
    combinedTranscript
  );
  const status = needsClarification ? 'needs_clarification' : 'pending_review';

  const updated = await pool.query<{
    id: string;
    transcript: string;
    language_detected: string;
    extracted_drafts: VoiceDraftDTO[];
    needs_clarification: boolean;
    clarification_question: string | null;
    status: VoiceSessionDTO['status'];
    duration_seconds: string | null;
    created_at: Date;
    confirmed_at: Date | null;
  }>(
    `UPDATE voice_sessions
     SET transcript = $3,
         extracted_drafts = $4::jsonb,
         needs_clarification = $5,
         clarification_question = $6,
         status = $7
     WHERE id = $1 AND user_id = $2
     RETURNING id, transcript, language_detected, extracted_drafts, needs_clarification, clarification_question, status, duration_seconds, created_at, confirmed_at`,
    [
      sessionId,
      userId,
      combinedTranscript,
      JSON.stringify(drafts),
      needsClarification,
      clarificationQuestion,
      status,
    ]
  );

  const row = updated.rows[0];
  return {
    id: row.id,
    transcript: row.transcript,
    languageDetected: row.language_detected,
    drafts: row.extracted_drafts,
    needsClarification: row.needs_clarification,
    clarificationQuestion: row.clarification_question,
    status: row.status,
    durationSeconds: row.duration_seconds ? parseFloat(row.duration_seconds) : null,
    createdAt: row.created_at.toISOString(),
    confirmedAt: row.confirmed_at ? row.confirmed_at.toISOString() : null,
  };
}

export interface ApprovedDraftInput {
  type: 'expense' | 'income';
  amount: number;
  currency: string;
  categoryId?: string | null;
  categoryName?: string;
  description: string;
  merchantName?: string | null;
  transactionDate?: string;
  notes?: string | null;
  rememberMerchant?: boolean;
}

/**
 * Step 2: Explicit user confirmation saves approved transactions and updates personal financial memory.
 */
export async function confirmVoiceSession(
  userId: string,
  sessionId: string,
  approvedItems: ApprovedDraftInput[]
): Promise<{ sessionId: string; savedTransactions: TransactionDTO[]; learnedMemoriesCount: number }> {
  if (approvedItems.length === 0) {
    throw new AppError(400, 'NO_ITEMS_TO_CONFIRM', 'يجب اختيار عملية واحدة على الأقل للتأكيد والحفظ');
  }

  const pool = getPool();
  const sessionRes = await pool.query<{
    id: string;
    status: string;
    extracted_drafts: VoiceDraftDTO[];
  }>(
    'SELECT id, status, extracted_drafts FROM voice_sessions WHERE id = $1 AND user_id = $2',
    [sessionId, userId]
  );

  if (sessionRes.rows.length === 0) {
    throw new AppError(404, 'VOICE_SESSION_NOT_FOUND', 'جلسة التسجيل الصوتي غير موجودة');
  }
  if (sessionRes.rows[0].status === 'confirmed') {
    throw new AppError(409, 'SESSION_ALREADY_CONFIRMED', 'تم تأكيد هذه الجلسة وحفظ عملياتها مسبقاً');
  }

  const originalDrafts = sessionRes.rows[0].extracted_drafts ?? [];
  const createdIds: string[] = [];
  const memoryLearningTasks: Array<{
    phrase: string;
    categoryName: string;
    categoryId: string;
    type: 'expense' | 'income';
    currency: string;
    wasCorrection: boolean;
  }> = [];

  await withTransaction(async (client) => {
    for (let i = 0; i < approvedItems.length; i++) {
      const item = approvedItems[i];
      let resolvedCategoryId = item.categoryId ?? null;
      let resolvedCategoryName = item.categoryName ?? '';

      if (resolvedCategoryId) {
        const catRes = await client.query<{ id: string; name_ar: string }>(
          'SELECT id, name_ar FROM categories WHERE id = $1 AND user_id = $2',
          [resolvedCategoryId, userId]
        );
        if (catRes.rows.length === 0) {
          throw new AppError(400, 'INVALID_CATEGORY', 'أحد التصنيفات المختارة غير صالح');
        }
        resolvedCategoryName = catRes.rows[0].name_ar;
      } else if (item.categoryName) {
        const resolved = await resolveUserCategory(userId, item.categoryName, item.type);
        resolvedCategoryId = resolved.id;
        resolvedCategoryName = resolved.nameAr;
      }

      const inserted = await client.query<{ id: string }>(
        `INSERT INTO transactions
           (user_id, category_id, type, amount, currency, description, merchant_name, transaction_date, source, voice_session_id, notes)
         VALUES ($1, $2, $3, $4, $5, $6, $7, COALESCE($8::timestamptz, NOW()), 'voice', $9, $10)
         RETURNING id`,
        [
          userId,
          resolvedCategoryId,
          item.type,
          item.amount,
          item.currency.toUpperCase(),
          item.description.trim(),
          item.merchantName?.trim() ?? null,
          item.transactionDate ?? null,
          sessionId,
          item.notes?.trim() ?? null,
        ]
      );
      createdIds.push(inserted.rows[0].id);

      // Detect if user corrected category or explicitly wants to remember merchant/phrase
      const orig = originalDrafts[i];
      const categoryChanged =
        orig && resolvedCategoryId && orig.categoryId && orig.categoryId !== resolvedCategoryId;
      const keyPhrase = item.merchantName?.trim() || (categoryChanged ? item.description.trim() : '');

      if (resolvedCategoryId && resolvedCategoryName && keyPhrase.length >= 2 && (categoryChanged || item.rememberMerchant || item.merchantName)) {
        memoryLearningTasks.push({
          phrase: keyPhrase,
          categoryName: resolvedCategoryName,
          categoryId: resolvedCategoryId,
          type: item.type,
          currency: item.currency.toUpperCase(),
          wasCorrection: Boolean(categoryChanged),
        });
      }
    }

    await client.query(
      `UPDATE voice_sessions
       SET status = 'confirmed', confirmed_at = NOW()
       WHERE id = $1 AND user_id = $2`,
      [sessionId, userId]
    );
  });

  let learnedMemoriesCount = 0;
  for (const task of memoryLearningTasks) {
    const learned = await learnFromCorrection(userId, task);
    if (learned) learnedMemoriesCount++;
  }

  const savedTransactions = await Promise.all(
    createdIds.map((id) => getTransactionById(userId, id))
  );

  return {
    sessionId,
    savedTransactions,
    learnedMemoriesCount,
  };
}

export async function cancelVoiceSession(userId: string, sessionId: string): Promise<void> {
  const res = await getPool().query(
    `UPDATE voice_sessions
     SET status = 'cancelled'
     WHERE id = $1 AND user_id = $2 AND status <> 'confirmed'
     RETURNING id`,
    [sessionId, userId]
  );
  if (res.rows.length === 0) {
    throw new AppError(404, 'VOICE_SESSION_NOT_FOUND', 'جلسة التسجيل الصوتي غير موجودة أو تم تأكيدها');
  }
}

export async function listRecentVoiceSessions(userId: string, limit: number = 15): Promise<VoiceSessionDTO[]> {
  const res = await getPool().query<{
    id: string;
    transcript: string;
    language_detected: string;
    extracted_drafts: VoiceDraftDTO[];
    needs_clarification: boolean;
    clarification_question: string | null;
    status: VoiceSessionDTO['status'];
    duration_seconds: string | null;
    created_at: Date;
    confirmed_at: Date | null;
  }>(
    `SELECT id, transcript, language_detected, extracted_drafts, needs_clarification, clarification_question, status, duration_seconds, created_at, confirmed_at
     FROM voice_sessions
     WHERE user_id = $1
     ORDER BY created_at DESC
     LIMIT $2`,
    [userId, Math.min(Math.max(limit, 1), 50)]
  );

  return res.rows.map((row) => ({
    id: row.id,
    transcript: row.transcript,
    languageDetected: row.language_detected,
    drafts: row.extracted_drafts,
    needsClarification: row.needs_clarification,
    clarificationQuestion: row.clarification_question,
    status: row.status,
    durationSeconds: row.duration_seconds ? parseFloat(row.duration_seconds) : null,
    createdAt: row.created_at.toISOString(),
    confirmedAt: row.confirmed_at ? row.confirmed_at.toISOString() : null,
  }));
}
