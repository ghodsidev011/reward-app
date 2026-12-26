# جایزک (Jaizek)

اپ اندروید پاداش نقدی: کاربر با کد معرف در سرویس‌های همکار ثبت‌نام می‌کند، عکس مدرک را می‌فرستد، ادمین مدرک را بررسی می‌کند و پس از تأیید، پاداش به موجودی قابل برداشت اضافه می‌شود. برداشت به‌صورت دستی و فقط بالای ۱۰۰٬۰۰۰ تومان انجام می‌شود.

- زبان و رابط: Flutter، فارسی و RTL، فونت وزیرمتن (داخل اپ)
- بک‌اند: Supabase (Auth پیامکی، Postgres با RLS، Storage خصوصی)
- پنل ادمین: جدا و آنلاین روی Cloudflare Pages؛ این مخزن به آن دست نمی‌زند

## امکانات

- ورود با شماره موبایل و کد پیامکی ۶ رقمی از طریق Supabase Auth، همراه با **نام کاربری اختیاری و یکتا** (فقط حروف انگلیسی، عدد و `_`، ۳ تا ۳۰ کاراکتر). اگر نام کاربری خالی باشد یا کاربر آن را وارد نکند، نام نمایشی «کاربر» است. نام کاربری از نام نمایشی جداست و در `profiles.username` ذخیره می‌شود؛ نام تکراری با RPC `set_username` خطای روشن (`username_taken`) می‌دهد و کاربر می‌تواند در همان صفحه نام دیگری انتخاب کند یا بدون نام کاربری ادامه دهد.
- صفحهٔ اجباری «قوانین و شرایط جایزک» بعد از ورود و قبل از صفحهٔ اصلی؛ ذخیرهٔ `terms_version` و `terms_accepted_at` در `profiles` با RPC `accept_terms` (اگر نسخهٔ قوانین بالا برود، دوباره نشان داده می‌شود)
- خانه و لیست سرویس‌های فعال با پاداش هر کمپین؛ قفل خودکار سرویس‌های تأییدشده و کمپین‌های پر شده
- جزئیات سرویس: کد معرف و کپی، لینک ثبت‌نام، شرایط، راهنمای مدرک، دلایل رد؛ دکمهٔ ثبت درخواست برای سرویس تأییدشده یا کمپین پر شده غیرفعال است
- ثبت درخواست با **تا ۳ عکس/مدرک** برای هر درخواست: انتخاب چند عکس، حداکثر ۳ مگابایت برای هر عکس (JPG/PNG)، پیام خطای روشن برای همان عکس بزرگ‌تر از ۳ مگابایت، نمایش پیشرفت آپلود برای هر عکس و ادامهٔ آپلود بقیه عکس‌ها اگر یکی خطا داد؛ محاسبه SHA-256 و آپلود در باکت خصوصی. سقف ۳ مدرک سمت دیتابیس هم با تریگر اعمال می‌شود. ارسال دوباره فقط بعد از رد شدن درخواست مجاز است
- درخواست‌های من با همه وضعیت‌ها و یادداشت بررسی ادمین؛ امکان افزودن مدرک جدید (تا سقف ۳ عکس برای هر درخواست)
- **کنترل سروری اپ (قفل موقت و آپدیت اجباری)**: اپ در شروع و هر بار که به سرور درخواست می‌زند جدول `app_config` را می‌خواند. اگر `locked` درست باشد، صفحهٔ قفل تمام‌صفحه با `lock_message` (یا پیام پیش‌فرض فارسی) نشان داده می‌شود و کار با اپ بسته می‌ماند. اگر نسخهٔ اپ از `min_version` کمتر باشد، دیالوگ اجباری آپدیت با `update_message` و دکمهٔ «دانلود نسخه جدید» (باز کردن `download_url` در مرورگر) نمایش داده می‌شود که با دکمهٔ برگشت بسته نمی‌شود. اگر اینترنت نبود یا خواندن تنظیمات خطا داد، مقدار پیش‌فرض (`locked=false` و `min_version` خالی) می‌ماند و اپ عادی کار می‌کند. پنل ادمین تغییری نکرده است.
- **پاک‌سازی خودکار مدارک بررسی‌شده**: ۴ روز بعد از زمان بررسی (`reviewed_at`) درخواست‌های تأیید/ردشده، همهٔ عکس‌های آن درخواست با هم از باکت `user-documents` (از طریق Storage API) و جدول `documents` حذف می‌شوند؛ مدارک بررسی‌نشده هرگز حذف نمی‌شوند. جزئیات راه‌اندازی در بخش SQL آمده است.
- کیف پول: موجودی از RPC `available_balance`، تاریخچه برداشت‌ها، ثبت برداشت با RPC `request_payout_v2` به همراه نام و نام خانوادگی صاحب حساب و تیک اجباری «این شماره کارت به نام خودم است و مسئولیت صحت آن با من است» (کل موجودی، فقط بالای حداقل)
- پروفایل: نمایش شماره، نمایش و ویرایش نام نمایشی، نمایش و ویرایش/حذف نام کاربری، خروج از حساب
- پشتیبانی (سوالات پرتکرار + کپی شناسه کاربر + ایمیل `rooyaa.studio@gmail.com`) و قوانین و حریم خصوصی با همین ایمیل
- نمایش خطای سالم و فارسی در صورت قطعی اینترنت یا خطای سرور
- اپ هیچ دکمه یا مسیر ادمین ندارد؛ تأیید/رد، مشاهدهٔ مدارک دیگران و برداشت‌ها فقط از پنل وب با حساب عضو `admin_users` انجام می‌شود

