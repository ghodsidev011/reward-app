// مدل‌های داده اپ؛ منطبق با جدول‌های واقعی Supabase.

int _asInt(dynamic value) {
  if (value is int) return value;
  if (value is num) return value.round();
  if (value is String) return int.tryParse(value) ?? 0;
  return 0;
}

DateTime? _asDate(dynamic value) {
  if (value == null) return null;
  if (value is DateTime) return value;
  return DateTime.tryParse(value.toString());
}

String? _asString(dynamic value) {
  if (value == null) return null;
  final text = value.toString().trim();
  return text.isEmpty ? null : text;
}

class AppUser {
  const AppUser({required this.id, this.phone});

  final String id;

  /// شماره به شکل ذخیره‌شده در Supabase؛ مثلاً 989121234567.
  final String? phone;
}

class ProfileInfo {
  const ProfileInfo({
    required this.id,
    this.fullName,
    this.username,
    this.createdAt,
    this.termsVersion,
    this.termsAcceptedAt,
  });

  final String id;
  final String? fullName;
  final String? username;
  final DateTime? createdAt;
  final int? termsVersion;
  final DateTime? termsAcceptedAt;

  bool hasAcceptedTerms(int currentVersion) =>
      termsVersion != null && termsVersion! >= currentVersion;

  factory ProfileInfo.fromMap(Map<String, dynamic> map) => ProfileInfo(
    id: map['id'].toString(),
    fullName: _asString(map['full_name']),
    username: _asString(map['username']),
    createdAt: _asDate(map['created_at']),
    termsVersion: map['terms_version'] == null
        ? null
        : _asInt(map['terms_version']),
    termsAcceptedAt: _asDate(map['terms_accepted_at']),
  );
}

class ServiceInfo {
  const ServiceInfo({
    required this.id,
    required this.name,
    this.description,
    this.isActive = true,
    this.createdAt,
    this.deletedAt,
  });

  final String id;
  final String name;
  final String? description;
  final bool isActive;
  final DateTime? createdAt;

  /// زمان حذف/بایگانی امن سرویس توسط ادمین؛ سرویس حذف‌شده در اپ نمایش داده نمی‌شود.
  final DateTime? deletedAt;

  factory ServiceInfo.fromMap(Map<String, dynamic> map) => ServiceInfo(
    id: map['id'].toString(),
    name: (map['name'] ?? 'سرویس').toString(),
    description: _asString(map['description']),
    isActive: map['is_active'] != false,
    createdAt: _asDate(map['created_at']),
    deletedAt: _asDate(map['deleted_at']),
  );
}

class CampaignInfo {
  const CampaignInfo({
    required this.id,
    required this.serviceId,
    required this.referralCode,
    this.referralLink,
    required this.userReward,
    this.conditions,
    this.proofInstructions,
    this.startsAt,
    this.endsAt,
    this.isActive = true,
    this.createdAt,
    this.maxApproved,
    this.approvedCount = 0,
    this.isFull = false,
    this.deletedAt,
  });

  final String id;
  final String serviceId;
  final String referralCode;
  final String? referralLink;
  final int userReward;
  final String? conditions;
  final String? proofInstructions;
  final DateTime? startsAt;
  final DateTime? endsAt;
  final bool isActive;
  final DateTime? createdAt;

  /// زمان حذف/بایگانی امن کمپین توسط ادمین.
  final DateTime? deletedAt;

  /// سقف تعداد درخواست‌های تأییدشده. null یا ۰ یعنی بدون محدودیت.
  final int? maxApproved;
  final int approvedCount;

  /// آیا سقف کمپین پر شده است؟
  final bool isFull;

  bool get hasUnlimitedCapacity => maxApproved == null || maxApproved! <= 0;

  CampaignInfo withCapacity({
    int? maxApproved,
    int? approvedCount,
    bool? isFull,
    bool replaceMaxApproved = false,
  }) => CampaignInfo(
    id: id,
    serviceId: serviceId,
    referralCode: referralCode,
    referralLink: referralLink,
    userReward: userReward,
    conditions: conditions,
    proofInstructions: proofInstructions,
    startsAt: startsAt,
    endsAt: endsAt,
    isActive: isActive,
    createdAt: createdAt,
    maxApproved: replaceMaxApproved ? maxApproved : (maxApproved ?? this.maxApproved),
    approvedCount: approvedCount ?? this.approvedCount,
    isFull: isFull ?? this.isFull,
    deletedAt: deletedAt,
  );

  bool isLiveAt(DateTime now) {
    if (!isActive) return false;
    if (startsAt != null && now.isBefore(startsAt!)) return false;
    if (endsAt != null && now.isAfter(endsAt!)) return false;
    return true;
  }

  factory CampaignInfo.fromMap(Map<String, dynamic> map) => CampaignInfo(
    id: map['id'].toString(),
    serviceId: map['service_id'].toString(),
    referralCode: (map['referral_code'] ?? '').toString(),
    referralLink: _asString(map['referral_link']),
    userReward: _asInt(map['user_reward']),
    conditions: _asString(map['conditions']),
    proofInstructions: _asString(map['proof_instructions']),
    startsAt: _asDate(map['starts_at']),
    endsAt: _asDate(map['ends_at']),
    isActive: map['is_active'] != false,
    createdAt: _asDate(map['created_at']),
    maxApproved: map['max_approved'] == null
        ? null
        : _asInt(map['max_approved']),
    deletedAt: _asDate(map['deleted_at']),
  );
}

/// یک کمپین به همراه سرویس مربوط به آن.
class ServiceOffer {
  const ServiceOffer({required this.service, required this.campaign});

