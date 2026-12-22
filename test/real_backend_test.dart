import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:jaizek/config.dart';
import 'package:jaizek/data/reward_repository.dart';
import 'package:jaizek/utils/format.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// تست یکپارچه با Supabase واقعی.
///
/// فقط وقتی اجرا می‌شود که RUN_REAL_BACKEND=1 و REAL_REFRESH_TOKEN تنظیم شده باشد.
/// این تست فقط داده می‌خواند و یک درخواست برداشت با کارت نامعتبر می‌فرستد تا
/// پیام خطای سرور بررسی شود؛ هیچ رکوردی ایجاد یا تغییر نمی‌کند.
void main() {
  final enabled = Platform.environment['RUN_REAL_BACKEND'] == '1';

  test(
    'Supabase واقعی: نشست، سرویس‌ها، پروفایل، درخواست‌ها، کیف پول و خطای برداشت',
    () async {
      final refreshToken = Platform.environment['REAL_REFRESH_TOKEN'] ?? '';
      expect(refreshToken, isNotEmpty, reason: 'REAL_REFRESH_TOKEN لازم است.');

      final client = SupabaseClient(
        AppConfig.supabaseUrl,
        AppConfig.supabasePublishableKey,
      );
      addTearDown(client.dispose);

      final auth = await client.auth.setSession(refreshToken);
      expect(auth.session, isNotNull);
      expect(auth.user?.id, isNotEmpty);

      final repo = SupabaseRewardRepository(client);
      expect(repo.currentUser?.id, auth.user?.id);

      final offers = await repo.fetchCatalog();
      expect(offers, isNotEmpty);
      final live = offers
          .where((offer) => offer.isLiveAt(DateTime.now()))
          .toList();
      expect(live, isNotEmpty);
      final blubank = offers
          .where((offer) => offer.service.name == 'بلوبانک')
          .toList();
      if (blubank.isNotEmpty) {
        expect(blubank.first.campaign.referralCode, isNotEmpty);
        expect(blubank.first.campaign.userReward, greaterThan(0));
      }

      final profile = await repo.fetchProfile();
      if (profile != null) {
        expect(profile.id, auth.user!.id);
      }

      final apps = await repo.fetchApplications();
      for (final app in apps) {
        expect(app.userId, auth.user!.id);
      }

      final balance = await repo.fetchAvailableBalance();
      expect(balance, greaterThanOrEqualTo(0));

      final payouts = await repo.fetchPayouts();
      for (final payout in payouts) {
        expect(payout.userId, auth.user!.id);
      }
      final payoutCountBefore = payouts.length;

      // شماره کارت کوتاه و نامعتبر است؛ سرور باید پیش از هر پرداختی آن را رد کند.
      Object? payoutError;
      try {
        await repo.requestPayout('123', holderName: 'کاربر آزمایشی');
      } catch (e) {
        payoutError = e;
      }
      expect(
        payoutError,
        isNotNull,
        reason: 'برداشت با کارت نامعتبر باید رد شود.',
      );
      expect(friendlyError(payoutError!), contains('شماره کارت نامعتبر'));

      final payoutsAfter = await repo.fetchPayouts();
      expect(
        payoutsAfter.length,
        payoutCountBefore,
        reason: 'درخواست نامعتبر نباید رکورد برداشت بسازد.',
      );
    },
    skip: enabled
        ? false
        : 'برای اجرا: RUN_REAL_BACKEND=1 و REAL_REFRESH_TOKEN',
  );
}