## ساختار

```
lib/
  main.dart                 راه‌اندازی Supabase و اجرای اپ
  app.dart                  AppScope، MaterialApp و AuthGate
  config.dart               آدرس Supabase، کلید publishable و ثابت‌ها
  theme.dart                رنگ‌ها و تم نارنجی جایزک
  models.dart               مدل‌های منطبق با جدول‌های واقعی
  terms.dart                نسخه و متن کامل قوانین و شرایط جایزک
  data/reward_repository.dart  قرارداد داده + پیاده‌سازی Supabase + ذخیره نشست در Keystore
  services/proof_picker.dart    انتخاب عکس و بررسی نوع/حجم
  screens/                  صفحات اپ
  utils/                    قالب‌بندی فارسی، جلالی، Luhn، خطاها
  widgets/                  ویجت‌های مشترک
test/
  format_test.dart          تست‌های واحد
  widget_test.dart          تست‌های ویجتی جریان‌های اصلی (با مخزن ساختگی)
  real_backend_test.dart    تست یکپارچه Supabase واقعی (پیش‌فرض غیرفعال)
  real_otp_test.dart        تست دو مرحله‌ای OTP واقعی (پیش‌فرض غیرفعال)
```

## جدول‌ها و RPCهای استفاده‌شده

`services`، `campaigns`، `profiles`، `applications`، `documents`، `payouts`، `app_config`، باکت `user-documents`، و RPCهای `available_balance()`، `request_payout(p_card)`، `request_payout_v2(p_card, p_holder_name)`، `accept_terms(p_version)`، `set_username(p_username)`، `campaign_capacities()`، `admin_search_users(p_query)` و `admin_user_details(p_user)`.

تصمیم‌های مالی سمت سرور است: اپ فقط `user_id` و `campaign_id` را در `applications` درج می‌کند و وضعیت/مبلغ را تعیین نمی‌کند. تریگر دیتابیس درج را به وضعیت `submitted` برمی‌گرداند، درخواست دوباره برای سرویس/کمپین تأییدشده را با خطای `already_approved` رد می‌کند و وقتی سقف `campaigns.max_approved` پر باشد خطای `campaign_full` می‌دهد. `request_payout_v2` منطق `request_payout` را صدا می‌زند و نام صاحب حساب را در `payouts.account_holder` ذخیره می‌کند.