  final ServiceInfo service;
  final CampaignInfo campaign;

  bool isLiveAt(DateTime now) => service.isActive && campaign.isLiveAt(now);
}

class ApplicationInfo {
  const ApplicationInfo({
    required this.id,
    required this.userId,
    required this.campaignId,
    required this.status,
    this.reviewNote,
    this.createdAt,
    this.reviewedAt,
  });

  final String id;
  final String userId;
  final String campaignId;
  final String status;
  final String? reviewNote;
  final DateTime? createdAt;
  final DateTime? reviewedAt;

  factory ApplicationInfo.fromMap(Map<String, dynamic> map) => ApplicationInfo(
    id: map['id'].toString(),
    userId: map['user_id'].toString(),
    campaignId: map['campaign_id'].toString(),
    status: (map['status'] ?? 'submitted').toString(),
    reviewNote: _asString(map['review_note']),
    createdAt: _asDate(map['created_at']),
    reviewedAt: _asDate(map['reviewed_at']),
  );
}

class DocumentInfo {
  const DocumentInfo({
    required this.id,
    required this.applicationId,
    required this.userId,
    required this.storagePath,
    this.sha256,
    this.createdAt,
  });

  final String id;
  final String applicationId;
  final String userId;
  final String storagePath;
  final String? sha256;
  final DateTime? createdAt;

  factory DocumentInfo.fromMap(Map<String, dynamic> map) => DocumentInfo(
    id: map['id'].toString(),
    applicationId: map['application_id'].toString(),
    userId: map['user_id'].toString(),
    storagePath: map['storage_path'].toString(),
    sha256: _asString(map['sha256']),
    createdAt: _asDate(map['created_at']),
  );
}

class PayoutInfo {
  const PayoutInfo({
    required this.id,
    required this.userId,
    this.applicationId,
    required this.amount,
    required this.status,
    this.cardLast4,
    this.accountHolder,
    this.paymentReference,
    this.createdAt,
    this.paidAt,
  });

  final String id;
  final String userId;
  final String? applicationId;
  final int amount;
  final String status;
  final String? cardLast4;
  final String? accountHolder;
  final String? paymentReference;
  final DateTime? createdAt;
  final DateTime? paidAt;

  factory PayoutInfo.fromMap(Map<String, dynamic> map) => PayoutInfo(
    id: map['id'].toString(),
    userId: map['user_id'].toString(),
    applicationId: _asString(map['application_id']),
    amount: _asInt(map['amount']),
    status: (map['status'] ?? 'pending').toString(),
    cardLast4: _asString(map['card_last4']),
    accountHolder: _asString(map['account_holder']),
    paymentReference: _asString(map['payment_reference']),
    createdAt: _asDate(map['created_at']),
    paidAt: _asDate(map['paid_at']),
  );
}

class WalletSnapshot {
  const WalletSnapshot({required this.balance, required this.payouts});

  final int balance;
  final List<PayoutInfo> payouts;
}

/// تنظیمات لحظه‌ای اپ که از جدول `app_config` در سرور خوانده می‌شود.
/// پیش‌فرض: قفل نیست و حداقل نسخه خالی است.
class RemoteConfig {
  const RemoteConfig({
    this.locked = false,
    this.lockMessage,
    this.minVersion,
    this.updateMessage,
    this.downloadUrl,
  });

  final bool locked;
  final String? lockMessage;
  final String? minVersion;
  final String? updateMessage;
  final String? downloadUrl;

  /// اگر نسخهٔ فعلی اپ کمتر از min_version باشد، آپدیت اجباری است.
  bool isUpdateRequired(String currentVersion) {
    final min = minVersion;
    if (min == null || min.trim().isEmpty) return false;
    return compareVersions(currentVersion, min) < 0;
  }

  factory RemoteConfig.fromMap(Map<String, dynamic> map) => RemoteConfig(
    locked: map['locked'] == true,
    lockMessage: _asString(map['lock_message']),
    minVersion: _asString(map['min_version']),
    updateMessage: _asString(map['update_message']),
    downloadUrl: _asString(map['download_url']),
  );

  @override
  bool operator ==(Object other) =>
      other is RemoteConfig &&
      other.locked == locked &&
      other.lockMessage == lockMessage &&
      other.minVersion == minVersion &&
      other.updateMessage == updateMessage &&
      other.downloadUrl == downloadUrl;

  @override
  int get hashCode =>
      Object.hash(locked, lockMessage, minVersion, updateMessage, downloadUrl);
}

int _versionPart(String part) {
  final match = RegExp(r'\d+').firstMatch(part);
  return match == null ? 0 : int.parse(match.group(0)!);
}

List<int> _versionParts(String version) {
  final cleaned = version
      .trim()
      .replaceFirst(RegExp(r'^[vV]\s*'), '')
      .split('+')
      .first;
  final parts = cleaned.split('.').map(_versionPart).toList();
  while (parts.length < 3) {
    parts.add(0);
  }
  return parts;
}

/// مقایسهٔ عددی نسخه‌ها؛ مثلاً «1.1.4» از «1.1.3» بزرگ‌تر است.
int compareVersions(String a, String b) {
  final pa = _versionParts(a);
  final pb = _versionParts(b);
  final len = pa.length > pb.length ? pa.length : pb.length;
  for (var i = 0; i < len; i++) {
    final va = i < pa.length ? pa[i] : 0;
    final vb = i < pb.length ? pb[i] : 0;
    if (va != vb) return va.compareTo(vb);
  }
  return 0;
}

/// خطای قابل نمایش به کاربر با پیام فارسی.
class AppException implements Exception {
  const AppException(this.message);

  final String message;

  @override
  String toString() => message;
}
