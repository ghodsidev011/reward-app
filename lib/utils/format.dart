// ابزارهای قالب‌بندی فارسی، تاریخ جلالی، شماره موبایل و کارت بانکی.

import '../models.dart';

const List<String> _faDigits = [
  '۰',
  '۱',
  '۲',
  '۳',
  '۴',
  '۵',
  '۶',
  '۷',
  '۸',
  '۹',
];
const List<String> _jalaliMonths = [
  'فروردین',
  'اردیبهشت',
  'خرداد',
  'تیر',
  'مرداد',
  'شهریور',
  'مهر',
  'آبان',
  'آذر',
  'دی',
  'بهمن',
  'اسفند',
];

/// تبدیل ارقام فارسی و عربی به لاتین.
String normalizeDigits(String input) {
  final buffer = StringBuffer();
  for (final rune in input.runes) {
    if (rune >= 0x06F0 && rune <= 0x06F9) {
      buffer.write(rune - 0x06F0);
    } else if (rune >= 0x0660 && rune <= 0x0669) {
      buffer.write(rune - 0x0660);
    } else {
      buffer.writeCharCode(rune);
    }
  }
  return buffer.toString();
}

/// ارقام لاتین را به فارسی تبدیل می‌کند.
String toFaDigits(Object? value) {
  final text = value?.toString() ?? '';
  final buffer = StringBuffer();
  for (final rune in text.runes) {
    if (rune >= 0x30 && rune <= 0x39) {
      buffer.write(_faDigits[rune - 0x30]);
    } else {
      buffer.writeCharCode(rune);
    }
  }
  return buffer.toString();
}

/// فقط ارقام لاتین را نگه می‌دارد (ورودی فارسی هم پذیرفته می‌شود).
String digitsOnly(String input) {
  return normalizeDigits(input).replaceAll(RegExp(r'[^0-9]'), '');
}

/// عدد را با جداکننده هزارگان فارسی برمی‌گرداند؛ مثلاً ۶۰٬۰۰۰.
String formatNumberFa(int value) {
  final negative = value < 0;
  final digits = value.abs().toString();
  final buffer = StringBuffer();
  for (var i = 0; i < digits.length; i++) {
    if (i > 0 && (digits.length - i) % 3 == 0) {
      buffer.write('٬');
    }
    buffer.write(digits[i]);
  }
  final result = toFaDigits(buffer.toString());
  return negative ? '−$result' : result;
}

String formatToman(int value) => '${formatNumberFa(value)} تومان';

/// اعتبارسنجی نام کاربری اختیاری؛ خروجی null یعنی معتبر (یا خالی) است.
String? validateUsername(String input) {
  final value = input.trim();
  if (value.isEmpty) return null;
  if (!RegExp(r'^[A-Za-z0-9_]{3,30}$').hasMatch(value)) {
    return 'نام کاربری باید ۳ تا ۳۰ کاراکتر و فقط شامل حروف انگلیسی، عدد و _ باشد.';
  }
  return null;
}

/// اعتبارسنجی شماره موبایل ایرانی به شکل محلی ۰۹xxxxxxxxx.
bool isValidIranMobile(String input) {
  final digits = digitsOnly(input);
  return RegExp(r'^09\d{9}$').hasMatch(digits);
}

/// شماره ایرانی را به قالب E.164 مورد نیاز Supabase تبدیل می‌کند.
/// خروجی برای ورودی نامعتبر رشته خالی است.
String toE164Iran(String input) {
  var digits = digitsOnly(input);
  if (digits.startsWith('0098')) {
    digits = digits.substring(4);
  } else if (digits.startsWith('98') && digits.length >= 12) {
    digits = digits.substring(2);
  } else if (digits.startsWith('0')) {
    digits = digits.substring(1);
  }
  if (!RegExp(r'^9\d{9}$').hasMatch(digits)) return '';
  return '+98$digits';
}

