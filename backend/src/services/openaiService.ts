import OpenAI, { toFile } from 'openai';
import { z } from 'zod';
import { getEnv } from '../config/env.js';
import { AppError } from '../middleware/errorHandler.js';
import {
  deterministicParseTranscript,
  normalizeArabicDigits,
  normalizeArabicPhrase,
  type CategoryLookupItem,
  type MemoryLookupItem,
  type ParsedDraftTransaction,
} from '../utils/arabicParser.js';
import type { AssistantFinancialSnapshot } from './analyticsService.js';

function getOpenAIClient(): OpenAI | null {
  const env = getEnv();
  if (!env.OPENAI_API_KEY || env.OPENAI_API_KEY.startsWith('sk-your-')) {
    return null;
  }
  return new OpenAI({ apiKey: env.OPENAI_API_KEY });
}

export function isOpenAIConfigured(): boolean {
  return getOpenAIClient() !== null;
}

/**
 * Transcribes spoken Iraqi Arabic / MSA audio using OpenAI Speech-to-Text API.
 */
export async function transcribeAudioWithOpenAI(
  buffer: Buffer,
  filename: string,
  mimeType: string
): Promise<{ text: string; language: string }> {
  const client = getOpenAIClient();
  if (!client) {
    throw new AppError(
      503,
      'OPENAI_NOT_CONFIGURED',
      'خدمة تحويل الصوت إلى نص تحتاج ضبط مفتاح OPENAI_API_KEY في ملف .env على السيرفر.'
    );
  }

  const env = getEnv();
  const file = await toFile(buffer, filename || 'recording.m4a', { type: mimeType || 'audio/mp4' });

  const transcription = await client.audio.transcriptions.create({
    file,
    model: env.OPENAI_STT_MODEL,
    language: 'ar',
    prompt:
      'تسجيل صوتي مالي باللهجة العراقية والعربية الفصحى. أمثلة: اشتريت غداء بعشرة آلاف دينار، دفعت 25 ألف للبنزين، استلمت راتبي مليون ونصف، اشتريت ملابس بـ 75 ألف، استلمت 50 ألف من العمل، مطعم أبو علي، دينار عراقي، دولار.',
  });

  const text = normalizeArabicDigits(transcription.text ?? '').trim();
  if (!text) {
    throw new AppError(422, 'EMPTY_TRANSCRIPT', 'لم يتم التقاط كلام واضح في التسجيل الصوتي، يرجى المحاولة مرة أخرى.');
  }

  return { text, language: 'ar' };
}

const extractionSchema = z.object({
  transactions: z.array(
    z.object({
      type: z.enum(['expense', 'income']),
      amount: z.number().positive().nullable(),
      currency: z.string().min(2).max(10),
      categoryName: z.string().min(1),
      description: z.string().min(1),
      merchantName: z.string().nullable().optional(),
      transactionDate: z.string().optional(),
      confidence: z.number().min(0).max(1).optional(),
    })
  ),
  needsClarification: z.boolean(),
  clarificationQuestion: z.string().nullable().optional(),
});

/**
 * Extracts one or multiple financial transactions from Arabic/Iraqi transcript.
 * Strictly obeys user's personal financial_memories, never fabricates transactions,
 * and asks for clarification if any amount is unclear.
 */
