import 'package:flutter_test/flutter_test.dart';
import 'package:jaizek/utils/format.dart';

import 'fakes.dart';

void main() {
  group('عدد و مبلغ فارسی', () {
    test('جداکننده هزارگان و ارقام فارسی', () {
      expect(formatNumberFa(0), '۰');
      expect(formatNumberFa(60000), '۶۰٬۰۰۰');
      expect(formatNumberFa(1500000), '۱٬۵۰۰٬۰۰۰');
      expect(formatToman(100000), '۱۰۰٬۰۰۰ تومان');
    });

    test('تبدیل ارقام فارسی و عربی به لاتین', () {
      expect(normalizeDigits('۰۹۱۲۱۲۳۴۵۶۷'), '09121234567');
      expect(normalizeDigits('٠٩١٢'), '0912');
      expect(digitsOnly('۰۹۱۲-۱۲۳-۴۵۶۷'), '09121234567');
    });
  });

  group('نام کاربری', () {
    test('اعتبارسنجی نام کاربری اختیاری', () {
      expect(validateUsername(''), isNull);
      expect(validateUsername('ehsan_gh'), isNull);
      expect(validateUsername('user123'), isNull);
      expect(validateUsername('ab'), isNotNull);
      expect(validateUsername('نام کاربری'), isNotNull);
      expect(validateUsername('bad name'), isNotNull);
    });

    test('پیام فارسی برای خطاهای نام کاربری سرور', () {
      expect(
        friendlyError(Exception('username_taken')),
        'این نام کاربری قبلاً انتخاب شده است. نام دیگری انتخاب کنید.',
      );
      expect(
        friendlyError(Exception('invalid_username')),
        'نام کاربری باید ۳ تا ۳۰ کاراکتر و فقط شامل حروف انگلیسی، عدد و _ باشد.',
      );
    });
  });

  group('شماره موبایل', () {
    test('اعتبارسنجی شماره محلی', () {
      expect(isValidIranMobile('09121234567'), isTrue);
      expect(isValidIranMobile('۰۹۱۲۱۲۳۴۵۶۷'), isTrue);
      expect(isValidIranMobile('0914243293'), isFalse);
      expect(isValidIranMobile('08142432930'), isFalse);
    });

    test('تبدیل به E.164', () {
      expect(toE164Iran('09121234567'), '+989121234567');
      expect(toE164Iran('۰۹۱۲۱۲۳۴۵۶۷'), '+989121234567');
      expect(toE164Iran('+989121234567'), '+989121234567');
      expect(toE164Iran('00989121234567'), '+989121234567');
      expect(toE164Iran('12345'), '');
    });

    test('نمایش فارسی شماره', () {
      expect(formatIranPhoneFa('989121234567'), '۰۹۱۲ ۱۲۳ ۴۵۶۷');
      expect(formatIranPhoneFa('+989121234567'), '۰۹۱۲ ۱۲۳ ۴۵۶۷');
      expect(formatIranPhoneFa(null), '');
    });
  });

  group('کارت بانکی', () {
    test('الگوریتم Luhn', () {
      expect(isValidCardNumber('6037000000000004'), isTrue);
      expect(isValidCardNumber('6037000000000005'), isFalse);
      expect(isValidCardNumber('603700000000000'), isFalse);
      expect(isValidCardNumber('603700000000000a'), isFalse);
      expect(isValidCardNumber('1234567812345678'), isFalse);
    });

    test('ماسک کارت', () {
      expect(maskCardFa('6037000000000004'), '•••• ۰۰۰۴');
      expect(cardLast4Fa('6037000000001234'), '۱۲۳۴');
      expect(cardLast4Fa('12'), '----');
    });
  });

  group('تاریخ جلالی', () {
    test('تبدیل تاریخ میلادی به جلالی', () {
      expect(gregorianToJalali(2026, 12, 19), [1405, 9, 28]);
      expect(gregorianToJalali(2024, 3, 20), [1403, 1, 1]);
      expect(gregorianToJalali(2025, 3, 21), [1404, 1, 1]);
    });

    test('قالب‌بندی تاریخ فارسی', () {
      expect(formatJalaliDate(DateTime(2026, 12, 19)), '۲۸ آذر ۱۴۰۵');
      expect(formatJalaliDate(null), '—');
    });
  });

  group('مدرک و وضعیت‌ها', () {
    test('تشخیص نوع واقعی فایل', () {
      final kind = detectImageKind(kTestPng);
      expect(kind?.mime, 'image/png');
      expect(kind?.extension, 'png');
      expect(detectImageKind([0xFF, 0xD8, 0xFF, 0xE0]), isNotNull);
      expect(detectImageKind('not an image'.codeUnits), isNull);
      expect(detectImageKind(<int>[]), isNull);
    });

    test('برچسب وضعیت درخواست', () {
      expect(applicationStatusMeta('submitted').label, 'ثبت‌شده');
      expect(applicationStatusMeta('under_review').label, 'در حال بررسی');
      expect(applicationStatusMeta('needs_correction').label, 'نیاز به اصلاح');
      expect(applicationStatusMeta('approved').label, 'تأیید شده');
      expect(applicationStatusMeta('rejected').label, 'رد شده');
      expect(applicationStatusMeta('ready_for_payment').label, 'آماده پرداخت');
      expect(applicationStatusMeta('paid').label, 'پرداخت‌شده');
      expect(applicationStatusMeta('cancelled').label, 'لغو شده');
    });

    test('برچسب وضعیت برداشت', () {
      expect(payoutStatusMeta('pending').label, 'در انتظار');
      expect(payoutStatusMeta('processing').label, 'در حال انجام');
      expect(payoutStatusMeta('paid').label, 'پرداخت شد');
      expect(payoutStatusMeta('failed').label, 'ناموفق');
    });

    test('تقسیم متن شرایط به آیتم‌ها', () {
      expect(splitLines('- یک\n• دو\n\nسه'), ['یک', 'دو', 'سه']);
      expect(splitLines(null), isEmpty);
    });
  });

  group('پیام خطای فارسی', () {
    test('خطاهای شناخته‌شده سرور و شبکه', () {
      expect(
        friendlyError(Exception('balance below minimum')),
        contains('حداقل مبلغ برداشت'),
      );
      expect(
        friendlyError(Exception('invalid card number')),
        contains('شماره کارت نامعتبر'),
      );
      expect(
        friendlyError(Exception('SocketException: Failed host lookup')),
        contains('اتصال به سرور'),
      );
      expect(
        friendlyError(
          Exception('duplicate key value violates unique constraint'),
        ),
        contains('درخواست فعال'),
      );
      expect(
        friendlyError(Exception('random unknown failure')),
        contains('مشکلی پیش آمد'),
      );
    });
  });
}