/// نمایش خوانای شماره موبایل؛ مثلاً ۰۹۱۴ ۲۴۳ ۲۹۳۰.
String formatIranPhoneFa(String? raw) {
  if (raw == null) return '';
  var digits = digitsOnly(raw);
  if (digits.startsWith('0098')) {
    digits = digits.substring(4);
  } else if (digits.startsWith('98') && digits.length >= 12) {
    digits = digits.substring(2);
  }
  if (digits.startsWith('0')) {
    digits = digits.substring(1);
  }
  if (digits.length != 10) return toFaDigits(raw);
  return toFaDigits(
    '0${digits.substring(0, 3)} ${digits.substring(3, 6)} ${digits.substring(6)}',
  );
}

/// اعتبارسنجی الگوریتم Luhn برای شماره کارت ۱۶ رقمی.
bool isValidCardNumber(String input) {
  final digits = digitsOnly(input);
  if (!RegExp(r'^\d{16}$').hasMatch(digits)) return false;
  final first = digits[0];
  if (first != '6' && first != '5' && first != '4') return false;
  var sum = 0;
  for (var i = 0; i < digits.length; i++) {
    var value = digits.codeUnitAt(digits.length - 1 - i) - 48;
    if (i.isOdd) {
      value *= 2;
      if (value > 9) value -= 9;
    }
    sum += value;
  }
  return sum % 10 == 0;
}

/// چهار رقم آخر کارت را با ارقام فارسی برمی‌گرداند.
String cardLast4Fa(String? card) {
  final digits = digitsOnly(card ?? '');
  if (digits.length < 4) return '----';
  return toFaDigits(digits.substring(digits.length - 4));
}

String maskCardFa(String card) {
  final digits = digitsOnly(card);
  if (digits.length < 4) return '----';
  return '•••• ${toFaDigits(digits.substring(digits.length - 4))}';
}

List<int> gregorianToJalali(int gy, int gm, int gd) {
  const gDaysInMonth = [0, 31, 59, 90, 120, 151, 181, 212, 243, 273, 304, 334];
  final gy2 = gm > 2 ? gy + 1 : gy;
  var days =
      355666 +
      (365 * gy) +
      ((gy2 + 3) ~/ 4) -
      ((gy2 + 99) ~/ 100) +
      ((gy2 + 399) ~/ 400) +
      gd +
      gDaysInMonth[gm - 1];
  var jy = -1595 + 33 * (days ~/ 12053);
  days %= 12053;
  jy += 4 * (days ~/ 1461);
  days %= 1461;
  if (days > 365) {
    jy += (days - 1) ~/ 365;
    days = (days - 1) % 365;
  }
  int jm;
  int jd;
  if (days < 186) {
    jm = 1 + days ~/ 31;
    jd = 1 + days % 31;
  } else {
    jm = 7 + (days - 186) ~/ 30;
    jd = 1 + (days - 186) % 30;
  }
  return [jy, jm, jd];
}

/// تاریخ جلالی کوتاه؛ مثلاً «۲۸ آذر ۱۴۰۵».
String formatJalaliDate(DateTime? date, {bool withTime = false}) {
  if (date == null) return '—';
  final local = date.toLocal();
  final j = gregorianToJalali(local.year, local.month, local.day);
  final buffer = StringBuffer(
    '${toFaDigits(j[2])} ${_jalaliMonths[j[1] - 1]} ${toFaDigits(j[0])}',
  );
  if (withTime) {
    final hh = local.hour.toString().padLeft(2, '0');
    final mm = local.minute.toString().padLeft(2, '0');
    buffer.write('، ${toFaDigits(hh)}:${toFaDigits(mm)}');
  }
  return buffer.toString();
}

/// متن چندخطی شرایط/مدارک را به آیتم‌های تمیز تبدیل می‌کند.
List<String> splitLines(String? text) {
  if (text == null) return const [];
  return text
      .split(RegExp(r'\r?\n'))
      .map((line) => line.replaceFirst(RegExp(r'^\s*[-•*–—]\s*'), '').trim())
      .where((line) => line.isNotEmpty)
      .toList();
}

