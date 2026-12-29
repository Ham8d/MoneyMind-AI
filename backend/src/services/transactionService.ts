import { getPool } from '../database/pool.js';
import { AppError } from '../middleware/errorHandler.js';

export interface TransactionDTO {
  id: string;
  type: 'expense' | 'income';
  amount: number;
  currency: string;
  description: string;
  merchantName: string | null;
  transactionDate: string;
  source: 'voice' | 'manual';
  voiceSessionId: string | null;
  notes: string | null;
  category: {
    id: string;
    nameAr: string;
    nameEn: string;
    icon: string;
    colorHex: string;
  } | null;
  createdAt: string;
  updatedAt: string;
}

interface TransactionRow {
  id: string;
  type: 'expense' | 'income';
  amount: string;
  currency: string;
  description: string;
  merchant_name: string | null;
  transaction_date: Date;
  source: 'voice' | 'manual';
  voice_session_id: string | null;
  notes: string | null;
  category_id: string | null;
  cat_name_ar: string | null;
  cat_name_en: string | null;
  cat_icon: string | null;
  cat_color_hex: string | null;
  created_at: Date;
  updated_at: Date;
}

function mapRow(row: TransactionRow): TransactionDTO {
  return {
    id: row.id,
    type: row.type,
    amount: parseFloat(row.amount),
    currency: row.currency,
    description: row.description,
    merchantName: row.merchant_name,
    transactionDate: row.transaction_date.toISOString(),
    source: row.source,
    voiceSessionId: row.voice_session_id,
    notes: row.notes,
    category: row.category_id
      ? {
          id: row.category_id,
          nameAr: row.cat_name_ar ?? 'غير مصنف',
          nameEn: row.cat_name_en ?? 'Uncategorized',
          icon: row.cat_icon ?? 'tag.fill',
          colorHex: row.cat_color_hex ?? '#64748B',
        }
      : null,
    createdAt: row.created_at.toISOString(),
    updatedAt: row.updated_at.toISOString(),
  };
}

const SELECT_WITH_CATEGORY = `
  SELECT
    t.id, t.type, t.amount, t.currency, t.description, t.merchant_name,
    t.transaction_date, t.source, t.voice_session_id, t.notes,
    t.category_id, t.created_at, t.updated_at,
    c.name_ar AS cat_name_ar, c.name_en AS cat_name_en,
    c.icon AS cat_icon, c.color_hex AS cat_color_hex
  FROM transactions t
  LEFT JOIN categories c ON c.id = t.category_id AND c.user_id = t.user_id
`;

export async function listTransactions(
  userId: string,
  filters: {
    search?: string;
    type?: 'expense' | 'income';
    categoryId?: string;
    fromDate?: string;
    toDate?: string;
    limit?: number;
    offset?: number;
  } = {}
): Promise<{ items: TransactionDTO[]; total: number }> {
  const conditions: string[] = ['t.user_id = $1'];
  const params: unknown[] = [userId];

  if (filters.type) {
    params.push(filters.type);
    conditions.push(`t.type = $${params.length}`);
  }

  if (filters.categoryId) {
    params.push(filters.categoryId);
    conditions.push(`t.category_id = $${params.length}`);
  }

  if (filters.fromDate) {
    params.push(filters.fromDate);
    conditions.push(`t.transaction_date >= $${params.length}::timestamptz`);
  }

  if (filters.toDate) {
    params.push(filters.toDate);
    conditions.push(`t.transaction_date <= $${params.length}::timestamptz`);
  }

  if (filters.search && filters.search.trim().length > 0) {
    params.push(`%${filters.search.trim()}%`);
    const p = params.length;
    conditions.push(
      `(t.description ILIKE $${p} OR COALESCE(t.merchant_name, '') ILIKE $${p} OR COALESCE(c.name_ar, '') ILIKE $${p} OR COALESCE(t.notes, '') ILIKE $${p})`
    );
  }

  const whereClause = `WHERE ${conditions.join(' AND ')}`;
  const limit = Math.min(Math.max(filters.limit ?? 50, 1), 200);
  const offset = Math.max(filters.offset ?? 0, 0);

  const pool = getPool();
  const countRes = await pool.query<{ count: string }>(
    `SELECT COUNT(*)::text AS count
     FROM transactions t
     LEFT JOIN categories c ON c.id = t.category_id AND c.user_id = t.user_id
     ${whereClause}`,
    params
  );

  const listParams = [...params, limit, offset];
  const res = await pool.query<TransactionRow>(
    `${SELECT_WITH_CATEGORY}
     ${whereClause}
     ORDER BY t.transaction_date DESC, t.created_at DESC
     LIMIT $${listParams.length - 1} OFFSET $${listParams.length}`,
    listParams
  );

  return {
    items: res.rows.map(mapRow),
    total: parseInt(countRes.rows[0]?.count ?? '0', 10),
  };
}