- `profiles.terms_version` / `terms_accepted_at`: نسخه و زمان پذیرش قوانین
- `profiles.username`: نام کاربری اختیاری و یکتا (ایندکس یکتای جزئی روی `lower(username)` و CHECK قالب `^[a-z0-9_]{3,30}$`)؛ نام نمایشی در `profiles.full_name` است و خالی بودنش در اپ و پنل «کاربر» نمایش داده می‌شود
- `payouts.account_holder`: نام و نام خانوادگی صاحب حساب
- `campaigns.max_approved`: سقف درخواست‌های تأییدشده (`null` یا `0` = بدون محدودیت)؛ وضعیت‌های شمرده‌شده: `approved`، `ready_for_payment`، `paid`

## اجرا و تست

```bash
flutter pub get
bash tool/prepare_assets.sh   # دانلود فونت وزیرمتن + ساخت لوگو و آیکون‌ها
flutter analyze
flutter test
flutter build apk --release
```

فونت‌ها و لوگو و آیکون‌های تولیدی در گیت نگهداری نمی‌شوند و اسکریپت بالا آن‌ها را می‌سازد.

تست‌های واقعی (نیازمند متغیر محیطی؛ خروجی APK به آن‌ها وابسته نیست):

```bash
# خواندن داده‌های واقعی با refresh token یک کاربر آزمایشی
RUN_REAL_BACKEND=1 REAL_REFRESH_TOKEN=... flutter test test/real_backend_test.dart

# تست OTP واقعی؛ ابتدا کد ارسال می‌شود، سپس کد دریافتی در مرحله دوم داده می‌شود
REAL_OTP_PHASE=send flutter test test/real_otp_test.dart
REAL_OTP_PHASE=verify REAL_OTP_CODE=...... flutter test test/real_otp_test.dart
```

## پنل ادمین و SQL لازم (قدم‌به‌قدم برای احسان)

پنل مدیریت در `admin/index.html` است (رابط فارسی راست‌به‌چپ، با supabase-js نسخهٔ دقیق `2.120.1` از CDN همراه با SRI و همان کلید publishable). برای آپلود در Cloudflare Pages، محتوای به‌روز پوشه `admin/` یا `admin-panel.zip` جدید را بدهید.

امکانات پنل: نمایش کامل کاربر و درخواست، همهٔ مدارک یک درخواست با بندانگشتی و لایت‌باکس دارای زوم (دکمه‌های +/−، دوبار کلیک، Ctrl+چرخ ماوس)، باز کردن در تب جدید و دانلود (PDF و فایل غیرتصویری هم لینک باز کردن دارد)، نمایش و کپی شماره کارت و **نام صاحب حساب در همان ردیف کنار کارت**، ثبت پرداخت، تب جدید **«کاربران»** برای جست‌وجو با نام کاربری/نام نمایشی/شماره موبایل و مشاهدهٔ جزئیات هر کاربر (نام کاربری، نام نمایشی، موبایل، موجودی/درآمد، همهٔ درخواست‌ها با سرویس/کمپین/وضعیت/تاریخ، همهٔ برداشت‌ها با مبلغ/وضعیت/شماره کارت، مدارک آپلودشده و وضعیت تأیید قوانین)، و بخش کامل «سرویس‌ها و کمپین‌ها» شامل افزودن/ویرایش/حذف امن/فعال‌غیرفعال کردن سرویس و کمپین (حذف با تأیید انجام می‌شود و سرویس را از پنل و اپ مخفی می‌کند؛ درخواست‌ها و مدارک ثبت‌شدهٔ کاربران دست‌نخورده می‌مانند)، تعیین سقف تعداد درخواست تأییدشده (خالی یا ۰ = بدون محدودیت، یا عددی مثل ۸)، نمایش «پر شده / قفل» وقتی سقف پر است، و ایمیل پشتیبانی `rooyaa.studio@gmail.com` در فوتر.

### SQLهایی که باید در Supabase → SQL Editor اجرا کنی (به همین ترتیب)

**قدم ۱ — اگر قبلاً اجرا نکرده‌ای، فایل `supabase/admin_panel.sql` را کامل اجرا کن.** این فایل جدول `admin_users`، تابع `jaizek_is_admin()`، RPCهای `admin_application_details`، `admin_payout_details`، `admin_get_card` (نمایش شماره کارت)، `admin_set_status` (تغییر وضعیت درخواست با همان قوانین تریگر)، `admin_mark_paid` (ثبت پرداخت با شماره پیگیری و جلوگیری از ثبت دوباره)، سیاست‌های RLS ادمین برای خواندن درخواست‌ها/مدارک/برداشت‌های همهٔ کاربران و سیاست SELECT ادمین روی باکت `user-documents` در جدول `storage.objects` را می‌سازد. (اگر قبلاً اجرا شده، اجرای دوباره‌اش بی‌خطر است.)

