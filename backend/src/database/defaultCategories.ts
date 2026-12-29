export interface DefaultCategorySeed {
  nameAr: string;
  nameEn: string;
  type: 'expense' | 'income';
  icon: string;
  colorHex: string;
}

export const DEFAULT_CATEGORIES: DefaultCategorySeed[] = [
  // Expenses
  { nameAr: 'المطاعم والطعام', nameEn: 'Food & Dining', type: 'expense', icon: 'fork.knife', colorHex: '#F97316' },
  { nameAr: 'الوقود والمواصلات', nameEn: 'Fuel & Transport', type: 'expense', icon: 'fuelpump.fill', colorHex: '#0EA5E9' },
  { nameAr: 'التسوق والملابس', nameEn: 'Shopping & Clothing', type: 'expense', icon: 'bag.fill', colorHex: '#EC4899' },
  { nameAr: 'السوبرماركت', nameEn: 'Groceries', type: 'expense', icon: 'cart.fill', colorHex: '#22C55E' },
  { nameAr: 'الفواتير والسكن', nameEn: 'Bills & Housing', type: 'expense', icon: 'house.fill', colorHex: '#6366F1' },
  { nameAr: 'الصحة والعلاج', nameEn: 'Health & Medical', type: 'expense', icon: 'cross.case.fill', colorHex: '#EF4444' },
  { nameAr: 'الترفيه والقهوة', nameEn: 'Entertainment & Cafe', type: 'expense', icon: 'cup.and.saucer.fill', colorHex: '#A855F7' },
  { nameAr: 'التعليم والتطوير', nameEn: 'Education', type: 'expense', icon: 'book.fill', colorHex: '#14B8A6' },
  { nameAr: 'الاتصالات والإنترنت', nameEn: 'Telecom & Internet', type: 'expense', icon: 'wifi', colorHex: '#3B82F6' },
  { nameAr: 'مصروفات أخرى', nameEn: 'Other Expenses', type: 'expense', icon: 'ellipsis.circle.fill', colorHex: '#64748B' },

  // Income
  { nameAr: 'الراتب', nameEn: 'Salary', type: 'income', icon: 'banknote.fill', colorHex: '#10B981' },
  { nameAr: 'العمل الحر والمشاريع', nameEn: 'Freelance & Work', type: 'income', icon: 'briefcase.fill', colorHex: '#059669' },
  { nameAr: 'الأرباح والاستثمار', nameEn: 'Investments & Profits', type: 'income', icon: 'chart.line.uptrend.xyaxis', colorHex: '#0D9488' },
  { nameAr: 'هدايا ومكافآت', nameEn: 'Gifts & Bonuses', type: 'income', icon: 'gift.fill', colorHex: '#16A34A' },
  { nameAr: 'إيرادات أخرى', nameEn: 'Other Income', type: 'income', icon: 'plus.circle.fill', colorHex: '#34D399' },
];
