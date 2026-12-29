import { getPool } from '../database/pool.js';
import { AppError } from '../middleware/errorHandler.js';
import { normalizeArabicPhrase } from '../utils/arabicParser.js';

export interface CategoryDTO {
  id: string;
  nameAr: string;
  nameEn: string;
  type: 'expense' | 'income';
  icon: string;
  colorHex: string;
  isDefault: boolean;
  createdAt: string;
}

interface CategoryRow {
  id: string;
  name_ar: string;
  name_en: string;
  type: 'expense' | 'income';
  icon: string;
  color_hex: string;
  is_default: boolean;
  created_at: Date;
}

function mapRow(row: CategoryRow): CategoryDTO {
  return {
    id: row.id,
    nameAr: row.name_ar,
    nameEn: row.name_en,
    type: row.type,
    icon: row.icon,
    colorHex: row.color_hex,
    isDefault: row.is_default,
    createdAt: row.created_at.toISOString(),
  };
}

export async function listCategories(userId: string, type?: 'expense' | 'income'): Promise<CategoryDTO[]> {
  const params: unknown[] = [userId];
  let query = `
    SELECT id, name_ar, name_en, type, icon, color_hex, is_default, created_at
    FROM categories
    WHERE user_id = $1
  `;
  if (type) {
    params.push(type);
    query += ` AND type = $2`;
  }
  query += ` ORDER BY is_default DESC, created_at ASC`;

  const res = await getPool().query<CategoryRow>(query, params);
  return res.rows.map(mapRow);
}

export async function createCategory(
  userId: string,
  input: {
    nameAr: string;
    nameEn?: string;
    type: 'expense' | 'income';
    icon?: string;
    colorHex?: string;
  }
): Promise<CategoryDTO> {
  try {
    const res = await getPool().query<CategoryRow>(
      `INSERT INTO categories (user_id, name_ar, name_en, type, icon, color_hex, is_default)
       VALUES ($1, $2, $3, $4, $5, $6, false)
       RETURNING id, name_ar, name_en, type, icon, color_hex, is_default, created_at`,
      [
        userId,
        input.nameAr.trim(),
        (input.nameEn ?? input.nameAr).trim(),
        input.type,
        input.icon ?? 'tag.fill',
        input.colorHex ?? (input.type === 'income' ? '#10B981' : '#1A56DB'),
      ]
    );
    return mapRow(res.rows[0]);
  } catch (err: unknown) {
    if ((err as { code?: string })?.code === '23505') {
      throw new AppError(409, 'CATEGORY_EXISTS', 'هذا التصنيف موجود مسبقاً');
    }
    throw err;
  }
}

export async function updateCategory(
  userId: string,
  categoryId: string,
  input: {
    nameAr?: string;
    nameEn?: string;
    icon?: string;
    colorHex?: string;
  }
): Promise<CategoryDTO> {
  const res = await getPool().query<CategoryRow>(
    `UPDATE categories
     SET name_ar = COALESCE($3, name_ar),
         name_en = COALESCE($4, name_en),
         icon = COALESCE($5, icon),
         color_hex = COALESCE($6, color_hex)
     WHERE id = $1 AND user_id = $2
     RETURNING id, name_ar, name_en, type, icon, color_hex, is_default, created_at`,
    [categoryId, userId, input.nameAr?.trim() ?? null, input.nameEn?.trim() ?? null, input.icon ?? null, input.colorHex ?? null]
  );

  if (res.rows.length === 0) {
    throw new AppError(404, 'CATEGORY_NOT_FOUND', 'التصنيف غير موجود');
  }
  return mapRow(res.rows[0]);
}

export async function deleteCategory(userId: string, categoryId: string): Promise<void> {
  const res = await getPool().query(
    'DELETE FROM categories WHERE id = $1 AND user_id = $2 RETURNING id',
    [categoryId, userId]
  );
  if (res.rows.length === 0) {
    throw new AppError(404, 'CATEGORY_NOT_FOUND', 'التصنيف غير موجود');
  }
}

/**
 * Resolves a category name (Arabic or English, fuzzy normalized) to the user's category ID.
 */
export async function resolveUserCategory(
  userId: string,
  name: string,
  type: 'expense' | 'income'
): Promise<CategoryDTO> {
  const categories = await listCategories(userId, type);
  const normTarget = normalizeArabicPhrase(name);

  // Exact normalized match
  const exact = categories.find(
    (c) => normalizeArabicPhrase(c.nameAr) === normTarget || normalizeArabicPhrase(c.nameEn) === normTarget
  );
  if (exact) return exact;

  // Partial contains match (e.g. "المطاعم" matches "المطاعم والطعام")
  const partial = categories.find(
    (c) =>
      normalizeArabicPhrase(c.nameAr).includes(normTarget) ||
      normTarget.includes(normalizeArabicPhrase(c.nameAr)) ||
      normalizeArabicPhrase(c.nameEn).includes(normTarget)
  );
  if (partial) return partial;

  // Fallback to "Other"
  const other = categories.find((c) => c.nameAr.includes('أخرى'));
  if (other) return other;

  // Or create if user deleted all categories
  return createCategory(userId, { nameAr: name.trim() || (type === 'income' ? 'إيرادات أخرى' : 'مصروفات أخرى'), type });
}