**قدم ۲ — فایل `supabase/migration_terms_payouts_campaigns.sql` را کامل اجرا کن.** این فایل:
- ستون‌های `profiles.terms_version` و `profiles.terms_accepted_at`، RPC `accept_terms(p_version)` (فقط نسخهٔ جاری قوانین را می‌پذیرد) و تریگر `jaizek_protect_terms_columns` که جلوی تغییر مستقیم این دو ستون از API را می‌گیرد
- ستون `payouts.account_holder` و RPC `request_payout_v2(p_card, p_holder_name)`
- ستون `campaigns.max_approved` (با CHECK بزرگ‌تر یا مساوی صفر) و RPC `campaign_capacities()`
- تریگر `jaizek_enforce_application_rules` روی `applications`: وضعیت درج اجباری `submitted`، خطای `already_approved` برای درخواست دوباره بعد از تأیید (همان کمپین یا همان سرویس)، و خطای `campaign_full` وقتی سقف کمپین پر است
- حذف قید یکتای کامل `(user_id, campaign_id)` (اگر باشد) و ساخت ایندکس یکتای جزئی که ردیف‌های `rejected` و `cancelled` را حساب نمی‌کند تا ارسال دوباره بعد از رد شدن ممکن باشد
- سیاست‌های RLS سخت‌گیرانه (restrictive) برای `profiles`، `applications`، `documents`، `payouts`، `admin_users`، `services` و `campaigns`؛ نوشتن سرویس/کمپین فقط برای ادمین و تغییر مستقیم درخواست/برداشت/مدارک برای کاربر عادی ممنوع
- `REVOKE` اجرای RPCهای ادمین از `public` و `anon` و نگه داشتن آن فقط برای `authenticated` (خود RPCها هم ادمین بودن را چک می‌کنند)

**قدم ۳ — اگر قدم ۲ را قبلاً در دیتابیس اجرا کرده‌ای، فایل `supabase/migration_terms_lock.sql` را کامل اجرا کن.** این فایل فقط بخش قوانین را به‌روز می‌کند: `accept_terms` را سخت‌گیر می‌کند (فقط نسخهٔ جاری قوانین، الان ۲) و تریگر `jaizek_protect_terms_columns` را روی `profiles` می‌سازد. اجرای دوباره‌اش بی‌خطر است.

نکته: این فایل‌ها را کامل و یک‌جا اجرا کن؛ اگر پیام `already exists` گرفتی یعنی قبلاً ساخته شده و مشکلی نیست. اگر می‌خواهی فقط تکه‌تکه اجرا کنی، ترتیب مهم است: اول `admin_users` و `jaizek_is_admin()` (از `admin_panel.sql`)، بعد مابقی.

**قدم ۴ — فایل `supabase/migration_username.sql` را کامل اجرا کن.** این فایل ستون `profiles.username`، ایندکس یکتای `jaizek_profiles_username_unique` روی `lower(username)`، CHECK قالب نام کاربری، تریگر `jaizek_normalize_username` و RPC امن `set_username(p_username)` را می‌سازد (فقط برای کاربر لاگین‌شده؛ خطاهای `username_taken` و `invalid_username`). اجرای دوباره‌اش بی‌خطر است.

**قدم ۵ — فایل `supabase/migration_admin_users_search.sql` را کامل اجرا کن.** این فایل دو RPC امن ادمین می‌سازد: `admin_search_users(p_query)` برای جست‌وجوی کاربران با نام کاربری/نام نمایشی/شماره موبایل و `admin_user_details(p_user)` برای جزئیات کامل کاربر (پروفایل، حساب، قوانین، موجودی/درآمد، درخواست‌ها، برداشت‌ها با شماره کارت، مدارک). هر دو `security definer` هستند، فقط با `jaizek_is_admin()` جواب می‌دهند و از `public` و `anon` گرفته شده‌اند. پیش‌نیاز: اجرای `admin_panel.sql` (برای `jaizek_is_admin` و `admin_get_card`). اجرای دوباره‌اش بی‌خطر است.

