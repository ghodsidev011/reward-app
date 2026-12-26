import 'dart:async';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../config.dart';
import '../models.dart';
import '../utils/format.dart';

/// ذخیره‌سازی نشست در Android Keystore (از طریق flutter_secure_storage).
class SecureLocalStorage extends LocalStorage {
  SecureLocalStorage({
    required this.persistSessionKey,
    FlutterSecureStorage? storage,
  }) : _storage = storage ?? const FlutterSecureStorage();

  final String persistSessionKey;
  final FlutterSecureStorage _storage;

  @override
  Future<void> initialize() async {}

  @override
  Future<bool> hasAccessToken() async {
    final token = await accessToken();
    return token != null && token.isNotEmpty;
  }

  @override
  Future<String?> accessToken() => _storage.read(key: persistSessionKey);

  @override
  Future<void> persistSession(String persistSessionString) =>
      _storage.write(key: persistSessionKey, value: persistSessionString);

  @override
  Future<void> removePersistedSession() =>
      _storage.delete(key: persistSessionKey);
}

/// قرارداد داده‌ای اپ؛ پیاده‌سازی واقعی از Supabase استفاده می‌کند و در تست‌ها
/// یک پیاده‌سازی ساختگی جای آن می‌نشیند.
abstract class RewardRepository {
  AppUser? get currentUser;

  /// تنظیمات زندهٔ سرور (قفل اپ و حداقل نسخه). با خطای شبکه تغییر نمی‌کند.
  ValueListenable<RemoteConfig> get remoteConfig;

  /// خواندن دوبارهٔ تنظیمات از سرور؛ در صورت خطا مقدار قبلی/پیش‌فرض می‌ماند.
  Future<void> refreshRemoteConfig();

  Stream<AppUser?> get authChanges;

  Future<void> sendOtp(String phoneE164);

  Future<AppUser> verifyOtp({required String phoneE164, required String code});

  Future<void> signOut();

  /// همه سرویس‌ها و کمپین‌ها؛ فیلتر فعال‌بودن در لایه نمایش انجام می‌شود.
  Future<List<ServiceOffer>> fetchCatalog();

  Future<ProfileInfo?> fetchProfile();

  Future<void> updateFullName(String fullName);

  /// نام کاربری یکتا را در پروفایل ذخیره می‌کند؛ رشتهٔ خالی نام کاربری را پاک می‌کند.
  Future<void> updateUsername(String username);

  /// پذیرش نسخهٔ فعلی قوانین را در پروفایل کاربر ثبت می‌کند.
  Future<void> acceptTerms(int version);

  Future<List<ApplicationInfo>> fetchApplications();

  Future<ApplicationInfo> submitApplication({required String campaignId});

  Future<DocumentInfo> attachDocument({
    required String applicationId,
    required Uint8List bytes,
    required String mime,
    required String extension,
    void Function(double progress)? onProgress,
  });

  Future<int> fetchAvailableBalance();

  Future<List<PayoutInfo>> fetchPayouts();

  /// کل موجودی قابل برداشت را به کارت واردشده و با نام صاحب حساب درخواست می‌کند.
  Future<void> requestPayout(String cardNumber, {required String holderName});
}

class SupabaseRewardRepository implements RewardRepository {
  SupabaseRewardRepository(this._client);

  final SupabaseClient _client;
  final ValueNotifier<RemoteConfig> _remoteConfig =
      ValueNotifier<RemoteConfig>(const RemoteConfig());
  Future<void>? _configRefresh;

  @override
  ValueListenable<RemoteConfig> get remoteConfig => _remoteConfig;

  @override
  Future<void> refreshRemoteConfig() {
    final running = _configRefresh;
    if (running != null) return running;
    final future = _loadRemoteConfig().whenComplete(
      () => _configRefresh = null,
    );
    _configRefresh = future;
    return future;
  }

  Future<void> _loadRemoteConfig() async {
    try {
      final row = await _client
          .from('app_config')
          .select(
            'locked, lock_message, min_version, update_message, download_url',
          )
          .eq('id', 1)
          .maybeSingle()
          .timeout(const Duration(seconds: 8));
      if (row != null) {
        _remoteConfig.value = RemoteConfig.fromMap(
          Map<String, dynamic>.from(row),
        );
      }
    } catch (_) {
      // خطای شبکه یا نبود جدول: مقدار قبلی/پیش‌فرض می‌ماند و اپ عادی کار می‌کند.
    }
  }

