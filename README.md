# MoneyMind AI — المساعد المالي الشخصي بالذكاء الاصطناعي (iOS + Backend)

**MoneyMind AI** هو تطبيق iPhone متكامل لإدارة المصروفات والإيرادات بالصوت والذكاء الاصطناعي، مصمم بهوية **Apple Premium Light (مستوحى من iOS 27)** مع دعم كامل للغة العربية، اللهجة العراقية والفصحى، واتجاه RTL، والدينار العراقي (`IQD`) كعملة افتراضية.

---

## المميزات الأساسية

- **تسجيل صوتي ذكي باللهجة العراقية والفصحى (AI Voice)**:
  - تحويل الصوت إلى نص عبر **OpenAI Speech-to-Text API** (على السيرفر فقط).
  - استخراج عملية واحدة أو عدة عمليات من تسجيل صوتي واحد.
  - أمثلة مدعومة: *"اشتريت غداء بعشرة آلاف دينار"*، *"دفعت 25 ألف للبنزين"*، *"استلمت راتبي مليون ونصف"*، *"اشتريت ملابس بـ 75 ألف"*، *"استلمت 50 ألف من العمل"*.
  - مراجعة العمليات وتعديل المبلغ والتصنيف والوصف، وطلب التوضيح عند عدم وضوح المبلغ، **وعدم الحفظ قبل موافقة المستخدم الصريحة**.
- **ذاكرة مالية شخصية معزولة لكل مستخدم (Financial Memory)**:
  - يتعلم النظام تفضيلاتك وأسماء المتاجر والتصحيحات السابقة (مثل: *"مطعم أبو علي"* ← *"المطاعم والطعام"*).
  - فصل تام بين ذاكرة وبيانات كل مستخدم في قاعدة البيانات.
- **مساعد مالي ذكي يعتمد على البيانات الحقيقية (AI Assistant)**:
  - جميع الحسابات والإحصائيات تُنفذ برمجياً بدقة من قاعدة بيانات PostgreSQL قبل صياغة الإجابة (لا يوجد تخمين للأرقام).
- **تحليلات مالية تفاعلية (Swift Charts)**:
  - مقارنة شهرية، توزيع المصروفات حسب التصنيفات (Donut Chart)، أكثر التصنيفات إنفاقاً، ورسم بياني للنشاط اليومي.
- **الأمان والخصوصية**:
  - لا توجد أي مفاتيح API داخل تطبيق iPhone.
  - تخزين JWT Access/Refresh Tokens داخل **iOS Keychain**.
  - دعم القفل البيومتري عبر **Face ID / Touch ID**.
  - عدم تسجيل البيانات المالية الحساسة في سجلات السيرفر (Privacy-Safe Redacting Logger).
  - إمكانية مسح البيانات المالية أو حذف الحساب نهائياً من داخل الإعدادات.

---

## هيكل المشروع

```text
MoneyMind-AI/
├── backend/                          # الخادم (Node.js + TypeScript + Express + PostgreSQL + OpenAI)
│   ├── database/migrations/          # ملفات SQL Migration لقاعدة البيانات
│   │   └── 001_initial_schema.sql    # جداول users, transactions, categories, user_settings, financial_memories, ai_conversations, voice_sessions, refresh_tokens
│   ├── src/
│   │   ├── config/                   # التحقق من متغيرات البيئة (Zod)
│   │   ├── database/                 # اتصال PostgreSQL وتشغيل Migrations وتصنيفات افتراضية
│   │   ├── docs/                     # توثيق OpenAPI 3.0 (/api/docs)
│   │   ├── middleware/               # مصادقة JWT ومعالجة الأخطاء
│   │   ├── routes/                   # نقاط نهاية REST API
│   │   ├── services/                 # منطق الأعمال، OpenAI، التحليلات، الذاكرة المالية
│   │   └── utils/                    # معالج الأرقام العربية/العراقية وLogger آمن للخصوصية
│   ├── tests/                        # اختبارات وحدة وتكامل شاملة ضد PostgreSQL حقيقي
│   └── Dockerfile                    # صورة Docker جاهزة للإنتاج
├── ios/MoneyMindAI/                  # مشروع iOS قابل للفتح مباشرة في Xcode
│   ├── MoneyMindAI.xcodeproj         # ملف مشروع Xcode جاهز
│   ├── project.yml                   # ملف XcodeGen اختياري لإعادة التوليد
│   ├── MoneyMindAI/
│   │   ├── App/                      # MoneyMindAIApp و AppState
│   │   ├── Views/                    # Dashboard, Voice, Transactions, Analytics, Assistant, Settings, Developer, Auth, Components
│   │   ├── ViewModels/               # @Observable ViewModels
│   │   ├── Models/                   # Codable Models
│   │   ├── Services/                 # Transaction, Category, Analytics, Settings Services
│   │   ├── Networking/               # APIClient, APIConfig, APIEndpoints, APIError
│   │   ├── Authentication/           # KeychainManager, BiometricAuthManager, AuthService
│   │   ├── AI/                       # VoiceRecordingService (AVFoundation), VoiceProcessingService, AIAssistantService, FinancialMemoryService
│   │   ├── Utilities/                # CurrencyFormatter, ArabicNumberConverter, DateHelpers
│   │   └── Resources/                # Info.plist, PrivacyInfo.xcprivacy, Assets.xcassets
│   └── MoneyMindAITests/             # اختبارات XCTest
├── docker-compose.yml                # تشغيل Backend + PostgreSQL 16 محلياً
├── render.yaml                       # إعداد جاهز للنشر على Render
└── .env.example                      # قالب متغيرات البيئة (بدون أي مفاتيح حقيقية)
```

