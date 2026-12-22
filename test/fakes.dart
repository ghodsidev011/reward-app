import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jaizek/app.dart';
import 'package:jaizek/data/reward_repository.dart';
import 'package:jaizek/models.dart';
import 'package:jaizek/services/proof_picker.dart';
import 'package:jaizek/terms.dart';

/// یک PNG معتبر و بسیار کوچک برای تست‌ها.
final Uint8List kTestPng = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk+A8AAQUBAScY42YAAAAASUVORK5CYII=',
);

ServiceOffer buildOffer({
  String serviceId = 's1',
  String serviceName = 'بلوبانک',
  String campaignId = 'c1',
  int reward = 60000,
  String referralCode = '62584536',
  int? maxApproved,
  int approvedCount = 0,
  bool isFull = false,
}) {
  return ServiceOffer(
    service: ServiceInfo(
      id: serviceId,
      name: serviceName,
      description: 'افتتاح حساب و کارت بلو با کد دعوت ما',
      createdAt: DateTime(2026, 12, 16),
    ),
    campaign: CampaignInfo(
      id: campaignId,
      serviceId: serviceId,
      referralCode: referralCode,
      referralLink: 'https://blubank.com',
      userReward: reward,
      conditions:
          'حساب بلو باز شود.\nاحراز هویت کامل شود.\nکارت سفارش داده شود.',
      proofInstructions: 'عکس صفحه‌ای که نشان دهد حساب با کد ما باز شده است.',
      createdAt: DateTime(2026, 12, 16),
      maxApproved: maxApproved,
      approvedCount: approvedCount,
      isFull: isFull,
    ),
  );
}

class FakeRepository implements RewardRepository {
  FakeRepository({
    AppUser? user,
    List<ServiceOffer>? catalog,
    this.balance = 0,
    List<ApplicationInfo>? applications,
    List<PayoutInfo>? payouts,
    ProfileInfo? profile,
    this.catalogError,
    this.appsError,
    this.payoutError,
    this.sendOtpError,
    this.expectedCode = '123456',
    this.config = const RemoteConfig(),
    this.configError,
  }) : _user = user,
       catalog = catalog ?? [buildOffer()],
       applications = applications ?? [],
       payouts = payouts ?? [],
       profile = _withDefaultTerms(profile, user);

  AppUser? _user;
  final _controller = StreamController<AppUser?>.broadcast();

  List<ServiceOffer> catalog;
  int balance;
  List<ApplicationInfo> applications;
  List<PayoutInfo> payouts;
  ProfileInfo? profile;

  Object? catalogError;
  Object? appsError;
  Object? payoutError;
  Object? sendOtpError;
  String expectedCode;

  /// تنظیمات شبیه‌سازی‌شدهٔ سرور (قفل/آپدیت اجباری).
  RemoteConfig config;
  Object? configError;
  int configRefreshCount = 0;
  final ValueNotifier<RemoteConfig> _remoteConfig = ValueNotifier(
    const RemoteConfig(),
  );
  bool _disposed = false;

  @override
  ValueNotifier<RemoteConfig> get remoteConfig => _remoteConfig;

  @override
  Future<void> refreshRemoteConfig() async {
    _syncConfig();
    await Future<void>.value();
  }

  /// مثل مخزن واقعی، هر درخواست به سرور تنظیمات را دوباره می‌خواند.
  void _syncConfig() {
    configRefreshCount++;
    final snapshot = config;
    final hasError = configError != null;
    Future<void>.microtask(() {
      if (!hasError && !_disposed) {
        _remoteConfig.value = snapshot;
      }
    });
  }

  final List<String> sentOtps = [];
  final List<String> payoutCards = [];
  final List<String> payoutHolders = [];
  final Set<String> takenUsernames = <String>{};
  final List<String> updatedUsernames = [];

  static ProfileInfo? _withDefaultTerms(ProfileInfo? profile, AppUser? user) {
    if (profile != null) {
      if (profile.termsVersion != null) return profile;
      return ProfileInfo(
        id: profile.id,
        fullName: profile.fullName,
        username: profile.username,
        createdAt: profile.createdAt,
        termsVersion: kTermsVersion,
        termsAcceptedAt: DateTime(2026, 12, 19),
      );
    }
    if (user == null) return null;
    return ProfileInfo(
      id: user.id,
      termsVersion: kTermsVersion,
      termsAcceptedAt: DateTime(2026, 12, 19),
    );
  }
  final List<String> attached = [];

  /// خطای اختیاری برای هر بار آپلود؛ کلید = شماره فراخوانی (از صفر).
  final Map<int, Object> attachFailures = {};
  int _appCounter = 0;
  int _payoutCounter = 0;

  @override
  AppUser? get currentUser => _user;

  @override
  Stream<AppUser?> get authChanges => _controller.stream;

  @override
  Future<void> sendOtp(String phoneE164) async {
    _syncConfig();
    sentOtps.add(phoneE164);
    if (sendOtpError != null) throw sendOtpError!;
  }

  @override
  Future<AppUser> verifyOtp({
    required String phoneE164,
    required String code,
  }) async {
    _syncConfig();
    if (code != expectedCode) {
      throw const AppException(
        'کد تأیید درست نیست. کد پیامک‌شده را دوباره وارد کنید.',
      );
    }
    _user = AppUser(id: 'u-test-1', phone: phoneE164.replaceFirst('+', ''));
    _controller.add(_user);
    return _user!;
  }

  @override
  Future<void> signOut() async {
    _syncConfig();
    _user = null;
    _controller.add(null);
  }

