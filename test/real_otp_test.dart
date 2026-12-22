import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:jaizek/config.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// تست دو مرحله‌ای OTP با Supabase Auth واقعی.
///
/// مرحله اول: REAL_OTP_PHASE=send و REAL_OTP_PHONE=+98... برای ارسال کد.
/// مرحله دوم: REAL_OTP_PHASE=verify و REAL_OTP_PHONE و REAL_OTP_CODE=کد دریافتی.
/// این تست فقط با متغیر محیطی اجرا می‌شود و هیچ کدی را چاپ نمی‌کند.
void main() {
  final phase = Platform.environment['REAL_OTP_PHASE'];
  final enabled = phase == 'send' || phase == 'verify';
  final phone = Platform.environment['REAL_OTP_PHONE'] ?? '';

  test(
    'Supabase Auth واقعی: ارسال و تأیید OTP شش‌رقمی',
    () async {
      expect(
        phone,
        matches(RegExp(r'^\+98\d{10}$')),
        reason: 'REAL_OTP_PHONE باید به شکل +98xxxxxxxxxx باشد.',
      );
      final client = SupabaseClient(
        AppConfig.supabaseUrl,
        AppConfig.supabasePublishableKey,
      );
      addTearDown(client.dispose);

      if (phase == 'send') {
        await client.auth.signInWithOtp(phone: phone);
        // ignore: avoid_print
        print('OTP_SENT_OK');
        return;
      }

      final code = Platform.environment['REAL_OTP_CODE'] ?? '';
      expect(code, matches(RegExp(r'^\d{6}$')), reason: 'کد ۶ رقمی لازم است.');
      final response = await client.auth.verifyOTP(
        type: OtpType.sms,
        phone: phone,
        token: code,
      );
      expect(response.session, isNotNull);
      expect(response.user?.phone, phone.replaceFirst('+', ''));
      expect(response.session!.accessToken, isNotEmpty);

      // خروج باعث می‌شود نشست تست باطل شود.
      await client.auth.signOut();
      // ignore: avoid_print
      print('OTP_VERIFY_OK');
    },
    skip: enabled ? false : 'برای اجرا: REAL_OTP_PHASE=send یا verify',
  );
}