---

## طريقة التشغيل

### 1. إعداد وتشغيل الـ Backend وقاعدة البيانات PostgreSQL

1. انسخ ملف البيئة وضع مفاتيحك الحقيقية في `backend/.env`:
   ```bash
   cp .env.example backend/.env
   ```
2. افتح `backend/.env` وعدّل القيم التالية:
   - `OPENAI_API_KEY`: مفتاح OpenAI الخاص بك (مطلوب لتحويل الصوت إلى نص والذكاء الاصطناعي المتقدم).
   - `JWT_ACCESS_SECRET` و `JWT_REFRESH_SECRET`: مفاتيح عشوائية قوية (32 حرفاً فأكثر).
   - `DATABASE_URL`: رابط قاعدة بيانات PostgreSQL.

3. التشغيل السريع باستخدام **Docker Compose**:
   ```bash
   docker compose up --build
   ```
   أو التشغيل اليدوي مع PostgreSQL محلي:
   ```bash
   cd backend
   npm install
   npm run migrate
   npm run dev
   ```

4. بعد التشغيل:
   - فحص الحالة: `http://localhost:8080/health`
   - توثيق الـ API التفاعلي (Swagger): `http://localhost:8080/api/docs`

### 2. تشغيل الاختبارات الآلية للـ Backend

```bash
cd backend
npm run typecheck
npm run build
npm test
```

### 3. فتح وتشغيل تطبيق iPhone في Xcode

1. على جهاز **Mac** مثبت عليه **Xcode 16+**، افتح المشروع مباشرة:
   ```bash
   open ios/MoneyMindAI/MoneyMindAI.xcodeproj
   ```
2. اختر جهاز iPhone أو Simulator (iOS 18.0+) واضغط **Run (`⌘R`)**.
3. لضبط رابط السيرفر:
   - للتجربة على Simulator مع سيرفر محلي: يعمل افتراضياً على `http://127.0.0.1:8080`.
   - للإنتاج أو التجربة على iPhone حقيقي: عدّل `API_BASE_URL` داخل `ios/MoneyMindAI/MoneyMindAI/Resources/Info.plist` إلى رابط HTTPS الخاص بالخادم المنشور، أو اضبطه من شاشة تسجيل الدخول داخل التطبيق («إعدادات خادم الـ API»).

---

## النشر على الاستضافة (Deployment)

- **Render**: يحتوي المستودع على ملف `render.yaml` جاهز — اربط المستودع في Render وأضف `OPENAI_API_KEY` في Environment Variables.
- **Railway / Fly.io / Cloud Run / VPS**: استخدم `backend/Dockerfile` مع قاعدة بيانات PostgreSQL 16 واضبط المتغيرات الموضحة في `.env.example`.

---

## نقاط نهاية الـ API الرئيسية

| المجموعة | المسار | الوظيفة |
|---|---|---|
| المصادقة | `POST /api/v1/auth/register` • `POST /api/v1/auth/login` • `POST /api/v1/auth/refresh` | تسجيل حساب ودخول وتجديد الجلسة |
| الحساب | `DELETE /api/v1/account/data` • `DELETE /api/v1/account` | مسح البيانات المالية أو حذف الحساب نهائياً |
| العمليات | `GET/POST /api/v1/transactions` • `PATCH/DELETE /api/v1/transactions/:id` | البحث والفلترة وإدارة الإيرادات والمصروفات |
| التصنيفات | `GET/POST/PATCH/DELETE /api/v1/categories` | إدارة تصنيفات المستخدم |
| التحليلات | `GET /api/v1/analytics/dashboard` • `GET /api/v1/analytics/summary` | إحصائيات ورسوم بيانية محسوبة من PostgreSQL |
| الصوت الذكي | `POST /api/v1/voice/transcribe` • `POST /api/v1/voice/parse-text` • `POST /api/v1/voice/sessions/:id/clarify` • `POST /api/v1/voice/sessions/:id/confirm` | تحويل الصوت واستخراج العمليات والتوضيح والتأكيد |
| المساعد الذكي | `GET/POST/DELETE /api/v1/assistant/messages` | محادثة مالية معتمدة على البيانات الحقيقية |
| الذاكرة المالية | `GET/POST/DELETE /api/v1/memories` | إدارة الذاكرة المالية المعزولة للمستخدم |
| الإعدادات | `GET/PATCH /api/v1/settings` | العملة، اللغة، الأرقام، Face ID |

---

## عن المطور — Developer

- **الاسم**: محمد باسم (**Mohammed Bassem**)
- **Telegram**: [https://t.me/mb_17](https://t.me/mb_17)
- **WhatsApp**: [https://wa.me/9647901575371](https://wa.me/9647901575371)

---

*Developed by Mohammed Bassem*