**قدم ۶ — حساب ادمین خودت را در `admin_users` ثبت کن.** اول شناسهٔ حساب مدیر را پیدا کن:

```sql
select id, email, phone, created_at from auth.users order by created_at;
```

سپس با ایمیل (یا شناسهٔ کاربری) خودت:

```sql
insert into public.admin_users (user_id)
select id from auth.users where email = 'ایمیل-مدیر-خودت@example.com'
on conflict (user_id) do nothing;

-- بررسی:
select * from public.admin_users;
```

**قدم ۷ — فایل `supabase/migration_documents_cleanup.sql` را کامل اجرا کن.** این فایل:
- تریگر `jaizek_documents_limit` را روی `documents` می‌سازد که درج بیش از ۳ مدرک برای هر درخواست را با خطای `too_many_documents` رد می‌کند (پیام فارسی در اپ: «حداکثر ۳ عکس برای هر درخواست مجاز است.»)
- تابع امن `jaizek_cleanup_reviewed_documents()` را می‌سازد: فقط درخواست‌های با وضعیت `approved` / `rejected` / `ready_for_payment` / `paid` که `reviewed_at` آن‌ها حداقل ۴ روز گذشته است را انتخاب می‌کند، همهٔ فایل‌های آن‌ها را از طریق Storage API (نه حذف مستقیم از `storage.objects`) پاک می‌کند و سپس ردیف‌های `documents` همان درخواست را حذف می‌کند. مدارک بررسی‌نشده یا `needs_correction` هرگز حذف نمی‌شوند. اجرای این تابع از `public`، `anon` و `authenticated` گرفته شده و اپ به آن دسترسی ندارد.
- اگر `pg_cron` فعال باشد، job روزانه `jaizek_cleanup_reviewed_documents` را برای ساعت `0 3 * * *` (۳ بامداد UTC) زمان‌بندی می‌کند.

**راه‌اندازی پاک‌سازی خودکار (دقیقاً در داشبورد Supabase):**
1. **Database → Extensions**: افزونهٔ `pg_net` را فعال کن (برای صدا زدن Storage API لازم است).
2. **Integrations → Cron** (یا **Database → Extensions**): افزونهٔ `pg_cron` را فعال کن. اگر Cron در داشبورد فعال شد، همین فایل SQL را یک بار دیگر اجرا کن تا job روزانه خودکار ساخته شود.
3. **Vault**: کلید `service_role` را از **Project Settings → API** بردار و در **SQL Editor** این را اجرا کن (کلید را در اپ، مخزن یا پیام نگذار):

```sql
select vault.create_secret('SERVICE_ROLE_KEY_HERE', 'jaizek_service_role_key', 'Jaizek document cleanup');
-- اگر قبلاً ساخته شده:
-- select vault.update_secret((select id from vault.secrets where name = 'jaizek_service_role_key'), 'SERVICE_ROLE_KEY_HERE');
```

4. **اگر `pg_cron` را نمی‌خواهی یا فعال نمی‌شود (مسیر جایگزین):** در داشبورد به **Integrations → Cron → Create job** برو و این job را بساز:
   - نام: `jaizek_cleanup_reviewed_documents`
   - زمان‌بندی: `0 3 * * *` (هر روز ۳ بامداد UTC)
   - دستور SQL: `select public.jaizek_cleanup_reviewed_documents();`

   اگر بخش Cron را در داشبورد نمی‌بینی، اول از **Database → Extensions** افزونهٔ `pg_cron` را فعال کن؛ بعد job بالا را بساز یا این را در SQL Editor اجرا کن:

```sql
select cron.schedule(
  'jaizek_cleanup_reviewed_documents',
  '0 3 * * *',
  $$select public.jaizek_cleanup_reviewed_documents();$$
);
```

   برای تست دستی پاک‌سازی (فقط بعد از گذاشتن secret در Vault و فعال بودن `pg_net`):

