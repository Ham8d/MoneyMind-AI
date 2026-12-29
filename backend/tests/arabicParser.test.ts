import { describe, expect, it } from 'vitest';
import {
  deterministicParseTranscript,
  normalizeArabicDigits,
  parseArabicAmount,
} from '../src/utils/arabicParser.js';
import { DEFAULT_CATEGORIES } from '../src/database/defaultCategories.js';

const mockCategories = DEFAULT_CATEGORIES.map((c, idx) => ({
  id: `cat-${idx}`,
  nameAr: c.nameAr,
  nameEn: c.nameEn,
  type: c.type,
}));

describe('Arabic & Iraqi Dialect Financial Parser', () => {
  it('normalizes Arabic-Indic digits accurately', () => {
    expect(normalizeArabicDigits('دفعت ٢٥ ألف دينار')).toBe('دفعت 25 ألف دينار');
    expect(normalizeArabicDigits('١٥٠٠٠٠٠')).toBe('1500000');
  });

  it('parses all five core Iraqi Arabic & MSA examples accurately', () => {
    expect(parseArabicAmount('اشتريت غداء بعشرة آلاف دينار')).toBe(10_000);
    expect(parseArabicAmount('دفعت 25 ألف للبنزين')).toBe(25_000);
    expect(parseArabicAmount('استلمت راتبي مليون ونصف')).toBe(1_500_000);
    expect(parseArabicAmount('اشتريت ملابس بـ 75 ألف')).toBe(75_000);
    expect(parseArabicAmount('استلمت 50 ألف من العمل')).toBe(50_000);
  });

  it('extracts multiple transactions from a single voice utterance', () => {
    const res = deterministicParseTranscript(
      'اشتريت غداء بعشرة آلاف دينار ودفعت 25 ألف للبنزين',
      'IQD',
      [],
      mockCategories
    );

    expect(res.needsClarification).toBe(false);
    expect(res.drafts).toHaveLength(2);
    expect(res.drafts[0]).toMatchObject({
      type: 'expense',
      amount: 10_000,
      currency: 'IQD',
      categoryName: 'المطاعم والطعام',
    });
    expect(res.drafts[1]).toMatchObject({
      type: 'expense',
      amount: 25_000,
      currency: 'IQD',
      categoryName: 'الوقود والمواصلات',
    });
  });

  it('requests clarification when amount is missing instead of guessing', () => {
    const res = deterministicParseTranscript(
      'اشتريت غداء من مطعم أبو علي',
      'IQD',
      [],
      mockCategories
    );

    expect(res.needsClarification).toBe(true);
    expect(res.drafts[0].amount).toBeNull();
    expect(res.clarificationQuestion).toContain('المبلغ غير واضح');
  });

  it('applies user personal financial memory before default heuristics', () => {
    const memories = [
      {
        id: 'mem-1',
        memoryType: 'merchant_category',
        keyPhrase: 'أبو علي',
        valueJson: { categoryName: 'المطاعم والطعام', type: 'expense' },
      },
    ];

    const res = deterministicParseTranscript(
      'دفعت 15 ألف في أبو علي',
      'IQD',
      memories,
      mockCategories
    );

    expect(res.needsClarification).toBe(false);
    expect(res.drafts[0].categoryName).toBe('المطاعم والطعام');
    expect(res.drafts[0].matchedMemoryId).toBe('mem-1');
  });
});