  /// با هر درخواست به سرور، تنظیمات هم دوباره خوانده می‌شود.
  void _syncConfig() {
    unawaited(refreshRemoteConfig());
  }

  String get _uid {
    final user = _client.auth.currentUser;
    if (user == null) {
      throw const AppException('برای ادامه باید وارد حساب خود شوید.');
    }
    return user.id;
  }

  AppUser _mapUser(User? user) => AppUser(
    id: user!.id,
    phone: user.phone ?? user.userMetadata?['phone']?.toString(),
  );

  @override
  AppUser? get currentUser {
    final user = _client.auth.currentUser;
    return user == null ? null : _mapUser(user);
  }

  @override
  Stream<AppUser?> get authChanges => _client.auth.onAuthStateChange
      .where((event) => event.event != AuthChangeEvent.initialSession)
      .map(
        (event) =>
            event.session?.user == null ? null : _mapUser(event.session!.user),
      )
      .distinct((a, b) => a?.id == b?.id);

  @override
  Future<void> sendOtp(String phoneE164) async {
    _syncConfig();
    await _client.auth.signInWithOtp(phone: phoneE164);
  }

  @override
  Future<AppUser> verifyOtp({
    required String phoneE164,
    required String code,
  }) async {
    _syncConfig();
    final response = await _client.auth.verifyOTP(
      type: OtpType.sms,
      phone: phoneE164,
      token: code,
    );
    final user = response.user ?? _client.auth.currentUser;
    if (user == null) {
      throw const AppException('ورود ناموفق بود. دوباره تلاش کنید.');
    }
    return _mapUser(user);
  }

  @override
  Future<void> signOut() => _client.auth.signOut();

  @override
  Future<List<ServiceOffer>> fetchCatalog() async {
    _syncConfig();
    final serviceRows = await _client
        .from('services')
        .select('*')
        .order('created_at');
    final campaignRows = await _client
        .from('campaigns')
        .select('*')
        .order('created_at');
    final services = (serviceRows as List)
        .whereType<Map<String, dynamic>>()
        .map(ServiceInfo.fromMap)
        .where((service) => service.deletedAt == null)
        .toList();
    final campaigns = (campaignRows as List)
        .whereType<Map<String, dynamic>>()
        .map(CampaignInfo.fromMap)
        .where((campaign) => campaign.deletedAt == null)
        .toList();
    // سقف درخواست‌های تأییدشده هر کمپین؛ اگر migration هنوز اجرا نشده باشد،
    // کمپین بدون محدودیت در نظر گرفته می‌شود.
    final capacityById = <String, Map<String, dynamic>>{};
    try {
      final capRows = await _client.rpc('campaign_capacities');
      if (capRows is List) {
        for (final row in capRows.whereType<Map>()) {
          final map = Map<String, dynamic>.from(row);
          final id = map['campaign_id']?.toString();
          if (id != null) capacityById[id] = map;
        }
      }
    } catch (_) {
      // نادیده گرفتن خطای نبود RPC؛ ظرفیت پیش‌فرض بدون محدودیت است.
    }
    final byId = {for (final service in services) service.id: service};
    final offers = <ServiceOffer>[];
    for (final campaign in campaigns) {
      final service = byId[campaign.serviceId];
      if (service != null) {
        final cap = capacityById[campaign.id];
        final withCap = cap == null
            ? campaign
            : campaign.withCapacity(
                maxApproved: cap['max_approved'] == null
                    ? null
                    : (cap['max_approved'] as num).toInt(),
                replaceMaxApproved: true,
                approvedCount: (cap['approved_count'] as num?)?.toInt() ?? 0,
                isFull: cap['is_full'] == true,
              );
        offers.add(ServiceOffer(service: service, campaign: withCap));
      }
    }
    offers.sort((a, b) {
      final aDate = a.campaign.createdAt ?? a.service.createdAt;
      final bDate = b.campaign.createdAt ?? b.service.createdAt;
      if (aDate == null || bDate == null) return 0;
      return aDate.compareTo(bDate);
    });
    return offers;
  }

  @override
  Future<ProfileInfo?> fetchProfile() async {
    _syncConfig();
    final row = await _client
        .from('profiles')
        .select('*')
        .eq('id', _uid)
        .maybeSingle();
    if (row == null) return null;
    return ProfileInfo.fromMap(Map<String, dynamic>.from(row));
  }

