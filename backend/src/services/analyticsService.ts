import { getPool } from '../database/pool.js';
import { listTransactions, type TransactionDTO } from './transactionService.js';
import { getUserSettings } from './settingsService.js';
import { normalizeArabicPhrase } from '../utils/arabicParser.js';

export interface CategoryBreakdownItem {
  categoryId: string | null;
  categoryNameAr: string;
  categoryNameEn: string;
  icon: string;
  colorHex: string;
  totalAmount: number;
  transactionCount: number;
  percentage: number;
}

export interface MonthlyPoint {
  month: string; // YYYY-MM
  labelAr: string;
  income: number;
  expense: number;
  net: number;
}

export interface DailyActivityPoint {
  date: string; // YYYY-MM-DD
  income: number;
  expense: number;
}

export interface DashboardDTO {
  currency: string;
  totals: {
    totalIncome: number;
    totalExpense: number;
    balance: number;
  };
  thisMonth: {
    income: number;
    expense: number;
    net: number;
    transactionCount: number;
  };
  recentTransactions: TransactionDTO[];
  activityChart: DailyActivityPoint[];
}

export interface AnalyticsDTO {
  currency: string;
  periodMonths: number;
  monthlyComparison: {
    currentMonthIncome: number;
    currentMonthExpense: number;
    previousMonthIncome: number;
    previousMonthExpense: number;
    expenseChangePercent: number | null;
    incomeChangePercent: number | null;
  };
  monthlySeries: MonthlyPoint[];
  expenseByCategory: CategoryBreakdownItem[];
  incomeByCategory: CategoryBreakdownItem[];
  topSpendingCategories: CategoryBreakdownItem[];
}

const ARABIC_MONTHS = [
  'يناير',
  'فبراير',
  'مارس',
  'أبريل',
  'مايو',
  'يونيو',
  'يوليو',
  'أغسطس',
  'سبتمبر',
  'أكتوبر',
  'نوفمبر',
  'ديسمبر',
];

function formatArabicMonth(ym: string): string {
  const parts = ym.split('-');
  const monthIdx = parseInt(parts[1] ?? '1', 10) - 1;
  return `${ARABIC_MONTHS[monthIdx] ?? ym} ${parts[0] ?? ''}`.trim();
}

export async function getDashboardData(userId: string): Promise<DashboardDTO> {
  const pool = getPool();
  const settings = await getUserSettings(userId);

  const [totalsRes, monthRes, dailyRes, recent] = await Promise.all([
    pool.query<{ total_income: string; total_expense: string }>(
      `SELECT
         COALESCE(SUM(CASE WHEN type = 'income' THEN amount ELSE 0 END), 0)::text AS total_income,
         COALESCE(SUM(CASE WHEN type = 'expense' THEN amount ELSE 0 END), 0)::text AS total_expense
       FROM transactions
       WHERE user_id = $1`,
      [userId]
    ),
    pool.query<{ income: string; expense: string; tx_count: string }>(
      `SELECT
         COALESCE(SUM(CASE WHEN type = 'income' THEN amount ELSE 0 END), 0)::text AS income,
         COALESCE(SUM(CASE WHEN type = 'expense' THEN amount ELSE 0 END), 0)::text AS expense,
         COUNT(*)::text AS tx_count
       FROM transactions
       WHERE user_id = $1
         AND transaction_date >= date_trunc('month', NOW())
         AND transaction_date < date_trunc('month', NOW()) + INTERVAL '1 month'`,
      [userId]
    ),
    pool.query<{ day: string; income: string; expense: string }>(
      `SELECT
         to_char(d::date, 'YYYY-MM-DD') AS day,
         COALESCE(SUM(CASE WHEN t.type = 'income' THEN t.amount ELSE 0 END), 0)::text AS income,
         COALESCE(SUM(CASE WHEN t.type = 'expense' THEN t.amount ELSE 0 END), 0)::text AS expense
       FROM generate_series(
         (CURRENT_DATE - INTERVAL '13 days')::date,
         CURRENT_DATE::date,
         INTERVAL '1 day'
       ) AS d
       LEFT JOIN transactions t
         ON t.user_id = $1
        AND t.transaction_date::date = d::date
       GROUP BY d::date
       ORDER BY d::date ASC`,
      [userId]
    ),
    listTransactions(userId, { limit: 6, offset: 0 }),
  ]);

  const totalIncome = parseFloat(totalsRes.rows[0]?.total_income ?? '0');
  const totalExpense = parseFloat(totalsRes.rows[0]?.total_expense ?? '0');
  const monthIncome = parseFloat(monthRes.rows[0]?.income ?? '0');
  const monthExpense = parseFloat(monthRes.rows[0]?.expense ?? '0');
  const monthCount = parseInt(monthRes.rows[0]?.tx_count ?? '0', 10);

  return {
    currency: settings.defaultCurrency,
    totals: {
      totalIncome,
      totalExpense,
      balance: Math.round((totalIncome - totalExpense) * 100) / 100,
    },
    thisMonth: {
      income: monthIncome,
      expense: monthExpense,
      net: Math.round((monthIncome - monthExpense) * 100) / 100,
      transactionCount: monthCount,
    },
    recentTransactions: recent.items,
    activityChart: dailyRes.rows.map((r) => ({
      date: r.day,
      income: parseFloat(r.income),
      expense: parseFloat(r.expense),
    })),
  };
}

