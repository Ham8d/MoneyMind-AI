import { getPool } from '../database/pool.js';
import { AppError } from '../middleware/errorHandler.js';
import { normalizeArabicPhrase } from '../utils/arabicParser.js';

export type MemoryType =
  | 'merchant_category'
  | 'category_preference'
  | 'correction'
  | 'amount_style'
  | 'recording_preference';

export interface FinancialMemoryDTO {
  id: string;
  memoryType: MemoryType;
  keyPhrase: string;
  valueJson: Record<string, unknown>;
  confidence: number;
  usageCount: number;
  lastUsedAt: string;
  createdAt: string;
}

interface MemoryRow {
  id: string;
  memory_type: MemoryType;
  key_phrase: string;
  value_json: Record<string, unknown>;
  confidence: string;
  usage_count: number;
  last_used_at: Date;
  created_at: Date;
}

function mapRow(row: MemoryRow): FinancialMemoryDTO {
  return {
    id: row.id,
    memoryType: row.memory_type,
    keyPhrase: row.key_phrase,
    valueJson: row.value_json,
    confidence: parseFloat(row.confidence),
    usageCount: row.usage_count,
    lastUsedAt: row.last_used_at.toISOString(),
    createdAt: row.created_at.toISOString(),
  };
}

/**
 * Strictly returns ONLY memories belonging to the authenticated userId.
 */
export async function listFinancialMemories(userId: string): Promise<FinancialMemoryDTO[]> {
  const res = await getPool().query<MemoryRow>(
    `SELECT id, memory_type, key_phrase, value_json, confidence, usage_count, last_used_at, created_at
     FROM financial_memories
     WHERE user_id = $1
     ORDER BY usage_count DESC, updated_at DESC`,
    [userId]
  );
  return res.rows.map(mapRow);
}

export async function upsertFinancialMemory(
  userId: string,
  input: {
    memoryType: MemoryType;
    keyPhrase: string;
    valueJson: Record<string, unknown>;
    confidence?: number;
  }
): Promise<FinancialMemoryDTO> {
  const cleanPhrase = input.keyPhrase.trim();
  if (cleanPhrase.length < 2) {
    throw new AppError(400, 'INVALID_MEMORY_KEY', 'العبارة المفتاحية قصيرة جداً');
  }

  const res = await getPool().query<MemoryRow>(
    `INSERT INTO financial_memories (user_id, memory_type, key_phrase, value_json, confidence, usage_count, last_used_at)
     VALUES ($1, $2, $3, $4::jsonb, $5, 1, NOW())
     ON CONFLICT (user_id, memory_type, key_phrase)
     DO UPDATE SET
       value_json = EXCLUDED.value_json,
       confidence = GREATEST(financial_memories.confidence, EXCLUDED.confidence),
       usage_count = financial_memories.usage_count + 1,
       last_used_at = NOW()
     RETURNING id, memory_type, key_phrase, value_json, confidence, usage_count, last_used_at, created_at`,
    [userId, input.memoryType, cleanPhrase, JSON.stringify(input.valueJson), input.confidence ?? 1.0]
  );
  return mapRow(res.rows[0]);
}

export async function deleteFinancialMemory(userId: string, memoryId: string): Promise<void> {
  const res = await getPool().query(
    'DELETE FROM financial_memories WHERE id = $1 AND user_id = $2 RETURNING id',
    [memoryId, userId]
  );
  if (res.rows.length === 0) {
    throw new AppError(404, 'MEMORY_NOT_FOUND', 'عنصر الذاكرة المالية غير موجود');
  }
}

export async function recordMemoryUsage(userId: string, memoryId: string): Promise<void> {
  await getPool().query(
    `UPDATE financial_memories
     SET usage_count = usage_count + 1, last_used_at = NOW()
     WHERE id = $1 AND user_id = $2`,
    [memoryId, userId]
  );
}

/**
 * Automatically learns from user edits when confirming voice-extracted drafts.
 */
export async function learnFromCorrection(
  userId: string,
  params: {
    phrase: string;
    categoryName: string;
    categoryId: string;
    type: 'expense' | 'income';
    currency: string;
    wasCorrection: boolean;
  }
): Promise<FinancialMemoryDTO | null> {
  const clean = params.phrase.trim();
  if (clean.length < 2) return null;

  return upsertFinancialMemory(userId, {
    memoryType: params.wasCorrection ? 'correction' : 'merchant_category',
    keyPhrase: clean,
    valueJson: {
      categoryName: params.categoryName,
      categoryId: params.categoryId,
      type: params.type,
      currency: params.currency,
      normalizedKey: normalizeArabicPhrase(clean),
    },
    confidence: 1.0,
  });
}
