import { getPool } from '../database/pool.js';
import { computeAssistantSnapshot, type AssistantFinancialSnapshot } from './analyticsService.js';
import { resolveUserCategory } from './categoryService.js';
import { upsertFinancialMemory } from './memoryService.js';
import { generateAssistantReply } from './openaiService.js';
import { normalizeArabicPhrase } from '../utils/arabicParser.js';

export interface AssistantMessageDTO {
  id: string;
  role: 'user' | 'assistant';
  content: string;
  computedMetrics: AssistantFinancialSnapshot | null;
  createdAt: string;
}

export async function listConversationHistory(
  userId: string,
  limit: number = 50
): Promise<AssistantMessageDTO[]> {
  const res = await getPool().query<{
    id: string;
    role: 'user' | 'assistant';
    content: string;
    computed_metrics: AssistantFinancialSnapshot | null;
    created_at: Date;
  }>(
    `SELECT id, role, content, computed_metrics, created_at
     FROM ai_conversations
     WHERE user_id = $1
     ORDER BY created_at ASC
     LIMIT $2`,
    [userId, Math.min(Math.max(limit, 1), 100)]
  );

  return res.rows.map((r) => ({
    id: r.id,
    role: r.role,
    content: r.content,
    computedMetrics: r.computed_metrics,
    createdAt: r.created_at.toISOString(),
  }));
}

export async function clearConversationHistory(userId: string): Promise<void> {
  await getPool().query('DELETE FROM ai_conversations WHERE user_id = $1', [userId]);
}

/**
 * Detects explicit user instructions teaching the financial memory, e.g.:
 * "مطعم أبو علي يصنف ضمن المطاعم" or "تذكر أن كوفي بغداد ضمن الترفيه"
 */
async function tryLearnMemoryFromMessage(userId: string, message: string): Promise<string | null> {
  const pattern = /(?:تذكر\s+(?:ان|أن)\s+)?(?:كلمة\s+)?[«"']?(.+?)[»"']?\s+(?:يصنف|تصنف|تتبع|يتبع|يندرج|تندرج|صنفه|صنفها)?\s*(?:ضمن|تحت|في\s+تصنيف)\s+[«"']?(.+?)[»"']?[.!؟]?$/;
  const match = message.trim().match(pattern);
  if (!match) return null;

  const phrase = match[1].replace(/^(ان|أن|كلمة)\s+/i, '').trim();
  const targetCategory = match[2].trim();
  if (phrase.length < 2 || targetCategory.length < 2) return null;

  const isIncomeHint = /(راتب|دخل|ايراد|إيراد|عمل|ارباح|أرباح)/.test(normalizeArabicPhrase(targetCategory));
  const resolved = await resolveUserCategory(userId, targetCategory, isIncomeHint ? 'income' : 'expense');

  await upsertFinancialMemory(userId, {
    memoryType: 'merchant_category',
    keyPhrase: phrase,
    valueJson: {
      categoryId: resolved.id,
      categoryName: resolved.nameAr,
      type: resolved.type,
    },
    confidence: 1.0,
  });

  return `تم حفظ ذلك في ذاكرتك المالية الخاصة. من الآن فصاعداً سأصنّف «${phrase}» تلقائياً ضمن «${resolved.nameAr}».`;
}

export async function sendAssistantMessage(
  userId: string,
  message: string
): Promise<{
  userMessage: AssistantMessageDTO;
  assistantMessage: AssistantMessageDTO;
  usedAIModel: string;
}> {
  const pool = getPool();
  const cleanMessage = message.trim();

  // Fetch recent conversation context
  const history = await listConversationHistory(userId, 12);

  // Store user message
  const userMsgRes = await pool.query<{ id: string; created_at: Date }>(
    `INSERT INTO ai_conversations (user_id, role, content)
     VALUES ($1, 'user', $2)
     RETURNING id, created_at`,
    [userId, cleanMessage]
  );

  // 1. Check if user is teaching a financial memory rule
  const memoryConfirmation = await tryLearnMemoryFromMessage(userId, cleanMessage);

  // 2. Compute 100% programmatic real-data snapshot from PostgreSQL
  const snapshot = await computeAssistantSnapshot(userId, cleanMessage);

  // 3. Generate verified reply
  const { reply, usedAIModel } = await generateAssistantReply({
    question: cleanMessage,
    snapshot,
    recentHistory: history.map((h) => ({ role: h.role, content: h.content })),
    learnedMemoryConfirmation: memoryConfirmation,
  });

  // 4. Store assistant message with verified computed_metrics
  const assistantMsgRes = await pool.query<{ id: string; created_at: Date }>(
    `INSERT INTO ai_conversations (user_id, role, content, computed_metrics)
     VALUES ($1, 'assistant', $2, $3::jsonb)
     RETURNING id, created_at`,
    [userId, reply, JSON.stringify(snapshot)]
  );

  return {
    userMessage: {
      id: userMsgRes.rows[0].id,
      role: 'user',
      content: cleanMessage,
      computedMetrics: null,
      createdAt: userMsgRes.rows[0].created_at.toISOString(),
    },
    assistantMessage: {
      id: assistantMsgRes.rows[0].id,
      role: 'assistant',
      content: reply,
      computedMetrics: snapshot,
      createdAt: assistantMsgRes.rows[0].created_at.toISOString(),
    },
    usedAIModel,
  };
}