export async function getCategoryBreakdown(
  userId: string,
  type: 'expense' | 'income',
  fromDate?: string,
  toDate?: string
): Promise<CategoryBreakdownItem[]> {
  const params: unknown[] = [userId, type];
  const conditions = ['t.user_id = $1', 't.type = $2'];

  if (fromDate) {
    params.push(fromDate);
    conditions.push(`t.transaction_date >= $${params.length}::timestamptz`);
  }
  if (toDate) {
    params.push(toDate);
    conditions.push(`t.transaction_date < $${params.length}::timestamptz`);
  }

  const res = await getPool().query<{
    category_id: string | null;
    name_ar: string;
    name_en: string;
    icon: string;
    color_hex: string;
    total_amount: string;
    tx_count: string;
  }>(
    `SELECT
       t.category_id,
       COALESCE(c.name_ar, 'غير مصنف') AS name_ar,
       COALESCE(c.name_en, 'Uncategorized') AS name_en,
       COALESCE(c.icon, 'tag.fill') AS icon,
       COALESCE(c.color_hex, '#64748B') AS color_hex,
       COALESCE(SUM(t.amount), 0)::text AS total_amount,
       COUNT(t.id)::text AS tx_count
     FROM transactions t
     LEFT JOIN categories c ON c.id = t.category_id AND c.user_id = t.user_id
     WHERE ${conditions.join(' AND ')}
     GROUP BY t.category_id, c.name_ar, c.name_en, c.icon, c.color_hex
     ORDER BY SUM(t.amount) DESC`,
    params
  );

  const grandTotal = res.rows.reduce((sum, r) => sum + parseFloat(r.total_amount), 0);

  return res.rows.map((r) => {
    const amount = parseFloat(r.total_amount);
    return {
      categoryId: r.category_id,
      categoryNameAr: r.name_ar,
      categoryNameEn: r.name_en,
      icon: r.icon,
      colorHex: r.color_hex,
      totalAmount: amount,
      transactionCount: parseInt(r.tx_count, 10),
      percentage: grandTotal > 0 ? Math.round((amount / grandTotal) * 1000) / 10 : 0,
    };
  });
}