export async function extractTransactionsFromTranscript(params: {
  transcript: string;
  defaultCurrency: string;
  categories: CategoryLookupItem[];
  memories: MemoryLookupItem[];
}): Promise<{
  drafts: ParsedDraftTransaction[];
  needsClarification: boolean;
  clarificationQuestion: string | null;
  usedAIModel: string;
}> {
  const nowIso = new Date().toISOString();
  const client = getOpenAIClient();

  if (!client) {
    const fallback = deterministicParseTranscript(
      params.transcript,
      params.defaultCurrency,
      params.memories,
      params.categories,
      nowIso
    );
    return {
      ...fallback,
      usedAIModel: 'deterministic-arabic-parser',
    };
  }

  const env = getEnv();
  const categoriesList = params.categories
    .map((c) => `- ${c.nameAr} (${c.type === 'income' ? 'إيراد' : 'مصروف'})`)
    .join('\n');

  const memoriesList =
    params.memories.length > 0
      ? params.memories
          .slice(0, 40)
          .map((m) => `- [${m.memoryType}] "${m.keyPhrase}" => ${JSON.stringify(m.valueJson)}`)
          .join('\n')
      : 'لا توجد تفضيلات محفوظة بعد.';

  const systemPrompt = `أنت محرك استخراج عمليات مالية دقيق لتطبيق MoneyMind AI (مساعد مالي شخصي بالعربية واللهجة العراقية).
التاريخ الحالي (ISO-8601): ${nowIso}
العملة الافتراضية للمستخدم: ${params.defaultCurrency}

التصنيفات المتاحة لهذا المستخدم:
${categoriesList}

الذاكرة المالية الخاصة بهذا المستخدم (يجب الالتزام بها أولاً عند تطابق اسم المتجر أو العبارة):
${memoriesList}

القواعد الصارمة:
1. استخرج كل العمليات المالية المذكورة في النص (قد يحتوي النص على عملية واحدة أو عدة عمليات).
2. لا تختلق أي عملية مالية غير مذكورة صراحةً في كلام المستخدم.
3. افهم الأرقام العراقية والعربية بدقة: "عشرة آلاف" = 10000، "25 ألف" = 25000، "مليون ونصف" = 1500000، "75 ألف" = 75000، "ربع مليون" = 250000.
4. إذا كان المبلغ غير مذكور أو غير واضح في أي عملية، ضع amount = null واضبط needsClarification = true واكتب clarificationQuestion واضحاً ومختصراً باللغة العربية تسأل فيه عن المبلغ المحدد.
5. اختر categoryName مطابقاً تماماً لأحد التصنيفات المتاحة أعلاه.
6. أعد JSON فقط بالبنية التالية دون أي نص إضافي:
{
  "transactions": [
    {
      "type": "expense" | "income",
      "amount": number | null,
      "currency": "IQD" | "USD" | ...,
      "categoryName": "اسم التصنيف من القائمة",
      "description": "وصف مختصر وواضح بالعربية",
      "merchantName": "اسم المتجر أو المكان إن وجد وإلا null",
      "transactionDate": "ISO-8601 date",
      "confidence": 0.0-1.0
    }
  ],
  "needsClarification": boolean,
  "clarificationQuestion": string | null
}`;

  const completion = await client.chat.completions.create({
    model: env.OPENAI_CHAT_MODEL,
    temperature: 0.1,
    response_format: { type: 'json_object' },
    messages: [
      { role: 'system', content: systemPrompt },
      { role: 'user', content: normalizeArabicDigits(params.transcript) },
    ],
  });

  const rawContent = completion.choices[0]?.message?.content ?? '{}';
  const parsed = extractionSchema.parse(JSON.parse(rawContent));

  const drafts: ParsedDraftTransaction[] = parsed.transactions.map((t) => {
    const matchedMem = params.memories.find((m) => {
      const key = normalizeArabicPhrase(m.keyPhrase);
      return (
        key.length >= 2 &&
        (normalizeArabicPhrase(t.description).includes(key) ||
          normalizeArabicPhrase(t.merchantName ?? '').includes(key))
      );
    });

    return {
      type: t.type,
      amount: t.amount,
      currency: t.currency || params.defaultCurrency,
      categoryName: t.categoryName,
      description: t.description,
      merchantName: t.merchantName ?? null,
      transactionDate: t.transactionDate || nowIso,
      confidence: t.confidence ?? 0.9,
      matchedMemoryId: matchedMem?.id ?? null,
    };
  });

  const hasMissingAmount = drafts.some((d) => d.amount === null);
  const needsClarification = parsed.needsClarification || hasMissingAmount || drafts.length === 0;
  const clarificationQuestion =
    parsed.clarificationQuestion ||
    (hasMissingAmount
      ? 'المبلغ غير واضح في إحدى العمليات، يرجى توضيح المبلغ بالضبط.'
      : drafts.length === 0
        ? 'لم أجد عملية مالية واضحة في التسجيل، هل يمكنك إعادة ذكر المبلغ والتفاصيل؟'
        : null);

  return {
    drafts,
    needsClarification,
    clarificationQuestion,
    usedAIModel: env.OPENAI_CHAT_MODEL,
  };
}

function formatAmountAr(amount: number, currency: string): string {
  const formatted = new Intl.NumberFormat('en-US', { maximumFractionDigits: 2 }).format(amount);
  const currencyLabel = currency === 'IQD' ? 'د.ع' : currency;
  return `${formatted} ${currencyLabel}`;
}

/**
 * Generates an accurate Arabic/Iraqi assistant answer strictly grounded in
 * PostgreSQL-computed metrics (NEVER guesses math!).
 */
