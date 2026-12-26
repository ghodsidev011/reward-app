import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jaizek/config.dart';
import 'package:jaizek/models.dart';
import 'package:jaizek/services/proof_picker.dart';
import 'package:jaizek/terms.dart';
import 'package:jaizek/utils/format.dart';

import 'fakes.dart';

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await loadTestFonts();
  });

  testWidgets('ورود: اعتبارسنجی شماره، ارسال OTP و تأیید کد', (tester) async {
    usePhoneSurface(tester);
    final repo = FakeRepository();
    addTearDown(repo.dispose);
    await tester.pumpWidget(buildTestApp(repo));
    await tester.pumpAndSettle();

    expect(find.text('ورود یا ثبت‌نام'), findsOneWidget);

    await tester.enterText(find.byKey(const Key('phoneField')), '0912');
    await tester.tap(find.byKey(const Key('sendOtpButton')));
    await tester.pump();
    expect(find.textContaining('شماره موبایل را به شکل'), findsOneWidget);
    expect(repo.sentOtps, isEmpty);

    await tester.enterText(find.byKey(const Key('phoneField')), '۰۹۱۲۱۲۳۴۵۶۷');
    await tester.tap(find.byKey(const Key('sendOtpButton')));
    await tester.pumpAndSettle();
    expect(repo.sentOtps, ['+989121234567']);
    expect(find.text('کد تأیید را وارد کن'), findsOneWidget);
    expect(find.textContaining('۰۹۱۲ ۱۲۳ ۴۵۶۷'), findsOneWidget);

    await tester.enterText(find.byKey(const Key('otpField')), '000000');
    await tester.tap(find.byKey(const Key('verifyOtpButton')));
    await tester.pumpAndSettle();
    expect(find.textContaining('کد تأیید درست نیست'), findsOneWidget);
    expect(repo.currentUser, isNull);

    await tester.enterText(find.byKey(const Key('otpField')), '123456');
    await tester.tap(find.byKey(const Key('verifyOtpButton')));
    await tester.pumpAndSettle();
    expect(repo.currentUser?.phone, '989121234567');

    // بار اول بعد از ورود، صفحهٔ قوانین نمایش داده می‌شود و بدون پذیرش
    // کاربر به صفحهٔ اصلی نمی‌رود.
    expect(find.byKey(const Key('termsAcceptScreen')), findsOneWidget);
    expect(find.text('قوانین و شرایط جایزک'), findsOneWidget);
    expect(find.text('جایزک چیست؟'), findsOneWidget);
    expect(find.text('سرویس‌های فعال'), findsNothing);
    expect(repo.profile?.termsVersion, isNull);

    // بدون تیک تأیید سن و مسئولیت، دکمهٔ «می‌پذیرم» کار نمی‌کند.
    expect(
      find.text(
        'تأیید می‌کنم حداقل ۱۸ سالمه و تمام مسئولیت استفاده با خودمه و قوانین را می‌پذیرم.',
      ),
      findsOneWidget,
    );
    final acceptButton = tester.widget<ElevatedButton>(
      find.descendant(
        of: find.byKey(const Key('acceptTermsButton')),
        matching: find.byType(ElevatedButton),
      ),
    );
    expect(acceptButton.onPressed, isNull);
    await tester.tap(
      find.byKey(const Key('acceptTermsButton')),
      warnIfMissed: false,
    );
    await tester.pump();
    expect(repo.profile?.termsVersion, isNull);
    expect(find.byKey(const Key('termsAcceptScreen')), findsOneWidget);

    await tester.tap(find.byKey(const Key('termsAgeCheck')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('acceptTermsButton')));
    await tester.pumpAndSettle();
    expect(repo.profile?.termsVersion, kTermsVersion);
    expect(repo.profile?.termsAcceptedAt, isNotNull);
    expect(find.text('سرویس‌های فعال'), findsOneWidget);
    expect(find.text('بلوبانک'), findsOneWidget);
    expect(find.textContaining('۶۰٬۰۰۰ تومان پاداش'), findsOneWidget);
  });

  testWidgets('ورود با نام کاربری اختیاری و ذخیرهٔ آن در پروفایل', (
    tester,
  ) async {
    usePhoneSurface(tester);
    final repo = FakeRepository();
    addTearDown(repo.dispose);
    await tester.pumpWidget(buildTestApp(repo));
    await tester.pumpAndSettle();

    await tester.enterText(find.byKey(const Key('phoneField')), '09121234567');
    await tester.enterText(
      find.byKey(const Key('loginUsernameField')),
      'Ehsan_GH',
    );
    await tester.tap(find.byKey(const Key('sendOtpButton')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('otpField')), '123456');
    await tester.tap(find.byKey(const Key('verifyOtpButton')));
    await tester.pumpAndSettle();

    expect(repo.profile?.username, 'ehsan_gh');
    expect(find.byKey(const Key('termsAcceptScreen')), findsOneWidget);
    await tester.tap(find.byKey(const Key('termsAgeCheck')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('acceptTermsButton')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('navProfileIcon')));
    await tester.pumpAndSettle();
    expect(find.text('@ehsan_gh'), findsOneWidget);
    expect(find.text('کاربر'), findsWidgets);
  });

  testWidgets('نام کاربری تکراری: پیام روشن و امکان اصلاح در همان صفحه', (
    tester,
  ) async {
    usePhoneSurface(tester);
    final repo = FakeRepository();
    repo.takenUsernames.add('taken_name');
    addTearDown(repo.dispose);
    await tester.pumpWidget(buildTestApp(repo));
    await tester.pumpAndSettle();

    await tester.enterText(find.byKey(const Key('phoneField')), '09121234567');
    await tester.enterText(
      find.byKey(const Key('loginUsernameField')),
      'taken_name',
    );
    await tester.tap(find.byKey(const Key('sendOtpButton')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('otpField')), '123456');
    await tester.tap(find.byKey(const Key('verifyOtpButton')));
    await tester.pumpAndSettle();

    expect(
      find.textContaining('این نام کاربری قبلاً انتخاب شده است'),
      findsOneWidget,
    );
    expect(find.byKey(const Key('otpUsernameField')), findsOneWidget);
    expect(repo.profile?.username, isNull);

    await tester.enterText(
      find.byKey(const Key('otpUsernameField')),
      'new_name',
    );
    await tester.tap(find.byKey(const Key('saveUsernameButton')));
    await tester.pumpAndSettle();
    expect(repo.profile?.username, 'new_name');
    expect(find.byKey(const Key('termsAcceptScreen')), findsOneWidget);
  });

  testWidgets('جریان کامل: جزئیات سرویس، ثبت درخواست، آپلود مدرک و وضعیت', (
    tester,
  ) async {
    usePhoneSurface(tester);
    final repo = FakeRepository(
      user: const AppUser(id: 'u-test-1', phone: '989121234567'),
    );
    final picker = FakeProofPicker();
    addTearDown(repo.dispose);
    await tester.pumpWidget(buildTestApp(repo, picker: picker));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('offer_c1')));
    await tester.pumpAndSettle();
    expect(find.text('جزئیات سرویس'), findsOneWidget);
    expect(find.text('62584536'), findsOneWidget);
    expect(find.textContaining('حساب بلو باز شود'), findsOneWidget);
    expect(find.textContaining('عکس صفحه‌ای که نشان دهد'), findsOneWidget);

    await tester.tap(find.byKey(const Key('goToSubmitButton')));
    await tester.pumpAndSettle();
    expect(find.text('ثبت درخواست'), findsOneWidget);

    await tester.tap(find.byKey(const Key('submitRequestButton')));
    await tester.pump();
    expect(find.text('لطفاً هر دو مورد تأیید را تیک بزنید.'), findsOneWidget);
    expect(repo.applications, isEmpty);

    await tester.tap(find.byType(Checkbox).at(0));
    await tester.pump();
    await tester.tap(find.byType(Checkbox).at(1));
    await tester.pump();
    await tester.tap(find.byKey(const Key('submitRequestButton')));
    await tester.pump();
    expect(find.text('لطفاً حداقل یک عکس مدرک انتخاب کنید.'), findsOneWidget);

    await tester.ensureVisible(find.byKey(const Key('pickProofButton')));
    await tester.tap(find.byKey(const Key('pickProofButton')));
    await tester.pumpAndSettle();
    expect(picker.calls, 1);
    expect(find.byKey(const Key('proofTile_0')), findsOneWidget);
    expect(find.textContaining('افزودن عکس دیگر'), findsOneWidget);

    await tester.tap(find.byKey(const Key('submitRequestButton')));
    await tester.pumpAndSettle();

    expect(repo.applications, hasLength(1));
    expect(repo.applications.first.campaignId, 'c1');
    expect(repo.applications.first.status, 'submitted');
    expect(repo.attached, [repo.applications.first.id]);
    expect(find.text('درخواست‌های من'), findsOneWidget);
    expect(find.text('بلوبانک'), findsOneWidget);
    expect(find.text('ثبت‌شده'), findsOneWidget);
    expect(find.textContaining('درخواستت ثبت شد'), findsOneWidget);
  });

  testWidgets('ثبت درخواست: آپلود سه عکس با هم و نمایش پیشرفت هر عکس', (
    tester,
  ) async {
    usePhoneSurface(tester);
    final repo = FakeRepository(
      user: const AppUser(id: 'u-test-1', phone: '989121234567'),
    );
    final picker = FakeProofPicker();
    addTearDown(repo.dispose);
    await tester.pumpWidget(buildTestApp(repo, picker: picker));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('offer_c1')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('goToSubmitButton')));
    await tester.pumpAndSettle();

    await tester.tap(find.byType(Checkbox).at(0));
    await tester.pump();
    await tester.tap(find.byType(Checkbox).at(1));
    await tester.pump();

    for (var i = 0; i < 3; i++) {
      await tester.ensureVisible(find.byKey(const Key('pickProofButton')));
      await tester.tap(find.byKey(const Key('pickProofButton')));
      await tester.pumpAndSettle();
      expect(find.byKey(Key('proofTile_$i')), findsOneWidget);
    }
    expect(picker.calls, 3);
    expect(find.byKey(const Key('pickProofButton')), findsNothing);
    expect(find.text('به حداکثر ۳ عکس رسیدی. برای عوض کردن، یکی را حذف کن.'), findsOneWidget);

    await tester.tap(find.byKey(const Key('submitRequestButton')));
    await tester.pumpAndSettle();

    expect(repo.applications, hasLength(1));
    expect(repo.attached, hasLength(3));
    expect(repo.attached.toSet(), {repo.applications.first.id});
    expect(find.byKey(const Key('partialErrorOkButton')), findsNothing);
    expect(find.text('درخواست‌های من'), findsOneWidget);
  });

  testWidgets('ثبت درخواست: خطای یک عکس بقیه عکس‌ها را متوقف نمی‌کند', (
    tester,
  ) async {
    usePhoneSurface(tester);
    final repo = FakeRepository(
      user: const AppUser(id: 'u-test-1', phone: '989121234567'),
    );
    repo.attachFailures[1] = const AppException(
      'حجم عکس بیشتر از ۳ مگابایت است.',
    );
    final picker = FakeProofPicker();
    addTearDown(repo.dispose);
    await tester.pumpWidget(buildTestApp(repo, picker: picker));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('offer_c1')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('goToSubmitButton')));
    await tester.pumpAndSettle();

    await tester.tap(find.byType(Checkbox).at(0));
    await tester.pump();
    await tester.tap(find.byType(Checkbox).at(1));
    await tester.pump();

    for (var i = 0; i < 3; i++) {
      await tester.ensureVisible(find.byKey(const Key('pickProofButton')));
      await tester.tap(find.byKey(const Key('pickProofButton')));
      await tester.pumpAndSettle();
    }

    await tester.tap(find.byKey(const Key('submitRequestButton')));
    await tester.pumpAndSettle();

    expect(repo.attached, hasLength(3));
    expect(find.byKey(const Key('partialErrorOkButton')), findsOneWidget);
    expect(find.textContaining('۲ عکس از ۳ عکس آپلود شد'), findsOneWidget);
    expect(find.textContaining('عکس ۲: حجم عکس بیشتر از ۳ مگابایت است.'), findsWidgets);

    await tester.tap(find.byKey(const Key('partialErrorOkButton')));
    await tester.pumpAndSettle();
    expect(find.text('درخواست‌های من'), findsOneWidget);
    expect(find.textContaining('عکس‌های ناموفق را دوباره آپلود کن'), findsOneWidget);
  });

  testWidgets('ثبت درخواست: عکس بزرگ‌تر از ۳ مگابایت پیام خطای روشن دارد', (
    tester,
  ) async {
    usePhoneSurface(tester);
    final repo = FakeRepository(
      user: const AppUser(id: 'u-test-1', phone: '989121234567'),
    );
    final picker = FakeProofPicker(
      proof: PickedProof(
        bytes: Uint8List(3 * 1024 * 1024 + 1),
        mime: 'image/png',
        extension: 'png',
      ),
    );
    addTearDown(repo.dispose);
    await tester.pumpWidget(buildTestApp(repo, picker: picker));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('offer_c1')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('goToSubmitButton')));
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.byKey(const Key('pickProofButton')));
    await tester.tap(find.byKey(const Key('pickProofButton')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('proofTile_0')), findsNothing);
    expect(
      find.text('حجم عکس انتخاب‌شده بیشتر از ۳ مگابایت است. لطفاً عکس دیگری انتخاب کن.'),
      findsOneWidget,
    );
  });

  testWidgets('درخواست‌ها: نمایش وضعیت‌ها، یادداشت ادمین و ارسال مدرک جدید', (
    tester,
  ) async {
    usePhoneSurface(tester);
    final apps = [
      ApplicationInfo(
        id: 'a1',
        userId: 'u-test-1',
        campaignId: 'c1',
        status: 'needs_correction',
        reviewNote: 'عکس تار است؛ واضح‌تر بفرست.',
        createdAt: DateTime(2026, 12, 18, 9, 20),
      ),
      ApplicationInfo(
        id: 'a2',
        userId: 'u-test-1',
        campaignId: 'c1',
        status: 'under_review',
        createdAt: DateTime(2026, 12, 17, 14, 5),
      ),
      ApplicationInfo(
        id: 'a3',
        userId: 'u-test-1',
        campaignId: 'c1',
        status: 'paid',
        reviewNote: 'مبلغ به موجودی اضافه شد.',
        createdAt: DateTime(2026, 12, 10, 8),
      ),
    ];
    final repo = FakeRepository(
      user: const AppUser(id: 'u-test-1', phone: '989121234567'),
      applications: apps,
    );
    final picker = FakeProofPicker();
    addTearDown(repo.dispose);
    await tester.pumpWidget(buildTestApp(repo, picker: picker));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('navRequestsIcon')));
    await tester.pumpAndSettle();
    expect(find.text('نیاز به اصلاح'), findsOneWidget);
    expect(find.text('در حال بررسی'), findsOneWidget);
    expect(find.text('پرداخت‌شده'), findsOneWidget);
    expect(find.text('عکس تار است؛ واضح‌تر بفرست.'), findsOneWidget);
    expect(find.text('یادداشت بررسی:'), findsOneWidget);
    expect(find.byKey(const Key('attachProof_a3')), findsNothing);

    await tester.ensureVisible(find.byKey(const Key('attachProof_a1')));
    await tester.tap(find.byKey(const Key('attachProof_a1')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(picker.calls, 1);
    expect(repo.attached, ['a1']);
    expect(find.textContaining('مدرک جدید ارسال شد'), findsOneWidget);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('application_a1')), findsOneWidget);
  });

  testWidgets('کیف پول: موجودی کمتر از حداقل، برداشت غیرفعال است', (
    tester,
  ) async {
    usePhoneSurface(tester);
    final repo = FakeRepository(
      user: const AppUser(id: 'u-test-1', phone: '989121234567'),
      balance: 50000,
    );
    addTearDown(repo.dispose);
    await tester.pumpWidget(buildTestApp(repo));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('navWalletIcon')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('walletBalanceText')), findsOneWidget);
    expect(find.text('۵۰٬۰۰۰ تومان'), findsOneWidget);
    expect(find.byKey(const Key('belowMinimumBanner')), findsOneWidget);
    expect(
      find.textContaining('۵۰٬۰۰۰ تومان تا حداقل برداشت باقی مانده'),
      findsOneWidget,
    );
    expect(find.byKey(const Key('withdrawButton')), findsNothing);
    expect(find.text('هنوز برداشتی نداشته‌ای'), findsOneWidget);
  });

  testWidgets('کیف پول: اعتبارسنجی کارت، تأیید و ثبت درخواست برداشت', (
    tester,
  ) async {
    usePhoneSurface(tester);
    final repo = FakeRepository(
      user: const AppUser(id: 'u-test-1', phone: '989121234567'),
      balance: 150000,
    );
    addTearDown(repo.dispose);
    await tester.pumpWidget(buildTestApp(repo));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('navWalletIcon')));
    await tester.pumpAndSettle();
    expect(find.text('۱۵۰٬۰۰۰ تومان'), findsOneWidget);
    expect(find.byKey(const Key('withdrawButton')), findsOneWidget);

    // بدون نام صاحب حساب، خطای فیلد نمایش داده می‌شود.
    await tester.enterText(
      find.byKey(const Key('cardNumberField')),
      '6037000000000005',
    );
    await tester.enterText(
      find.byKey(const Key('holderNameField')),
      'علی رضایی',
    );
    await tester.pump();

    // بدون تیک تأیید، دکمهٔ ثبت غیرفعال است و درخواستی ثبت نمی‌شود.
    await tester.ensureVisible(find.byKey(const Key('withdrawButton')));
    await tester.tap(
      find.byKey(const Key('withdrawButton')),
      warnIfMissed: false,
    );
    await tester.pump();
    expect(find.text('تأیید درخواست برداشت'), findsNothing);
    expect(repo.payoutCards, isEmpty);

    await tester.ensureVisible(find.byKey(const Key('cardOwnershipCheck')));
    await tester.tap(find.byKey(const Key('cardOwnershipCheck')));
    await tester.pump();
    await tester.ensureVisible(find.byKey(const Key('withdrawButton')));
    await tester.tap(find.byKey(const Key('withdrawButton')));
    await tester.pump();
    expect(
      find.text('شماره کارت ۱۶ رقمی معتبر نیست. دوباره بررسی کن.'),
      findsOneWidget,
    );
    expect(repo.payoutCards, isEmpty);

    await tester.enterText(
      find.byKey(const Key('cardNumberField')),
      '6037000000000004',
    );
    await tester.ensureVisible(find.byKey(const Key('withdrawButton')));
    await tester.tap(find.byKey(const Key('withdrawButton')));
    await tester.pumpAndSettle();
    expect(find.text('تأیید درخواست برداشت'), findsOneWidget);
    expect(find.textContaining('۱۵۰٬۰۰۰ تومان'), findsWidgets);
    expect(find.textContaining('علی رضایی'), findsWidgets);

    await tester.tap(find.byKey(const Key('confirmWithdrawButton')));
    await tester.pumpAndSettle();
    expect(repo.payoutCards, ['6037000000000004']);
    expect(repo.payoutHolders, ['علی رضایی']);
    expect(repo.balance, 0);
    expect(find.textContaining('درخواست برداشت ثبت شد'), findsOneWidget);
    expect(find.byKey(const Key('walletBalanceText')), findsOneWidget);
    expect(find.text('۰ تومان'), findsOneWidget);
    expect(find.byKey(const Key('belowMinimumBanner')), findsOneWidget);
    expect(find.text('در انتظار'), findsOneWidget);
    expect(find.textContaining('۰۰۰۴'), findsWidgets);
  });

  testWidgets('پروفایل: ویرایش نام، پشتیبانی، قوانین و خروج از حساب', (
    tester,
  ) async {
    usePhoneSurface(tester);
    final repo = FakeRepository(
      user: const AppUser(id: 'u-test-1', phone: '989121234567'),
      profile: ProfileInfo(
        id: 'u-test-1',
        fullName: 'احسان',
        createdAt: DateTime(2026, 12, 19),
      ),
    );
    addTearDown(repo.dispose);
    await tester.pumpWidget(buildTestApp(repo));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('navProfileIcon')));
    await tester.pumpAndSettle();
    expect(find.text('احسان'), findsOneWidget);
    expect(find.text('۰۹۱۲ ۱۲۳ ۴۵۶۷'), findsOneWidget);

    await tester.tap(find.byKey(const Key('editNameButton')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('nameField')), 'احسان محمدی');
    await tester.tap(find.byKey(const Key('saveNameButton')));
    await tester.pumpAndSettle();
    expect(repo.profile?.fullName, 'احسان محمدی');
    expect(find.text('احسان محمدی'), findsOneWidget);

    await tester.tap(find.byKey(const Key('supportMenu')));
    await tester.pumpAndSettle();
    expect(find.text('سوالات پرتکرار'), findsOneWidget);
    expect(find.text('rooyaa.studio@gmail.com'), findsOneWidget);
    expect(find.byKey(const Key('emailSupportButton')), findsOneWidget);
    await tester.tap(find.byKey(const Key('faq_0')));
    await tester.pumpAndSettle();
    expect(find.textContaining('کد معرف را کپی کن'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.arrow_forward_rounded).first);
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('rulesMenu')));
    await tester.pumpAndSettle();
    expect(find.text('قوانین و حریم خصوصی'), findsOneWidget);
    expect(find.text('جایزک چیست؟'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.textContaining('حداقل مبلغ برداشت ۱۰۰٬۰۰۰ تومان'),
      260,
      scrollable: find.byType(Scrollable).first,
    );
    expect(
      find.textContaining('حداقل مبلغ برداشت ۱۰۰٬۰۰۰ تومان'),
      findsOneWidget,
    );
    await tester.scrollUntilVisible(
      find.text('rooyaa.studio@gmail.com'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('rooyaa.studio@gmail.com'), findsOneWidget);
    expect(find.byKey(const Key('rulesEmailButton')), findsOneWidget);
    await tester.tap(find.byIcon(Icons.arrow_forward_rounded).first);
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.byKey(const Key('logoutButton')));
    await tester.tap(find.byKey(const Key('logoutButton')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('confirmLogoutButton')));
    await tester.pumpAndSettle();
    expect(repo.currentUser, isNull);
    expect(find.byKey(const Key('phoneField')), findsOneWidget);
    expect(find.text('ورود یا ثبت‌نام'), findsOneWidget);
  });

  testWidgets('پروفایل: نام نمایشی پیش‌فرض «کاربر» و ویرایش نام کاربری', (
    tester,
  ) async {
    usePhoneSurface(tester);
    final repo = FakeRepository(
      user: const AppUser(id: 'u-test-1', phone: '989121234567'),
    );
    addTearDown(repo.dispose);
    await tester.pumpWidget(buildTestApp(repo));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('navProfileIcon')));
    await tester.pumpAndSettle();
    expect(find.text('کاربر'), findsWidgets);
    expect(find.text('نام کاربری ثبت نشده'), findsOneWidget);

    await tester.tap(find.byKey(const Key('editUsernameButton')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('usernameField')), 'ehsan_gh');
    await tester.tap(find.byKey(const Key('saveProfileUsernameButton')));
    await tester.pumpAndSettle();
    expect(repo.profile?.username, 'ehsan_gh');
    expect(find.text('@ehsan_gh'), findsOneWidget);

    // نام تکراری خطای روشن می‌دهد و ذخیره نمی‌شود.
    repo.takenUsernames.add('other_user');
    await tester.tap(find.byKey(const Key('editUsernameButton')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('usernameField')),
      'other_user',
    );
    await tester.tap(find.byKey(const Key('saveProfileUsernameButton')));
    await tester.pumpAndSettle();
    expect(
      find.textContaining('این نام کاربری قبلاً انتخاب شده است'),
      findsOneWidget,
    );
    expect(repo.profile?.username, 'ehsan_gh');
  });

  testWidgets('خانه: خطای سرور نمایش داده می‌شود و تلاش دوباره کار می‌کند', (
    tester,
  ) async {
    usePhoneSurface(tester);
    final repo = FakeRepository(
      user: const AppUser(id: 'u-test-1', phone: '989121234567'),
      catalogError: Exception('SocketException: Failed host lookup'),
    );
    addTearDown(repo.dispose);
    await tester.pumpWidget(buildTestApp(repo));
    await tester.pumpAndSettle();

    expect(find.textContaining('اتصال به سرور برقرار نشد'), findsOneWidget);
    expect(find.byKey(const Key('retryButton')), findsOneWidget);

    repo.catalogError = null;
    await tester.ensureVisible(find.byKey(const Key('retryButton')));
    await tester.tap(find.byKey(const Key('retryButton')));
    await tester.pumpAndSettle();
    expect(find.text('بلوبانک'), findsOneWidget);
    expect(find.byKey(const Key('offer_c1')), findsOneWidget);
  });

  testWidgets('قوانین: نسخهٔ جدید دوباره پذیرش می‌خواهد و بدون تیک جلو نمی‌رود', (
    tester,
  ) async {
    usePhoneSurface(tester);
    final repo = FakeRepository(
      user: const AppUser(id: 'u-test-1', phone: '989121234567'),
      profile: const ProfileInfo(
        id: 'u-test-1',
        fullName: 'احسان',
        termsVersion: 1,
      ),
    );
    addTearDown(repo.dispose);
    await tester.pumpWidget(buildTestApp(repo));
    await tester.pumpAndSettle();

    // کاربر قدیمی با پذیرش نسخهٔ ۱ باید دوباره صفحهٔ قوانین را ببیند.
    expect(kTermsVersion, greaterThan(1));
    expect(find.byKey(const Key('termsAcceptScreen')), findsOneWidget);
    expect(
      find.text(
        'تأیید می‌کنم حداقل ۱۸ سالمه و تمام مسئولیت استفاده با خودمه و قوانین را می‌پذیرم.',
      ),
      findsOneWidget,
    );
    final acceptButton = tester.widget<ElevatedButton>(
      find.descendant(
        of: find.byKey(const Key('acceptTermsButton')),
        matching: find.byType(ElevatedButton),
      ),
    );
    expect(acceptButton.onPressed, isNull);
    await tester.tap(
      find.byKey(const Key('acceptTermsButton')),
      warnIfMissed: false,
    );
    await tester.pump();
    expect(repo.profile?.termsVersion, 1);
    expect(find.byKey(const Key('termsAcceptScreen')), findsOneWidget);

    await tester.scrollUntilVisible(
      find.byKey(const Key('rulesEmailButton')),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.textContaining('rooyaa.studio@gmail.com'), findsWidgets);
    expect(find.byKey(const Key('rulesEmailButton')), findsOneWidget);

    await tester.tap(find.byKey(const Key('termsAgeCheck')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('acceptTermsButton')));
    await tester.pumpAndSettle();
    expect(repo.profile?.termsVersion, kTermsVersion);
    expect(find.text('سرویس‌های فعال'), findsOneWidget);
  });

  testWidgets('سرویس تأییدشده: قفل شدن دکمه و پیام قبلاً تأیید شده‌اید', (
    tester,
  ) async {
    usePhoneSurface(tester);
    final repo = FakeRepository(
      user: const AppUser(id: 'u-test-1', phone: '989121234567'),
      applications: [
        ApplicationInfo(
          id: 'a-approved',
          userId: 'u-test-1',
          campaignId: 'c1',
          status: 'approved',
          createdAt: DateTime(2026, 12, 18),
        ),
      ],
    );
    addTearDown(repo.dispose);
    await tester.pumpWidget(buildTestApp(repo));
    await tester.pumpAndSettle();

    expect(find.text('قبلاً تأیید شده‌اید'), findsOneWidget);
    await tester.tap(find.byKey(const Key('offer_c1')));
    await tester.pumpAndSettle();

    expect(find.text('قبلاً برای این سرویس تأیید شده‌اید.'), findsWidgets);
    expect(find.byKey(const Key('serviceLockBanner')), findsOneWidget);
    final button = tester.widget<ElevatedButton>(
      find.descendant(
        of: find.byKey(const Key('goToSubmitButton')),
        matching: find.byType(ElevatedButton),
      ),
    );
    expect(button.onPressed, isNull);

    await tester.tap(find.byKey(const Key('goToSubmitButton')), warnIfMissed: false);
    await tester.pumpAndSettle();
    expect(find.text('ثبت درخواست'), findsNothing);
  });

  testWidgets('سقف کمپین پر شده: قفل شدن خانه و جزئیات سرویس', (tester) async {
    usePhoneSurface(tester);
    final repo = FakeRepository(
      user: const AppUser(id: 'u-test-1', phone: '989121234567'),
      catalog: [buildOffer(maxApproved: 8, approvedCount: 8, isFull: true)],
    );
    addTearDown(repo.dispose);
    await tester.pumpWidget(buildTestApp(repo));
    await tester.pumpAndSettle();

    expect(find.text('ظرفیت تکمیل شد'), findsOneWidget);
    await tester.tap(find.byKey(const Key('offer_c1')));
    await tester.pumpAndSettle();

    expect(find.text('ظرفیت این کمپین تکمیل شده است.'), findsWidgets);
    final button = tester.widget<ElevatedButton>(
      find.descendant(
        of: find.byKey(const Key('goToSubmitButton')),
        matching: find.byType(ElevatedButton),
      ),
    );
    expect(button.onPressed, isNull);
  });

  test('friendlyError پیام‌های قوانین سرور را فارسی می‌کند', () {
    expect(
      friendlyError(Exception('already_approved')),
      'قبلاً برای این سرویس تأیید شده‌اید.',
    );
    expect(
      friendlyError(Exception('campaign_full')),
      'ظرفیت این کمپین تکمیل شده است.',
    );
    expect(
      friendlyError(Exception('holder_name_required')),
      'نام و نام خانوادگی صاحب حساب را وارد کنید.',
    );
    expect(
      friendlyError(Exception('too_many_documents')),
      'حداکثر ۳ عکس برای هر درخواست مجاز است.',
    );
  });

  test('قوانین: بند مسئولیت و شرط سن ۱۸ سال در نسخهٔ جدید هست', () {
    final all = kTermsSections.expand((s) => s.items).toList();
    expect(kTermsVersion, 2);
    expect(
      all,
      contains(
        'با ورود و ثبت‌نام در جایزک، این شرایط را می‌پذیرم و تمام مسئولیت استفاده از حساب و گوشی با خودم است.',
      ),
    );
    expect(
      all.any(
        (item) =>
            item.contains('حداقل ۱۸ سال') &&
            item.contains('شمارهٔ دیگری') &&
            item.contains('پاداش لغو و حساب مسدود می‌شود'),
      ),
      isTrue,
    );
  });

  test('compareVersions نسخه‌ها را عددی مقایسه می‌کند', () {
    expect(compareVersions('1.1.4', '1.1.3'), greaterThan(0));
    expect(compareVersions('1.1.3', '1.1.4'), lessThan(0));
    expect(compareVersions('1.1.4', '1.1.4'), 0);
    expect(compareVersions('1.10.0', '1.9.9'), greaterThan(0));
    expect(compareVersions('v1.2', '1.10'), lessThan(0));
    expect(compareVersions('1.1.4', ''), greaterThan(0));
    expect(const RemoteConfig().isUpdateRequired('1.1.4'), isFalse);
    expect(
      const RemoteConfig(minVersion: '1.1.4').isUpdateRequired('1.1.3'),
      isTrue,
    );
    expect(
      const RemoteConfig(minVersion: '1.1.3').isUpdateRequired('1.1.4'),
      isFalse,
    );
  });

  testWidgets('قفل سرور: صفحهٔ قفل تمام‌صفحه با پیام دلخواه', (tester) async {
    usePhoneSurface(tester);
    final repo = FakeRepository(
      config: const RemoteConfig(
        locked: true,
        lockMessage: 'اپ برای تعمیرات موقتاً قفل است.',
      ),
    );
    addTearDown(repo.dispose);
    await tester.pumpWidget(buildTestApp(repo));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('lockScreen')), findsOneWidget);
    expect(find.text('اپ موقتاً قفل است'), findsOneWidget);
    expect(find.text('اپ برای تعمیرات موقتاً قفل است.'), findsOneWidget);
    expect(find.byKey(const Key('phoneField')), findsNothing);
  });

  testWidgets('قفل سرور با پیام خالی: متن پیش‌فرض فارسی', (tester) async {
    usePhoneSurface(tester);
    final repo = FakeRepository(
      config: const RemoteConfig(locked: true, lockMessage: '   '),
    );
    addTearDown(repo.dispose);
    await tester.pumpWidget(buildTestApp(repo));
    await tester.pumpAndSettle();

    expect(find.text(AppConfig.defaultLockMessage), findsOneWidget);
  });

  testWidgets('آپدیت اجباری: دیالوگ با دکمهٔ دانلود و بسته نشدن با برگشت', (
    tester,
  ) async {
    usePhoneSurface(tester);
    final repo = FakeRepository(
      config: const RemoteConfig(
        minVersion: '9.0.0',
        updateMessage: 'برای ادامه نسخه جدید را نصب کن.',
        downloadUrl: 'https://example.com/app-release.apk',
      ),
    );
    addTearDown(repo.dispose);
    await tester.pumpWidget(buildTestApp(repo));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('forceUpdateDialog')), findsOneWidget);
    expect(find.text('آپدیت اجباری'), findsOneWidget);
    expect(find.text('برای ادامه نسخه جدید را نصب کن.'), findsOneWidget);
    expect(find.text('دانلود نسخه جدید'), findsOneWidget);

    // دکمهٔ برگشت دیالوگ را نمی‌بندد.
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('forceUpdateDialog')), findsOneWidget);
    expect(find.text('برای ادامه نسخه جدید را نصب کن.'), findsOneWidget);
  });

  testWidgets('آپدیت اجباری با پیام خالی: متن پیش‌فرض', (tester) async {
    usePhoneSurface(tester);
    final repo = FakeRepository(
      config: const RemoteConfig(minVersion: '9.0.0'),
    );
    addTearDown(repo.dispose);
    await tester.pumpWidget(buildTestApp(repo));
    await tester.pumpAndSettle();

    expect(find.text(AppConfig.defaultUpdateMessage), findsOneWidget);
  });

  testWidgets('نسخهٔ کافی است: دیالوگ آپدیت نمایش داده نمی‌شود', (tester) async {
    usePhoneSurface(tester);
    final repo = FakeRepository(
      config: const RemoteConfig(minVersion: '1.1.3'),
    );
    addTearDown(repo.dispose);
    await tester.pumpWidget(buildTestApp(repo));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('forceUpdateDialog')), findsNothing);
    expect(find.text('ورود یا ثبت‌نام'), findsOneWidget);
  });

  testWidgets('خطای خواندن تنظیمات: اپ عادی کار می‌کند', (tester) async {
    usePhoneSurface(tester);
    final repo = FakeRepository(
      configError: Exception('SocketException: Failed host lookup'),
    );
    addTearDown(repo.dispose);
    await tester.pumpWidget(buildTestApp(repo));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('lockScreen')), findsNothing);
    expect(find.byKey(const Key('forceUpdateDialog')), findsNothing);
    expect(find.text('ورود یا ثبت‌نام'), findsOneWidget);
  });

  testWidgets('قفل سرور با درخواست بعدی اپ اعمال می‌شود', (tester) async {
    usePhoneSurface(tester);
    final repo = FakeRepository(
      user: const AppUser(id: 'u-test-1', phone: '989121234567'),
    );
    addTearDown(repo.dispose);
    await tester.pumpWidget(buildTestApp(repo));
    await tester.pumpAndSettle();
    expect(find.text('سرویس‌های فعال'), findsOneWidget);

    repo.config = const RemoteConfig(
      locked: true,
      lockMessage: 'قفل موقت از سرور فعال شد.',
    );
    await tester.tap(find.byKey(const Key('navRequestsIcon')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('lockScreen')), findsOneWidget);
    expect(find.text('قفل موقت از سرور فعال شد.'), findsOneWidget);
  });

  testWidgets('خطای ارسال کد پیامکی به کاربر نشان داده می‌شود', (tester) async {
    usePhoneSurface(tester);
    final repo = FakeRepository(
      sendOtpError: const AppException(
        'تعداد درخواست‌ها زیاد است. کمی صبر کنید و دوباره تلاش کنید.',
      ),
    );
    addTearDown(repo.dispose);
    await tester.pumpWidget(buildTestApp(repo));
    await tester.pumpAndSettle();

    await tester.enterText(find.byKey(const Key('phoneField')), '09121234567');
    await tester.tap(find.byKey(const Key('sendOtpButton')));
    await tester.pumpAndSettle();
    expect(find.textContaining('تعداد درخواست‌ها زیاد است'), findsOneWidget);
    expect(find.byKey(const Key('otpField')), findsNothing);
  });
}