export async function getTransactionById(userId: string, transactionId: string): Promise<TransactionDTO> {
  const res = await getPool().query<TransactionRow>(
    `${SELECT_WITH_CATEGORY} WHERE t.id = $1 AND t.user_id = $2`,
    [transactionId, userId]
  );

  if (res.rows.length === 0) {
    throw new AppError(404, 'TRANSACTION_NOT_FOUND', 'العملية غير موجودة');
  }
  return mapRow(res.rows[0]);
}

export async function createTransaction(
  userId: string,
  input: {
    type: 'expense' | 'income';
    amount: number;
    currency: string;
    categoryId?: string | null;
    description: string;
    merchantName?: string | null;
    transactionDate?: string;
    source?: 'voice' | 'manual';
    voiceSessionId?: string | null;
    notes?: string | null;
  }
): Promise<TransactionDTO> {
  const pool = getPool();

  if (input.categoryId) {
    const catCheck = await pool.query('SELECT id FROM categories WHERE id = $1 AND user_id = $2', [
      input.categoryId,
      userId,
    ]);
    if (catCheck.rows.length === 0) {
      throw new AppError(400, 'INVALID_CATEGORY', 'التصنيف المحدد غير صالح');
    }
  }

  const inserted = await pool.query<{ id: string }>(
    `INSERT INTO transactions
       (user_id, category_id, type, amount, currency, description, merchant_name, transaction_date, source, voice_session_id, notes)
     VALUES ($1, $2, $3, $4, $5, $6, $7, COALESCE($8::timestamptz, NOW()), $9, $10, $11)
     RETURNING id`,
    [
      userId,
      input.categoryId ?? null,
      input.type,
      input.amount,
      input.currency.toUpperCase(),
      input.description.trim(),
      input.merchantName?.trim() ?? null,
      input.transactionDate ?? null,
      input.source ?? 'manual',
      input.voiceSessionId ?? null,
      input.notes?.trim() ?? null,
    ]
  );

  return getTransactionById(userId, inserted.rows[0].id);
}

export async function updateTransaction(
  userId: string,
  transactionId: string,
  input: {
    type?: 'expense' | 'income';
    amount?: number;
    currency?: string;
    categoryId?: string | null;
    description?: string;
    merchantName?: string | null;
    transactionDate?: string;
    notes?: string | null;
  }
): Promise<TransactionDTO> {
  const pool = getPool();

  if (input.categoryId) {
    const catCheck = await pool.query('SELECT id FROM categories WHERE id = $1 AND user_id = $2', [
      input.categoryId,
      userId,
    ]);
    if (catCheck.rows.length === 0) {
      throw new AppError(400, 'INVALID_CATEGORY', 'التصنيف المحدد غير صالح');
    }
  }

  const res = await pool.query<{ id: string }>(
    `UPDATE transactions
     SET type = COALESCE($3, type),
         amount = COALESCE($4, amount),
         currency = COALESCE($5, currency),
         category_id = CASE WHEN $6::boolean THEN $7::uuid ELSE category_id END,
         description = COALESCE($8, description),
         merchant_name = CASE WHEN $9::boolean THEN $10 ELSE merchant_name END,
         transaction_date = COALESCE($11::timestamptz, transaction_date),
         notes = CASE WHEN $12::boolean THEN $13 ELSE notes END
     WHERE id = $1 AND user_id = $2
     RETURNING id`,
    [
      transactionId,
      userId,
      input.type ?? null,
      input.amount ?? null,
      input.currency ? input.currency.toUpperCase() : null,
      input.categoryId !== undefined,
      input.categoryId ?? null,
      input.description?.trim() ?? null,
      input.merchantName !== undefined,
      input.merchantName?.trim() ?? null,
      input.transactionDate ?? null,
      input.notes !== undefined,
      input.notes?.trim() ?? null,
    ]
  );

  if (res.rows.length === 0) {
    throw new AppError(404, 'TRANSACTION_NOT_FOUND', 'العملية غير موجودة');
  }

  return getTransactionById(userId, transactionId);
}

export async function deleteTransaction(userId: string, transactionId: string): Promise<void> {
  const res = await getPool().query(
    'DELETE FROM transactions WHERE id = $1 AND user_id = $2 RETURNING id',
    [transactionId, userId]
  );
  if (res.rows.length === 0) {
    throw new AppError(404, 'TRANSACTION_NOT_FOUND', 'العملية غير موجودة');
  }
}