export async function generateAssistantReply(params: {
  question: string;
  snapshot: AssistantFinancialSnapshot;
  recentHistory: Array<{ role: 'user' | 'assistant'; content: string }>;
  learnedMemoryConfirmation?: string | null;
}): Promise<{ reply: string; usedAIModel: string }> {
  if (params.learnedMemoryConfirmation) {
    return {
      reply: params.learnedMemoryConfirmation,
      usedAIModel: 'memory-engine',
    };
  }

  const client = getOpenAIClient();
  if (!client) {
    return {
      reply: buildVerifiedArabicFallbackReply(params.question, params.snapshot),
      usedAIModel: 'verified-sql-responder',
    };
  }

  const env = getEnv();
  const systemPrompt = `أنت المساعد المالي الذكي لتطبيق MoneyMind AI.
تتحدث بالعربية السلسة والودودة مع فهم تام للهجة العراقية.

قاعدة ذهبية غير قابلة للتجاوز:
جميع الأرقام والحسابات في الأسفل محسوبة برمجياً بدقة 100% من قاعدة بيانات PostgreSQL الحقيقية للمستخدم.
ممنوع تماماً اختلاق أو تخمين أي رقم أو إجراء حسابات تخمينية. اعتمد فقط على هذه البيانات الموثقة:
${JSON.stringify(params.snapshot, null, 2)}

إرشادات الإجابة:
- أجب بشكل مباشر وواضح ومختصر ومفيد.
- اذكر العملة (${params.snapshot.currency}) بوضوح.
- إذا كان رصيد أو مصروف فترة معينة يساوي 0، قل للمستخدم بوضوح إنه لا توجد عمليات مسجلة لتلك الفترة بعد.
- عند سؤال المستخدم عن مقارنة الأشهر، اذكر مبلغ هذا الشهر ومبلغ الشهر الماضي والفرق والنسبة المئوية إن توفرت.`;

  const messages: OpenAI.Chat.Completions.ChatCompletionMessageParam[] = [
    { role: 'system', content: systemPrompt },
    ...params.recentHistory.slice(-6).map((h) => ({
      role: h.role as 'user' | 'assistant',
      content: h.content,
    })),
    { role: 'user', content: params.question },
  ];

  const completion = await client.chat.completions.create({
    model: env.OPENAI_CHAT_MODEL,
    temperature: 0.2,
    messages,
  });

  const reply = completion.choices[0]?.message?.content?.trim();
  return {
    reply: reply || buildVerifiedArabicFallbackReply(params.question, params.snapshot),
    usedAIModel: env.OPENAI_CHAT_MODEL,
  };
}

function buildVerifiedArabicFallbackReply(question: string, s: AssistantFinancialSnapshot): string {
  const norm = normalizeArabicPhrase(question);

  if (s.matchedCategoryQuery) {
    const m = s.matchedCategoryQuery;
    if (/(اسبوع|الاسبوع)/.test(norm)) {
      return `صرفت على «${m.categoryNameAr}» خلال هذا الأسبوع ${formatAmountAr(m.thisWeekExpense, s.currency)}.`;
    }
    return `إجمالي مصروفاتك على «${m.categoryNameAr}» هذا الشهر هو ${formatAmountAr(m.thisMonthExpense, s.currency)} (${m.transactionCountThisMonth} عمليات)، والإجمالي الكلي ${formatAmountAr(m.allTimeExpense, s.currency)}.`;
  }

  if (/(قارن|مقارن|الشهر الماضي|الشهر السابق)/.test(norm)) {
    const diff = s.monthExpenseDelta;
    const trend = diff > 0 ? 'زيادة بمقدار' : diff < 0 ? 'انخفاض بمقدار' : 'تساوي تام مع';
    const pct = s.monthExpenseDeltaPercent !== null ? ` (${Math.abs(s.monthExpenseDeltaPercent)}%)` : '';
    return `مقارنة المصروفات:\n• هذا الشهر: ${formatAmountAr(s.thisMonth.expense, s.currency)}\n• الشهر الماضي: ${formatAmountAr(s.lastMonth.expense, s.currency)}\n• الفرق: ${trend} ${formatAmountAr(Math.abs(diff), s.currency)}${pct}.`;
  }

  if (/(اكثر|اعلى|اكبر).*(اصرف|انفاق|تصنيف|شيء|شي)/.test(norm)) {
    const top = s.topCategoriesThisMonth[0] ?? s.topCategoriesAllTime[0];
    if (!top) {
      return 'لا توجد مصروفات مسجلة بعد لتحديد أكثر تصنيف إنفاقاً.';
    }
    return `أكثر تصنيف تنفق عليه هو «${top.categoryNameAr}» بإجمالي ${formatAmountAr(top.totalAmount, s.currency)} (${top.percentage}% من مصروفاتك).`;
  }

  if (/(ايراد|ايراداتي|راتب|دخل)/.test(norm)) {
    return `مجموع إيراداتك الكلي هو ${formatAmountAr(s.allTime.totalIncome, s.currency)}، منها ${formatAmountAr(s.thisMonth.income, s.currency)} خلال هذا الشهر.`;
  }

  if (/(اسبوع|الاسبوع)/.test(norm)) {
    return `صرفت خلال آخر 7 أيام مبلغ ${formatAmountAr(s.thisWeek.expense, s.currency)} (من أصل ${s.thisWeek.transactionCount} عمليات مسجلة).`;
  }

  if (/(رصيد|المتبقي|الباقي)/.test(norm)) {
    return `رصيدك الحالي هو ${formatAmountAr(s.allTime.balance, s.currency)} (إجمالي الإيرادات ${formatAmountAr(s.allTime.totalIncome, s.currency)} − إجمالي المصروفات ${formatAmountAr(s.allTime.totalExpense, s.currency)}).`;
  }

  return `ملخصك المالي الحقيقي:\n• إجمالي الإيرادات: ${formatAmountAr(s.allTime.totalIncome, s.currency)}\n• إجمالي المصروفات: ${formatAmountAr(s.allTime.totalExpense, s.currency)}\n• الرصيد الحالي: ${formatAmountAr(s.allTime.balance, s.currency)}\n• مصروفات هذا الشهر: ${formatAmountAr(s.thisMonth.expense, s.currency)}`;
}