/// نوع واقعی تصویر را از روی امضای بایت‌ها تشخیص می‌دهد.
/// فقط JPG و PNG پذیرفته می‌شوند (هماهنگ با باکت user-documents).
class ImageKind {
  const ImageKind(this.mime, this.extension);

  final String mime;
  final String extension;
}

ImageKind? detectImageKind(List<int> bytes) {
  if (bytes.length >= 3 &&
      bytes[0] == 0xFF &&
      bytes[1] == 0xD8 &&
      bytes[2] == 0xFF) {
    return const ImageKind('image/jpeg', 'jpg');
  }
  if (bytes.length >= 8 &&
      bytes[0] == 0x89 &&
      bytes[1] == 0x50 &&
      bytes[2] == 0x4E &&
      bytes[3] == 0x47 &&
      bytes[4] == 0x0D &&
      bytes[5] == 0x0A &&
      bytes[6] == 0x1A &&
      bytes[7] == 0x0A) {
    return const ImageKind('image/png', 'png');
  }
  return null;
}

String formatFileSize(int bytes) {
  if (bytes < 1024) return '${toFaDigits(bytes)} بایت';
  if (bytes < 1024 * 1024) {
    return '${toFaDigits((bytes / 1024).toStringAsFixed(0))} کیلوبایت';
  }
  return '${toFaDigits((bytes / (1024 * 1024)).toStringAsFixed(1))} مگابایت';
}

class StatusMeta {
  const StatusMeta(this.label, this.key);

  final String label;
  final String key;
}

StatusMeta applicationStatusMeta(String status) {
  switch (status) {
    case 'submitted':
      return const StatusMeta('ثبت‌شده', 'submitted');
    case 'under_review':
      return const StatusMeta('در حال بررسی', 'under_review');
    case 'needs_correction':
      return const StatusMeta('نیاز به اصلاح', 'needs_correction');
    case 'approved':
      return const StatusMeta('تأیید شده', 'approved');
    case 'rejected':
      return const StatusMeta('رد شده', 'rejected');
    case 'ready_for_payment':
      return const StatusMeta('آماده پرداخت', 'ready_for_payment');
    case 'paid':
      return const StatusMeta('پرداخت‌شده', 'paid');
    case 'cancelled':
      return const StatusMeta('لغو شده', 'cancelled');
    default:
      return StatusMeta(status, 'unknown');
  }
}

StatusMeta payoutStatusMeta(String status) {
  switch (status) {
    case 'pending':
      return const StatusMeta('در انتظار', 'pending');
    case 'processing':
      return const StatusMeta('در حال انجام', 'processing');
    case 'paid':
      return const StatusMeta('پرداخت شد', 'paid');
    case 'failed':
      return const StatusMeta('ناموفق', 'failed');
    default:
      return StatusMeta(status, 'unknown');
  }
}

