/**
 * Arabic & Iraqi Dialect Financial Normalization & Deterministic Helpers
 * Used alongside OpenAI extraction for digit normalization, validation, and safe fallback parsing.
 */

const ARABIC_INDIC_MAP: Record<string, string> = {
  '٠': '0',
  '١': '1',
  '٢': '2',
  '٣': '3',
  '٤': '4',
  '٥': '5',
  '٦': '6',
  '٧': '7',
  '٨': '8',
  '٩': '9',
  '۰': '0',
  '۱': '1',
  '۲': '2',
  '۳': '3',
  '۴': '4',
  '۵': '5',
  '۶': '6',
  '۷': '7',
  '۸': '8',
  '۹': '9',
  '٫': '.',
  '٬': ',',
};

export function normalizeArabicDigits(input: string): string {
  return input.replace(/[٠-٩۰-۹٫٬]/g, (ch) => ARABIC_INDIC_MAP[ch] ?? ch);
}

export function normalizeArabicPhrase(input: string): string {
  return normalizeArabicDigits(input)
    .trim()
    .toLowerCase()
    .replace(/[أإآ]/g, 'ا')
    .replace(/ة/g, 'ه')
    .replace(/ى/g, 'ي')
    .replace(/[\u064B-\u065F\u0670]/g, '') // strip diacritics
    .replace(/\s+/g, ' ');
}

export function detectCurrency(text: string, defaultCurrency: string = 'IQD'): string {
  const norm = normalizeArabicPhrase(text);
  if (/(دولار|ورق[هة]?|usd|\$)/i.test(norm)) return 'USD';
  if (/(يورو|eur|€)/i.test(norm)) return 'EUR';
  if (/(ريال سعودي|ريال|sar)/i.test(norm)) return 'SAR';
  if (/(درهم|aed)/i.test(norm)) return 'AED';
  if (/(دينار اردني|jod)/i.test(norm)) return 'JOD';
  if (/(دينار كويتي|kwd)/i.test(norm)) return 'KWD';
  if (/(دينار|د\.ع|iqd|الف|الاف|مليون)/i.test(norm)) return 'IQD';
  return defaultCurrency;
}

const WORD_NUMBERS: Array<[RegExp, number]> = [
  [/مليون\s*و\s*نص[ف]?/, 1_500_000],
  [/مليونين\s*و\s*نص[ف]?/, 2_500_000],
  [/مليونين/, 2_000_000],
  [/نص[ف]?\s*مليون/, 500_000],
  [/ربع\s*مليون/, 250_000],
  [/مليون/, 1_000_000],
  [/عشر[هة]?\s*الاف/, 10_000],
  [/خمس[هة]?\s*الاف/, 5_000],
  [/ثلاث[هة]?\s*الاف/, 3_000],
  [/اربع[هة]?\s*الاف/, 4_000],
  [/ست[هة]?\s*الاف/, 6_000],
  [/سبع[هة]?\s*الاف/, 7_000],
  [/ثمان[ي]?[هة]?\s*الاف/, 8_000],
  [/تسع[هة]?\s*الاف/, 9_000],
  [/عشرين\s*الف/, 20_000],
  [/خمس[هة]?\s*و\s*عشرين\s*الف/, 25_000],
  [/ثلاثين\s*الف/, 30_000],
  [/اربعين\s*الف/, 40_000],
  [/خمسين\s*الف/, 50_000],
  [/ستين\s*الف/, 60_000],
  [/سبعين\s*الف/, 70_000],
  [/خمس[هة]?\s*و\s*سبعين\s*الف/, 75_000],
  [/ثمانين\s*الف/, 80_000],
  [/تسعين\s*الف/, 90_000],
  [/م[يئ][هة]?\s*الف/, 100_000],
  [/ميتين\s*الف/, 200_000],
  [/خمسم[يئ][هة]?\s*الف/, 500_000],
  [/الفين/, 2_000],
  [/الف\s*و\s*نص[ف]?/, 1_500],
  [/خمس[هة]?\s*و\s*عشرين/, 25],
];

/**
 * Extracts a numeric amount from an Arabic/Iraqi clause.
 * Returns null when the amount is missing or unclear (never guesses!).
 */