```sql
select public.jaizek_cleanup_reviewed_documents();
```

**قدم ۸ — بررسی سریع بعد از اجرا (اختیاری ولی مفید):**

```sql
-- ستون‌ها ساخته شده‌اند؟
select column_name from information_schema.columns
where table_schema = 'public' and table_name in ('profiles','payouts','campaigns')
  and column_name in ('terms_version','terms_accepted_at','account_holder','max_approved','username');

-- سیاست SELECT ادمین روی Storage ساخته شده؟ (از admin_panel.sql)
select policyname, cmd, roles from pg_policies
where schemaname = 'storage' and tablename = 'objects';

-- توابع جدید موجودند؟
select proname from pg_proc p join pg_namespace n on n.oid = p.pronamespace
where n.nspname = 'public'
  and proname in ('accept_terms','set_username','request_payout_v2','campaign_capacities','jaizek_enforce_application_rules','jaizek_protect_terms_columns','jaizek_cleanup_reviewed_documents','admin_application_details','admin_payout_details','admin_set_status','admin_get_card','admin_mark_paid','admin_search_users','admin_user_details');

-- تریگر محافظ ستون‌های قوانین و سقف ۳ مدرک ساخته شده‌اند؟
select tgname from pg_trigger
where tgname in ('jaizek_protect_terms_columns','jaizek_documents_limit');

-- job پاک‌سازی (اگر pg_cron فعال باشد)
select jobname, schedule, active from cron.job
where jobname = 'jaizek_cleanup_reviewed_documents';
```

اگر سیاست SELECT ادمین روی `storage.objects` در خروجی نبود، فایل `supabase/admin_panel.sql` را دوباره اجرا کن (بخش Storage آن) تا پنل بتواند برای مدارک همهٔ کاربران لینک امضاشده بسازد.

**قدم ۹ — فایل `supabase/migration_app_config.sql` را کامل اجرا کن.** این فایل جدول `app_config` با یک ردیف ثابت (`id = 1`) و ستون‌های `locked`، `lock_message`، `min_version`، `update_message` و `download_url` را می‌سازد. RLS فقط خواندن را برای کاربران اپ (`anon` و `authenticated`) باز می‌کند؛ تغییر ردیف فقط از داشبورد Supabase/SQL Editor ممکن است و اپ هیچ راهی برای تغییرش ندارد. اجرای دوباره بی‌خطر است.

**قفل کردن اپ (بدون انتشار نسخه جدید)** — در Supabase → SQL Editor:

```sql
-- قفل با پیام دلخواه:
update public.app_config
set locked = true,
    lock_message = 'اپ برای تعمیرات موقتاً قفل است. لطفاً بعداً سر بزن.'
where id = 1;

-- باز کردن:
update public.app_config set locked = false where id = 1;
```

**آپدیت اجباری نسخه‌های قدیمی** — مثلاً نسخه‌های کمتر از 1.1.6:
```sql
update public.app_config
set min_version = '1.1.6',
    update_message = 'برای ادامه، نسخهٔ جدید جایزک را نصب کن.',
    download_url = 'https://github.com/ghodsidev011/reward-app/releases/download/v1.1.6/app-release.apk'
where id = 1;

-- خاموش کردن آپدیت اجباری:
update public.app_config set min_version = '' where id = 1;
```

اگر `lock_message` یا `update_message` خالی باشد، اپ پیام پیش‌فرض فارسی نشان می‌دهد. اگر `min_version` خالی باشد، آپدیت اجباری فعال نیست. اگر اپ به سرور دسترسی نداشته باشد، قفل یا آپدیت اجباری نشان داده نمی‌شود. اپ تنظیمات را در شروع و همراه هر درخواست به سرور دوباره می‌خواند؛ پس تغییر در جدول بدون انتشار نسخه جدید اعمال می‌شود.