export async function getAnalyticsData(userId: string, months: number = 6): Promise<AnalyticsDTO> {
  const safeMonths = Math.min(Math.max(months, 1), 24);
  const pool = getPool();
  const settings = await getUserSettings(userId);

  const monthlyRes = await pool.query<{ ym: string; income: string; expense: string }>(
    `SELECT
       to_char(m, 'YYYY-MM') AS ym,
       COALESCE(SUM(CASE WHEN t.type = 'income' THEN t.amount ELSE 0 END), 0)::text AS income,
       COALESCE(SUM(CASE WHEN t.type = 'expense' THEN t.amount ELSE 0 END), 0)::text AS expense
     FROM generate_series(
       date_trunc('month', NOW()) - ($2::int - 1) * INTERVAL '1 month',
       date_trunc('month', NOW()),
       INTERVAL '1 month'
     ) AS m
     LEFT JOIN transactions t
       ON t.user_id = $1
      AND date_trunc('month', t.transaction_date) = m
     GROUP BY m
     ORDER BY m ASC`,
    [userId, safeMonths]
  );

  const monthlySeries: MonthlyPoint[] = monthlyRes.rows.map((r) => {
    const income = parseFloat(r.income);
    const expense = parseFloat(r.expense);
    return {
      month: r.ym,
      labelAr: formatArabicMonth(r.ym),
      income,
      expense,
      net: Math.round((income - expense) * 100) / 100,
    };
  });

  // Current month vs Previous month (always computed directly from PostgreSQL)
  const compRes = await pool.query<{
    cur_income: string;
    cur_expense: string;
    prev_income: string;
    prev_expense: string;
  }>(
    `SELECT
       COALESCE(SUM(CASE WHEN type = 'income' AND transaction_date >= date_trunc('month', NOW()) THEN amount ELSE 0 END), 0)::text AS cur_income,
       COALESCE(SUM(CASE WHEN type = 'expense' AND transaction_date >= date_trunc('month', NOW()) THEN amount ELSE 0 END), 0)::text AS cur_expense,
       COALESCE(SUM(CASE WHEN type = 'income' AND transaction_date >= date_trunc('month', NOW()) - INTERVAL '1 month' AND transaction_date < date_trunc('month', NOW()) THEN amount ELSE 0 END), 0)::text AS prev_income,
       COALESCE(SUM(CASE WHEN type = 'expense' AND transaction_date >= date_trunc('month', NOW()) - INTERVAL '1 month' AND transaction_date < date_trunc('month', NOW()) THEN amount ELSE 0 END), 0)::text AS prev_expense
     FROM transactions
     WHERE user_id = $1`,
    [userId]
  );

  const curIncome = parseFloat(compRes.rows[0]?.cur_income ?? '0');
  const curExpense = parseFloat(compRes.rows[0]?.cur_expense ?? '0');
  const prevIncome = parseFloat(compRes.rows[0]?.prev_income ?? '0');
  const prevExpense = parseFloat(compRes.rows[0]?.prev_expense ?? '0');

  const expenseChangePercent =
    prevExpense > 0 ? Math.round(((curExpense - prevExpense) / prevExpense) * 1000) / 10 : null;
  const incomeChangePercent =
    prevIncome > 0 ? Math.round(((curIncome - prevIncome) / prevIncome) * 1000) / 10 : null;

  const periodStart = new Date();
  periodStart.setUTCDate(1);
  periodStart.setUTCHours(0, 0, 0, 0);
  periodStart.setUTCMonth(periodStart.getUTCMonth() - (safeMonths - 1));

  const [expenseByCategory, incomeByCategory] = await Promise.all([
    getCategoryBreakdown(userId, 'expense', periodStart.toISOString()),
    getCategoryBreakdown(userId, 'income', periodStart.toISOString()),
  ]);

  return {
    currency: settings.defaultCurrency,
    periodMonths: safeMonths,
    monthlyComparison: {
      currentMonthIncome: curIncome,
      currentMonthExpense: curExpense,
      previousMonthIncome: prevIncome,
      previousMonthExpense: prevExpense,
      expenseChangePercent,
      incomeChangePercent,
    },
    monthlySeries,
    expenseByCategory,
    incomeByCategory,
    topSpendingCategories: expenseByCategory.slice(0, 5),
  };
}