  @override
  Future<void> updateFullName(String fullName) async {
    _syncConfig();
    final uid = _uid;
    final trimmed = fullName.trim();
    if (trimmed.isEmpty) {
      throw const AppException('نام و نام خانوادگی را وارد کنید.');
    }
    await _client.from('profiles').upsert({
      'id': uid,
      'full_name': trimmed,
    }, onConflict: 'id');
  }

  @override
  Future<void> updateUsername(String username) async {
    _syncConfig();
    await _client.rpc(
      'set_username',
      params: {'p_username': username.trim()},
    );
  }

  @override
  Future<void> acceptTerms(int version) async {
    _syncConfig();
    await _client.rpc('accept_terms', params: {'p_version': version});
  }

  @override
  Future<List<ApplicationInfo>> fetchApplications() async {
    _syncConfig();
    final rows = await _client
        .from('applications')
        .select('*')
        .eq('user_id', _uid)
        .order('created_at', ascending: false);
    return (rows as List)
        .whereType<Map<String, dynamic>>()
        .map(ApplicationInfo.fromMap)
        .toList();
  }

  /// ثبت درخواست فقط شامل شناسه کمپین و شناسه کاربر است. وضعیت، مبلغ و
  /// تصمیم‌ها را سرور تعیین می‌کند.
  @override
  Future<ApplicationInfo> submitApplication({
    required String campaignId,
  }) async {
    _syncConfig();
    final row = await _client
        .from('applications')
        .insert({'user_id': _uid, 'campaign_id': campaignId})
        .select('*')
        .single();
    return ApplicationInfo.fromMap(Map<String, dynamic>.from(row));
  }

  /// آپلود عکس در باکت خصوصی user-documents و ثبت ردیف مدرک.
  /// مسیر باید با شناسه کاربر شروع شود (سیاست دسترسی باکت).
  @override
  Future<DocumentInfo> attachDocument({
    required String applicationId,
    required Uint8List bytes,
    required String mime,
    required String extension,
    void Function(double progress)? onProgress,
  }) async {
    _syncConfig();
    if (bytes.length > AppConfig.maxUploadBytes) {
      throw const AppException('حجم عکس بیشتر از ۳ مگابایت است.');
    }
    final kind = detectImageKind(bytes);
    if (kind == null) {
      throw const AppException('فقط عکس JPG یا PNG مجاز است.');
    }
    final uid = _uid;
    final random = Random.secure().nextInt(1 << 32).toRadixString(16);
    final path =
        '$uid/applications/$applicationId/${DateTime.now().millisecondsSinceEpoch}_$random.${kind.extension}';

    onProgress?.call(0.05);
    await _client.storage
        .from('user-documents')
        .uploadBinary(
          path,
          bytes,
          fileOptions: FileOptions(contentType: kind.mime, upsert: false),
        );
    onProgress?.call(0.85);

    final digest = sha256.convert(bytes).toString();
    final row = await _client
        .from('documents')
        .insert({
          'application_id': applicationId,
          'user_id': uid,
          'storage_path': path,
          'sha256': digest,
        })
        .select('*')
        .single();
    onProgress?.call(1.0);
    return DocumentInfo.fromMap(Map<String, dynamic>.from(row));
  }

  @override
  Future<int> fetchAvailableBalance() async {
    _syncConfig();
    final value = await _client.rpc('available_balance');
    if (value is int) return value;
    if (value is num) return value.round();
    if (value is String) return int.tryParse(value) ?? 0;
    return 0;
  }

  @override
  Future<List<PayoutInfo>> fetchPayouts() async {
    _syncConfig();
    final rows = await _client
        .from('payouts')
        .select('*')
        .eq('user_id', _uid)
        .order('created_at', ascending: false);
    return (rows as List)
        .whereType<Map<String, dynamic>>()
        .map(PayoutInfo.fromMap)
        .toList();
  }

  @override
  Future<void> requestPayout(String cardNumber, {required String holderName}) async {
    _syncConfig();
    final digits = digitsOnly(cardNumber);
    final name = holderName.trim();
    await _client.rpc('request_payout_v2', params: {
      'p_card': digits,
      'p_holder_name': name,
    });
  }
}