/// توضیح فارسی خطاهای سرور و شبکه. هیچ جزئیات حساسی نمایش داده نمی‌شود.
String friendlyError(Object error) {
  if (error is AppException) return error.message;
  final raw = error.toString();
  final lower = raw.toLowerCase();

  // خطاهای Supabase Auth
  if (lower.contains('invalid phone') ||
      lower.contains('phone number format') ||
      lower.contains('unable to validate phone')) {
    return 'شماره موبایل معتبر نیست. شماره را به شکل ۰۹۱۲۳۴۵۶۷۸۹ وارد کنید.';
  }
  if (lower.contains('expired') && !lower.contains('jwt')) {
    return 'کد تأیید منقضی شده است. کد جدید بگیرید.';
  }
  if (lower.contains('rate limit') ||
      lower.contains('too many') ||
      lower.contains('security purposes') ||
      lower.contains('statuscode: 429')) {
    return 'تعداد درخواست‌ها زیاد است. کمی صبر کنید و دوباره تلاش کنید.';
  }
  if (lower.contains('invalid') &&
      (lower.contains('token') || lower.contains('otp'))) {
    return 'کد تأیید درست نیست. کد پیامک‌شده را دوباره وارد کنید.';
  }
  if (lower.contains('signups not allowed') ||
      lower.contains('user not found')) {
    return 'ورود با این شماره ممکن نشد. با پشتیبانی تماس بگیرید.';
  }
  if (lower.contains('sms') && lower.contains('disabled')) {
    return 'ارسال پیامک در حال حاضر فعال نیست. لطفاً بعداً تلاش کنید.';
  }

  // خطاهای نام کاربری
  if (lower.contains('username_taken')) {
    return 'این نام کاربری قبلاً انتخاب شده است. نام دیگری انتخاب کنید.';
  }
  if (lower.contains('invalid_username')) {
    return 'نام کاربری باید ۳ تا ۳۰ کاراکتر و فقط شامل حروف انگلیسی، عدد و _ باشد.';
  }
  if (lower.contains('too_many_documents')) {
    return 'حداکثر ۳ عکس برای هر درخواست مجاز است.';
  }

  // خطاهای قوانین سرور (تریگرهای دیتابیس)
  if (lower.contains('already_approved')) {
    return 'قبلاً برای این سرویس تأیید شده‌اید.';
  }
  if (lower.contains('campaign_full')) {
    return 'ظرفیت این کمپین تکمیل شده است.';
  }
  if (lower.contains('holder_name_required')) {
    return 'نام و نام خانوادگی صاحب حساب را وارد کنید.';
  }

  // خطاهای PostgREST
  if (lower.contains('balance below minimum')) {
    return 'موجودی شما کمتر از حداقل مبلغ برداشت (۱۰۰٬۰۰۰ تومان) است.';
  }
  if (lower.contains('invalid card number')) {
    return 'شماره کارت نامعتبر است. شماره کارت ۱۶ رقمی را درست وارد کنید.';
  }
  if (lower.contains('not authenticated') || lower.contains('jwt expired')) {
    return 'نشست شما منقضی شده است. لطفاً دوباره وارد شوید.';
  }
  if (lower.contains('duplicate key') ||
      lower.contains('23505') ||
      lower.contains('unique constraint')) {
    return 'شما قبلاً برای این سرویس درخواست فعال دارید.';
  }
  if (lower.contains('row-level security') ||
      lower.contains('42501') ||
      lower.contains('permission denied')) {
    return 'دسترسی به این عملیات مجاز نیست.';
  }
  if (lower.contains('23503') || lower.contains('foreign key')) {
    return 'این سرویس دیگر در دسترس نیست. صفحه را تازه کنید.';
  }
  if (lower.contains('payload too large') || lower.contains('413')) {
    return 'حجم فایل بیشتر از حد مجاز (۳ مگابایت) است.';
  }
  if (lower.contains('mime') || lower.contains('invalid_mime_type')) {
    return 'نوع فایل مجاز نیست. فقط عکس JPG یا PNG انتخاب کنید.';
  }
  if (lower.contains('pgrst202') ||
      lower.contains('could not find the function') ||
      lower.contains('schema cache')) {
    return 'سرور هنوز به‌روزرسانی نشده است. لطفاً کمی بعد دوباره تلاش کنید.';
  }

  // خطاهای شبکه
  if (lower.contains('socketexception') ||
      lower.contains('failed host lookup') ||
      lower.contains('clientexception') ||
      lower.contains('xmlhttprequest error') ||
      lower.contains('connection') ||
      lower.contains('timeout') ||
      lower.contains('network is unreachable')) {
    return 'اتصال به سرور برقرار نشد. اینترنت خود را بررسی کنید و دوباره تلاش کنید.';
  }

  return 'مشکلی پیش آمد. لطفاً کمی بعد دوباره تلاش کنید.';
}
