/// تنظیمات عمومی اپ.
///
/// فقط کلید publishable اینجا قرار دارد. هیچ کلید محرمانه‌ای نباید در اپ باشد.
class AppConfig {
  const AppConfig._();

  static const String supabaseUrl = String.fromEnvironment(
    'SUPABASE_URL',
    defaultValue: 'https://yusqzyavmteuzrnqmbhl.supabase.co',
  );

  static const String supabasePublishableKey = String.fromEnvironment(
    'SUPABASE_PUBLISHABLE_KEY',
    defaultValue: 'sb_publishable_rxW4jUI9yHckZE25sDP9qg_YmrQDNDs',
  );

  /// آدرس عمومی پشتیبانی (اختیاری). اگر خالی باشد، صفحه پشتیبانی فقط راهنما
  /// و شناسه کاربر را نشان می‌دهد.
  static const String supportUrl = String.fromEnvironment('SUPPORT_URL');

  /// ایمیل رسمی پشتیبانی جایزک (در قوانین، پشتیبانی و پنل ادمین).
  static const String supportEmail = 'rooyaa.studio@gmail.com';

  static const int minWithdrawToman = 100000;
  static const int maxUploadBytes = 3 * 1024 * 1024;

  /// حداکثر تعداد عکس/مدرک برای هر درخواست.
  static const int maxProofsPerRequest = 3;
  static const int resendSeconds = 60;
  static const int otpLength = 6;

  /// نسخهٔ نمایشی اپ (versionName) برای مقایسه با min_version سرور.
  static const String appVersion = '1.1.5';

  /// پیام‌های پیش‌فرض وقتی پیام سرور خالی است.
  static const String defaultLockMessage =
      'در حال حاضر اپ جایزک به‌طور موقت قفل است. لطفاً بعداً دوباره سر بزن.';
  static const String defaultUpdateMessage =
      'نسخهٔ جدید جایزک منتشر شد. برای ادامه، نسخهٔ جدید را دانلود و نصب کن.';
}