  @override
  Future<List<ServiceOffer>> fetchCatalog() async {
    _syncConfig();
    if (catalogError != null) throw catalogError!;
    return catalog;
  }

  @override
  Future<ProfileInfo?> fetchProfile() async {
    _syncConfig();
    return profile;
  }

  @override
  Future<void> updateFullName(String fullName) async {
    _syncConfig();
    profile = ProfileInfo(
      id: _user?.id ?? 'u-test-1',
      fullName: fullName.trim(),
      username: profile?.username,
      createdAt: profile?.createdAt ?? DateTime(2026, 12, 19),
      termsVersion: profile?.termsVersion,
      termsAcceptedAt: profile?.termsAcceptedAt,
    );
  }

  @override
  Future<void> updateUsername(String username) async {
    _syncConfig();
    final value = username.trim().toLowerCase();
    if (value.isNotEmpty) {
      if (!RegExp(r'^[a-z0-9_]{3,30}$').hasMatch(value)) {
        throw Exception('invalid_username');
      }
      if (takenUsernames.contains(value)) {
        throw Exception('username_taken');
      }
      updatedUsernames.add(value);
    }
    profile = ProfileInfo(
      id: _user?.id ?? profile?.id ?? 'u-test-1',
      fullName: profile?.fullName,
      username: value.isEmpty ? null : value,
      createdAt: profile?.createdAt ?? DateTime(2026, 12, 19),
      termsVersion: profile?.termsVersion,
      termsAcceptedAt: profile?.termsAcceptedAt,
    );
  }

  @override
  Future<void> acceptTerms(int version) async {
    _syncConfig();
    profile = ProfileInfo(
      id: _user?.id ?? profile?.id ?? 'u-test-1',
      fullName: profile?.fullName,
      username: profile?.username,
      createdAt: profile?.createdAt ?? DateTime(2026, 12, 19),
      termsVersion: version,
      termsAcceptedAt: DateTime(2026, 12, 19, 12),
    );
  }

  @override
  Future<List<ApplicationInfo>> fetchApplications() async {
    _syncConfig();
    if (appsError != null) throw appsError!;
    return List<ApplicationInfo>.unmodifiable(applications);
  }

  @override
  Future<ApplicationInfo> submitApplication({
    required String campaignId,
  }) async {
    _syncConfig();
    final now = DateTime(2026, 12, 19, 10, 30);
    final app = ApplicationInfo(
      id: 'app-${++_appCounter}',
      userId: _user?.id ?? 'u-test-1',
      campaignId: campaignId,
      status: 'submitted',
      createdAt: now,
    );
    applications.insert(0, app);
    return app;
  }

  @override
  Future<DocumentInfo> attachDocument({
    required String applicationId,
    required Uint8List bytes,
    required String mime,
    required String extension,
    void Function(double progress)? onProgress,
  }) async {
    _syncConfig();
    final callIndex = attached.length;
    attached.add(applicationId);
    onProgress?.call(0.4);
    final failure = attachFailures[callIndex];
    if (failure != null) throw failure;
    onProgress?.call(1.0);
    return DocumentInfo(
      id: 'doc-${attached.length}',
      applicationId: applicationId,
      userId: _user?.id ?? 'u-test-1',
      storagePath:
          'u-test-1/applications/$applicationId/proof-$callIndex.$extension',
      createdAt: DateTime(2026, 12, 19, 10, 31),
    );
  }

  @override
  Future<int> fetchAvailableBalance() async {
    _syncConfig();
    return balance;
  }

  @override
  Future<List<PayoutInfo>> fetchPayouts() async {
    _syncConfig();
    return List<PayoutInfo>.unmodifiable(payouts);
  }

  @override
  Future<void> requestPayout(String cardNumber, {required String holderName}) async {
    _syncConfig();
    payoutCards.add(cardNumber);
    payoutHolders.add(holderName);
    if (payoutError != null) throw payoutError!;
    final amount = balance;
    balance = 0;
    payouts.insert(
      0,
      PayoutInfo(
        id: 'p-${++_payoutCounter}',
        userId: _user?.id ?? 'u-test-1',
        amount: amount,
        status: 'pending',
        cardLast4: cardNumber.substring(cardNumber.length - 4),
        accountHolder: holderName,
        createdAt: DateTime(2026, 12, 19, 11),
      ),
    );
  }

  Future<void> dispose() {
    _disposed = true;
    _remoteConfig.dispose();
    return _controller.close();
  }
}

class FakeProofPicker implements ProofPicker {
  FakeProofPicker({PickedProof? proof, this.error, this.cancel = false})
    : proof =
          proof ??
          PickedProof(bytes: kTestPng, mime: 'image/png', extension: 'png');

  final PickedProof proof;
  final Object? error;
  final bool cancel;
  int calls = 0;

  @override
  Future<PickedProof?> pick() async {
    calls++;
    if (error != null) throw error!;
    if (cancel) return null;
    return proof;
  }
}

Widget buildTestApp(FakeRepository repo, {ProofPicker? picker}) {
  return JaizekApp(repository: repo, picker: picker ?? FakeProofPicker());
}

/// بارگذاری فونت واقعی وزیرمتن در تست‌ها تا چیدمان مثل گوشی واقعی سنجیده شود.
Future<void> loadTestFonts() async {
  final loader = FontLoader('Vazirmatn');
  for (final weight in ['Regular', 'Medium', 'SemiBold', 'Bold', 'Black']) {
    loader.addFont(rootBundle.load('assets/fonts/Vazirmatn-$weight.ttf'));
  }
  await loader.load();
}

void usePhoneSurface(WidgetTester tester) {
  tester.view.physicalSize = const Size(430, 932);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}