export function parseArabicAmount(clause: string): number | null {
  const norm = normalizeArabicPhrase(clause);

  // 1. Numeric + multiplier: e.g. "25 الف", "1.5 مليون", "75 ألف"
  const numWithMillion = norm.match(/(\d+(?:[.,]\d+)?)\s*(?:مليون|ملايين)/);
  if (numWithMillion) {
    const base = parseFloat(numWithMillion[1].replace(/,/g, ''));
    if (!Number.isNaN(base) && base > 0) return Math.round(base * 1_000_000 * 100) / 100;
  }

  const numWithThousand = norm.match(/(\d+(?:[.,]\d+)?)\s*(?:الف|الاف|k\b)/i);
  if (numWithThousand) {
    const base = parseFloat(numWithThousand[1].replace(/,/g, ''));
    if (!Number.isNaN(base) && base > 0) return Math.round(base * 1_000 * 100) / 100;
  }

  // 2. Spoken Arabic / Iraqi number expressions
  for (const [pattern, value] of WORD_NUMBERS) {
    if (pattern.test(norm)) {
      return value;
    }
  }

  // 3. Standalone numeric value (e.g. "10000" or "75,000" or "بـ 50")
  const standalone = norm.match(/(?:^|\s|بـ|ب)(\d{1,3}(?:,\d{3})+|\d+(?:\.\d+)?)(?=\s|$|دينار|دولار|ريال|درهم|يورو)/);
  if (standalone) {
    const val = parseFloat(standalone[1].replace(/,/g, ''));
    if (!Number.isNaN(val) && val > 0) return val;
  }

  return null;
}

export interface ParsedDraftTransaction {
  type: 'expense' | 'income';
  amount: number | null;
  currency: string;
  categoryName: string;
  description: string;
  merchantName: string | null;
  transactionDate: string;
  confidence: number;
  matchedMemoryId?: string | null;
}

export interface MemoryLookupItem {
  id: string;
  memoryType: string;
  keyPhrase: string;
  valueJson: Record<string, unknown>;
}

export interface CategoryLookupItem {
  id: string;
  nameAr: string;
  nameEn: string;
  type: 'expense' | 'income';
}

const INCOME_KEYWORDS = /(استلمت|راتب|راتبي|قبضت|حصلت|اجاني|دخل|مكافا|ارباح|ربح|ايراد|من العمل|تحويل الي)/;
const EXPENSE_KEYWORDS = /(اشتريت|دفعت|صرفت|شريت|حجزت|طلب[ت]?|تغديت|تعشيت|فطرت|بنزين|فاتوره|ايجار|ملابس|مطعم|كوفي|قهوه)/;

const CATEGORY_HINTS: Array<{ pattern: RegExp; categoryAr: string; type: 'expense' | 'income' }> = [
  { pattern: /(غداء|عشاء|فطور|مطعم|اكل|شاورما|كباب|برغر|بيتزا|وجبه)/, categoryAr: 'المطاعم والطعام', type: 'expense' },
  { pattern: /(بنزين|وقود|تاكسي|كريم|اوبر|تكسي|سياره|صيانه|كراج|مواصلات)/, categoryAr: 'الوقود والمواصلات', type: 'expense' },
  { pattern: /(ملابس|حذاء|تسوق|مول|سوق|عطر|ساعه|هديه|مشتريات)/, categoryAr: 'التسوق والملابس', type: 'expense' },
  { pattern: /(سوبرماركت|بقاله|خضار|فواكه|مسواك|مسواق|مواد غذائيه)/, categoryAr: 'السوبرماركت', type: 'expense' },
  { pattern: /(فاتوره|كهرباء|مولده|ماء|ايجار|سكن|منزل|بيت)/, categoryAr: 'الفواتير والسكن', type: 'expense' },
  { pattern: /(دواء|صيدليه|دكتور|طبيب|مستشفى|تحليل|علاج|اسنان)/, categoryAr: 'الصحة والعلاج', type: 'expense' },
  { pattern: /(قهوه|كوفي|كافيه|سينما|ترفيه|العاب|نتفلكس)/, categoryAr: 'الترفيه والقهوة', type: 'expense' },
  { pattern: /(انترنت|رصيد|اشتراك|اتصالات|زين|اسياسيل|كورك)/, categoryAr: 'الاتصالات والإنترنت', type: 'expense' },
  { pattern: /(كتاب|دوره|كورس|جامعه|مدرسه|تعليم)/, categoryAr: 'التعليم والتطوير', type: 'expense' },
  { pattern: /(راتب|راتبي|معاش)/, categoryAr: 'الراتب', type: 'income' },
  { pattern: /(من العمل|مشروع|تصميم|برمجه|عمل حر|عميل|شغل)/, categoryAr: 'العمل الحر والمشاريع', type: 'income' },
  { pattern: /(ارباح|ربح|استثمار|اسهم)/, categoryAr: 'الأرباح والاستثمار', type: 'income' },
  { pattern: /(هديه|مكافا|عيديه)/, categoryAr: 'هدايا ومكافآت', type: 'income' },
];