export interface AssistantFinancialSnapshot {
  currency: string;
  allTime: { totalIncome: number; totalExpense: number; balance: number; transactionCount: number };
  thisWeek: { income: number; expense: number; transactionCount: number };
  thisMonth: { income: number; expense: number; transactionCount: number };
  lastMonth: { income: number; expense: number; transactionCount: number };
  monthExpenseDelta: number;
  monthExpenseDeltaPercent: number | null;
  topCategoriesThisMonth: CategoryBreakdownItem[];
  topCategoriesAllTime: CategoryBreakdownItem[];
  matchedCategoryQuery?: {
    categoryNameAr: string;
    thisWeekExpense: number;
    thisMonthExpense: number;
    allTimeExpense: number;
    transactionCountThisMonth: number;
  } | null;
}

/**
 * Computes 100% accurate, PostgreSQL-backed financial metrics for the AI Assistant.
 * The AI model NEVER guesses or calculates numbers on its own.
 */
export async function computeAssistantSnapshot(
  userId: string,
  userQuestion: string
): Promise<AssistantFinancialSnapshot> {
  const pool = getPool();
  const settings = await getUserSettings(userId);

  const summaryRes = await pool.query<{
    all_income: string;
    all_expense: string;
    all_count: string;
    week_income: string;
    week_expense: string;
    week_count: string;
    month_income: string;
    month_expense: string;
    month_count: string;
    prev_month_income: string;
    prev_month_expense: string;
    prev_month_count: string;
  }>(
    `SELECT
       COALESCE(SUM(CASE WHEN type = 'income' THEN amount ELSE 0 END), 0)::text AS all_income,
       COALESCE(SUM(CASE WHEN type = 'expense' THEN amount ELSE 0 END), 0)::text AS all_expense,
       COUNT(*)::text AS all_count,

       COALESCE(SUM(CASE WHEN type = 'income' AND transaction_date >= NOW() - INTERVAL '7 days' THEN amount ELSE 0 END), 0)::text AS week_income,
       COALESCE(SUM(CASE WHEN type = 'expense' AND transaction_date >= NOW() - INTERVAL '7 days' THEN amount ELSE 0 END), 0)::text AS week_expense,
       COUNT(*) FILTER (WHERE transaction_date >= NOW() - INTERVAL '7 days')::text AS week_count,

       COALESCE(SUM(CASE WHEN type = 'income' AND transaction_date >= date_trunc('month', NOW()) THEN amount ELSE 0 END), 0)::text AS month_income,
       COALESCE(SUM(CASE WHEN type = 'expense' AND transaction_date >= date_trunc('month', NOW()) THEN amount ELSE 0 END), 0)::text AS month_expense,
       COUNT(*) FILTER (WHERE transaction_date >= date_trunc('month', NOW()))::text AS month_count,

       COALESCE(SUM(CASE WHEN type = 'income' AND transaction_date >= date_trunc('month', NOW()) - INTERVAL '1 month' AND transaction_date < date_trunc('month', NOW()) THEN amount ELSE 0 END), 0)::text AS prev_month_income,
       COALESCE(SUM(CASE WHEN type = 'expense' AND transaction_date >= date_trunc('month', NOW()) - INTERVAL '1 month' AND transaction_date < date_trunc('month', NOW()) THEN amount ELSE 0 END), 0)::text AS prev_month_expense,
       COUNT(*) FILTER (WHERE transaction_date >= date_trunc('month', NOW()) - INTERVAL '1 month' AND transaction_date < date_trunc('month', NOW()))::text AS prev_month_count
     FROM transactions
     WHERE user_id = $1`,
    [userId]
  );

  const row = summaryRes.rows[0];
  const allIncome = parseFloat(row?.all_income ?? '0');
  const allExpense = parseFloat(row?.all_expense ?? '0');
  const monthExpense = parseFloat(row?.month_expense ?? '0');
  const prevMonthExpense = parseFloat(row?.prev_month_expense ?? '0');

  const monthStart = new Date();
  monthStart.setUTCDate(1);
  monthStart.setUTCHours(0, 0, 0, 0);

  const [topCategoriesThisMonth, topCategoriesAllTime] = await Promise.all([
    getCategoryBreakdown(userId, 'expense', monthStart.toISOString()),
    getCategoryBreakdown(userId, 'expense'),
  ]);

  // Check if the user asked about a specific category (e.g., "المطاعم", "البنزين", "الملابس")
  const normQ = normalizeArabicPhrase(userQuestion);
  const categoriesRes = await pool.query<{ id: string; name_ar: string; name_en: string }>(
    'SELECT id, name_ar, name_en FROM categories WHERE user_id = $1',
    [userId]
  );

  let matchedCategoryQuery: AssistantFinancialSnapshot['matchedCategoryQuery'] = null;
  const GENERIC_CATEGORY_STOPWORDS = new Set([
    'مصروفات',
    'ايرادات',
    'اخري',
    'other',
    'expenses',
    'income',
    'والمواصلات',
    'والطعام',
  ]);

  for (const cat of categoriesRes.rows) {
    const tokens = [
      ...normalizeArabicPhrase(cat.name_ar).split(/\s+/),
      ...normalizeArabicPhrase(cat.name_en).split(/\s+/),
    ].filter((t) => t.length >= 3 && !GENERIC_CATEGORY_STOPWORDS.has(t));

    const baseNameAr = normalizeArabicPhrase(cat.name_ar);
    const matches =
      normQ.includes(baseNameAr) ||
      tokens.some((tok) => {
        const stem = tok.replace(/^ال/, '');
        return stem.length >= 3 && !GENERIC_CATEGORY_STOPWORDS.has(stem) && normQ.includes(stem);
      });

    if (matches) {
      const catStats = await pool.query<{
        week_exp: string;
        month_exp: string;
        all_exp: string;
        month_cnt: string;
      }>(
        `SELECT
           COALESCE(SUM(CASE WHEN transaction_date >= NOW() - INTERVAL '7 days' THEN amount ELSE 0 END), 0)::text AS week_exp,
           COALESCE(SUM(CASE WHEN transaction_date >= date_trunc('month', NOW()) THEN amount ELSE 0 END), 0)::text AS month_exp,
           COALESCE(SUM(amount), 0)::text AS all_exp,
           COUNT(*) FILTER (WHERE transaction_date >= date_trunc('month', NOW()))::text AS month_cnt
         FROM transactions
         WHERE user_id = $1 AND category_id = $2`,
        [userId, cat.id]
      );
      const s = catStats.rows[0];
      matchedCategoryQuery = {
        categoryNameAr: cat.name_ar,
        thisWeekExpense: parseFloat(s?.week_exp ?? '0'),
        thisMonthExpense: parseFloat(s?.month_exp ?? '0'),
        allTimeExpense: parseFloat(s?.all_exp ?? '0'),
        transactionCountThisMonth: parseInt(s?.month_cnt ?? '0', 10),
      };
      break;
    }
  }

  return {
    currency: settings.defaultCurrency,
    allTime: {
      totalIncome: allIncome,
      totalExpense: allExpense,
      balance: Math.round((allIncome - allExpense) * 100) / 100,
      transactionCount: parseInt(row?.all_count ?? '0', 10),
    },
    thisWeek: {
      income: parseFloat(row?.week_income ?? '0'),
      expense: parseFloat(row?.week_expense ?? '0'),
      transactionCount: parseInt(row?.week_count ?? '0', 10),
    },
    thisMonth: {
      income: parseFloat(row?.month_income ?? '0'),
      expense: monthExpense,
      transactionCount: parseInt(row?.month_count ?? '0', 10),
    },
    lastMonth: {
      income: parseFloat(row?.prev_month_income ?? '0'),
      expense: prevMonthExpense,
      transactionCount: parseInt(row?.prev_month_count ?? '0', 10),
    },
    monthExpenseDelta: Math.round((monthExpense - prevMonthExpense) * 100) / 100,
    monthExpenseDeltaPercent:
      prevMonthExpense > 0
        ? Math.round(((monthExpense - prevMonthExpense) / prevMonthExpense) * 1000) / 10
        : null,
    topCategoriesThisMonth: topCategoriesThisMonth.slice(0, 5),
    topCategoriesAllTime: topCategoriesAllTime.slice(0, 5),
    matchedCategoryQuery,
  };
}