**قدم ۱۰ — فایل `supabase/migration_service_delete.sql` را کامل اجرا کن.** این فایل ستون `deleted_at` را به `services` و `campaigns` اضافه می‌کند و RPCهای ادمین `admin_delete_service(p_service_id)` و `admin_delete_campaign(p_campaign_id)` را می‌سازد. حذف سرویس/کمپین به‌صورت بایگانی امن است: ردیف حذف فیزیکی نمی‌شود و درخواست‌ها، مدارک و سوابق مالی کاربران دست‌نخورده می‌مانند، اما سرویس/کمپین از فهرست پنل و اپ مخفی می‌شود. سیاست‌های SELECT هم به‌روز می‌شوند تا موارد بایگانی‌شده برای کاربر عادی دیده نشوند. اجرای دوباره‌اش بی‌خطر است.

**تغییر نسخهٔ قوانین در آینده:** در `lib/terms.dart` مقدار `kTermsVersion` را یکی زیاد کن و متن را به‌روز کن؛ کاربران بعد از ورود دوباره صفحهٔ قوانین را می‌بینند و باید تأیید کنند. همچنین عدد ۱ داخل تابع `accept_terms` را در دیتابیس با یک migration به نسخهٔ جدید تغییر بده، وگرنه پذیرش نسخهٔ جدید با خطای `invalid terms version` رد می‌شود.

## امنیت

- تنها کلید داخل اپ، کلید `publishable` Supabase است. هیچ کلید `service_role`، secret یا کلید پنل پیامک در کد و APK نیست.
- نشست کاربر با `flutter_secure_storage` در Android Keystore نگهداری می‌شود.
- `FLAG_SECURE` در `MainActivity` از اسکرین‌شات و ضبط صفحه جلوگیری می‌کند.
- R8/minify و حذف منابع بی‌استفاده در بیلد ریلیز فعال است.
- باکت `user-documents` خصوصی است و مسیر آپلود با شناسه کاربر شروع می‌شود.
- اپ فقط عکس JPG/PNG تا ۳ مگابایت می‌پذیرد و نوع فایل را از امضای بایت‌ها تشخیص می‌دهد؛ هر درخواست حداکثر ۳ مدرک دارد و سقف در دیتابیس هم با تریگر اعمال می‌شود.
- پاک‌سازی خودکار فقط با تابع امن سمت دیتابیس و از طریق Storage API انجام می‌شود؛ کلید `service_role` فقط در Supabase Vault است، نه در اپ یا مخزن، و کاربر عادی به تابع پاک‌سازی دسترسی اجرا ندارد.
- نام کاربری با ایندکس یکتای دیتابیس و RPC `set_username` یکتا می‌شود و نام تکراری خطای روشن می‌دهد.
- جدول `app_config` فقط برای کاربران اپ قابل خواندن است (`SELECT`) و هیچ سیاستی برای تغییر آن از سمت اپ وجود ندارد؛ قفل اپ و آپدیت اجباری فقط از داشبورد Supabase تغییر می‌کنند.
- قوانین در دیتابیس و RPC اعمال می‌شوند: تریگر `applications` جلوی درخواست دوباره بعد از تأیید و درخواست در کمپین پر را می‌گیرد؛ تریگر `jaizek_protect_terms_columns` جلوی تغییر مستقیم `terms_version` و `terms_accepted_at` از API را می‌گیرد و `accept_terms` فقط نسخهٔ معتبر را می‌پذیرد؛ RLS سخت‌گیرانه کاربر عادی را از تغییر وضعیت درخواست، برداشت‌ها، مدارک و سرویس‌ها/کمپین‌ها منع می‌کند؛ RPCهای ادمین از `anon` و `public` گرفته شده و فقط با `authenticated` و بررسی `jaizek_is_admin()` کار می‌کنند.

## امضای APK

کیف کلید ریلیز و رمز آن فقط در GitHub Secrets نگهداری می‌شود (`ANDROID_KEYSTORE_BASE64` و `ANDROID_KEY_PROPERTIES_BASE64`) و در زمان بیلد توسط ورک‌فلو به‌صورت موقت در `android/signing/` بازسازی می‌شود. هیچ فایل کلید یا رمزی در مخزن نیست.

## انتشار

گردش‌کار `.github/workflows/android-release.yml` با `workflow_dispatch` یا تگ `v*` بیلد می‌گیرد، تست‌ها را اجرا می‌کند، APK را به‌عنوان artifact ذخیره می‌کند و برای تگ، GitHub Release می‌سازد.