/**
 * Deterministic Arabic/Iraqi transcript parser used ONLY as a fallback when OPENAI_API_KEY
 * is not configured (e.g., local automated tests) or to cross-check memory matches.
 */
export function deterministicParseTranscript(
  transcript: string,
  defaultCurrency: string,
  memories: MemoryLookupItem[],
  categories: CategoryLookupItem[],
  nowIso: string = new Date().toISOString()
): {
  drafts: ParsedDraftTransaction[];
  needsClarification: boolean;
  clarificationQuestion: string | null;
} {
  const cleaned = normalizeArabicDigits(transcript).trim();
  if (!cleaned) {
    return {
      drafts: [],
      needsClarification: true,
      clarificationQuestion: 'لم أتمكن من سماع تفاصيل العملية. يرجى ذكر نوع العملية والمبلغ.',
    };
  }

  // Split multi-transaction utterances on Arabic conjunctions preceding an action verb or punctuation
  const rawClauses = cleaned
    .split(/(?:\s*[،,\n؛;]\s*|\s+و(?=(?:اشتريت|دفعت|صرفت|استلمت|قبضت|شريت|حصلت|اجاني)(?:\s|$)))/)
    .map((c) => c.trim())
    .filter((c) => c.length > 2);

  const clauses = rawClauses.length > 0 ? rawClauses : [cleaned];
  const drafts: ParsedDraftTransaction[] = [];
  const missingAmountDescriptions: string[] = [];

  for (const clause of clauses) {
    const norm = normalizeArabicPhrase(clause);

    // Determine type
    let type: 'expense' | 'income' = 'expense';
    if (INCOME_KEYWORDS.test(norm) && !EXPENSE_KEYWORDS.test(norm)) {
      type = 'income';
    } else if (INCOME_KEYWORDS.test(norm) && /(راتب|من العمل|استلمت|قبضت)/.test(norm)) {
      type = 'income';
    }

    const amount = parseArabicAmount(clause);
    const currency = detectCurrency(clause, defaultCurrency);

    // Check user's personal financial memory FIRST
    let matchedCategory: string | null = null;
    let matchedMerchant: string | null = null;
    let matchedMemoryId: string | null = null;

    for (const mem of memories) {
      const normKey = normalizeArabicPhrase(mem.keyPhrase);
      if (normKey.length >= 2 && norm.includes(normKey)) {
        const catName = typeof mem.valueJson.categoryName === 'string' ? mem.valueJson.categoryName : null;
        if (catName) {
          matchedCategory = catName;
          matchedMerchant = mem.keyPhrase;
          matchedMemoryId = mem.id;
          if (mem.valueJson.type === 'income' || mem.valueJson.type === 'expense') {
            type = mem.valueJson.type;
          }
          break;
        }
      }
    }

    // Otherwise check keyword hints
    if (!matchedCategory) {
      for (const hint of CATEGORY_HINTS) {
        if (hint.pattern.test(norm)) {
          matchedCategory = hint.categoryAr;
          if (hint.type === 'income' && INCOME_KEYWORDS.test(norm)) {
            type = 'income';
          }
          break;
        }
      }
    }

    // Fallback to user's "Other" category for that type
    if (!matchedCategory) {
      const fallbackCat = categories.find(
        (c) => c.type === type && (c.nameAr.includes('أخرى') || c.nameEn.toLowerCase().includes('other'))
      );
      matchedCategory = fallbackCat?.nameAr ?? (type === 'income' ? 'إيرادات أخرى' : 'مصروفات أخرى');
    }

    if (amount === null) {
      missingAmountDescriptions.push(clause);
    }

    drafts.push({
      type,
      amount,
      currency,
      categoryName: matchedCategory,
      description: clause,
      merchantName: matchedMerchant,
      transactionDate: nowIso,
      confidence: amount !== null ? 0.85 : 0.4,
      matchedMemoryId,
    });
  }

  const needsClarification = missingAmountDescriptions.length > 0;
  const clarificationQuestion = needsClarification
    ? `المبلغ غير واضح في: «${missingAmountDescriptions.join(' ، ')}». كم كان المبلغ بالضبط؟`
    : null;

  return {
    drafts,
    needsClarification,
    clarificationQuestion,
  };
}
