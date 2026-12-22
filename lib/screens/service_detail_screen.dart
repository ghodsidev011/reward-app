import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../app.dart';
import '../models.dart';
import '../theme.dart';
import '../utils/format.dart';
import '../widgets/common.dart';
import 'submit_request_screen.dart';

const Set<String> _kApprovedStatuses = {
  'approved',
  'ready_for_payment',
  'paid',
};

class _ServiceLock {
  const _ServiceLock({
    this.approvedForService = false,
    this.campaignFull = false,
  });

  final bool approvedForService;
  final bool campaignFull;

  bool get locked => approvedForService || campaignFull;

  String get message => approvedForService
      ? 'قبلاً برای این سرویس تأیید شده‌اید.'
      : campaignFull
      ? 'ظرفیت این کمپین تکمیل شده است.'
      : '';
}

class ServiceDetailScreen extends StatefulWidget {
  const ServiceDetailScreen({super.key, required this.offer});

  final ServiceOffer offer;

  @override
  State<ServiceDetailScreen> createState() => _ServiceDetailScreenState();
}

class _ServiceDetailScreenState extends State<ServiceDetailScreen> {
  ServiceOffer get offer => widget.offer;
  Future<_ServiceLock>? _lockFuture;
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    _lockFuture = _loadLock();
  }

  Future<_ServiceLock> _loadLock() async {
    final repo = AppScope.of(context).repo;
    try {
      final results = await Future.wait<dynamic>([
        repo.fetchCatalog(),
        repo.fetchApplications(),
      ]);
      final offers = (results[0] as List).whereType<ServiceOffer>();
      final apps = (results[1] as List).whereType<ApplicationInfo>();
      final serviceByCampaign = {
        for (final o in offers) o.campaign.id: o.service.id,
      };
      final approvedForService = apps.any(
        (a) =>
            _kApprovedStatuses.contains(a.status) &&
            (a.campaignId == offer.campaign.id ||
                serviceByCampaign[a.campaignId] == offer.service.id),
      );
      if (approvedForService) {
        return const _ServiceLock(approvedForService: true);
      }
      if (offer.campaign.isFull) {
        return const _ServiceLock(campaignFull: true);
      }
      return const _ServiceLock();
    } catch (_) {
      // اگر بررسی اولیه ممکن نشد، سرور در زمان ثبت درخواست تصمیم می‌گیرد.
      return _ServiceLock(campaignFull: offer.campaign.isFull);
    }
  }

  Future<void> _openSubmit() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => SubmitRequestScreen(offer: offer)),
    );
    if (!mounted) return;
    setState(() {
      _lockFuture = _loadLock();
    });
  }

  Future<void> _copyCode(BuildContext context) async {
    await Clipboard.setData(ClipboardData(text: offer.campaign.referralCode));
    if (context.mounted) AppSnack.show(context, 'کد معرف کپی شد.');
  }

  Future<void> _openLink(BuildContext context) async {
    final link = offer.campaign.referralLink;
    if (link == null || link.isEmpty) return;
    final uri = Uri.tryParse(link);
    if (uri == null) {
      AppSnack.show(context, 'لینک ثبت‌نام معتبر نیست.', error: true);
      return;
    }
    try {
      final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
      if (!ok && context.mounted) {
        AppSnack.show(context, 'باز کردن لینک ممکن نشد.', error: true);
      }
    } catch (_) {
      if (context.mounted) {
        AppSnack.show(context, 'باز کردن لینک ممکن نشد.', error: true);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final service = offer.service;
    final campaign = offer.campaign;
    final conditions = splitLines(campaign.conditions);
    final proofLines = splitLines(campaign.proofInstructions);
    final link = campaign.referralLink;

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_forward_rounded),
          onPressed: () => Navigator.of(context).maybePop(),
        ),
        title: const Text('جزئیات سرویس'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(18, 6, 18, 28),
        children: [
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              gradient: AppColors.brandGradient,
              borderRadius: BorderRadius.circular(26),
              boxShadow: [
                BoxShadow(
                  color: AppColors.primary.withValues(alpha: 0.25),
                  blurRadius: 24,
                  offset: const Offset(0, 10),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 48,
                      height: 48,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.2),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Text(
                        service.name.trim().isEmpty
                            ? 'ج'
                            : service.name.trim().characters.first,
                        style: const TextStyle(
                          fontFamily: 'Vazirmatn',
                          fontSize: 22,
                          fontWeight: FontWeight.w900,
                          color: Colors.white,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        service.name,
                        style: const TextStyle(
                          fontFamily: 'Vazirmatn',
                          fontSize: 22,
                          fontWeight: FontWeight.w900,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ],
                ),
                if (service.description != null) ...[
                  const SizedBox(height: 10),
                  Text(
                    service.description!,
                    style: TextStyle(
                      fontFamily: 'Vazirmatn',
                      fontSize: 13,
                      color: Colors.white.withValues(alpha: 0.92),
                      height: 1.8,
                    ),
                  ),
                ],
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 13,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.card_giftcard_rounded,
                        color: Colors.white,
                        size: 24,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'پاداش نقدی شما',
                              style: TextStyle(
                                fontFamily: 'Vazirmatn',
                                fontSize: 11.5,
                                color: Colors.white.withValues(alpha: 0.85),
                              ),
                            ),
                            Text(
                              formatToman(campaign.userReward),
                              style: const TextStyle(
                                fontFamily: 'Vazirmatn',
                                fontSize: 21,
                                fontWeight: FontWeight.w900,
                                color: Colors.white,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('کد معرف اختصاصی شما', style: textTheme.titleMedium),
                const SizedBox(height: 4),
                Text(
                  'هنگام ثبت‌نام در این سرویس، حتماً این کد را وارد کنید.',
                  style: textTheme.bodySmall,
                ),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.fromLTRB(16, 10, 10, 10),
                  decoration: BoxDecoration(
                    color: AppColors.primarySoft,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: AppColors.primary.withValues(alpha: 0.25),
                    ),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Directionality(
                          textDirection: TextDirection.ltr,
                          child: SelectableText(
                            campaign.referralCode,
                            textAlign: TextAlign.left,
                            style: const TextStyle(
                              fontFamily: 'Vazirmatn',
                              fontSize: 22,
                              fontWeight: FontWeight.w900,
                              letterSpacing: 2.5,
                              color: AppColors.primaryDark,
                            ),
                          ),
                        ),
                      ),
                      TextButton.icon(
                        key: const Key('copyReferralButton'),
                        onPressed: () => _copyCode(context),
                        style: TextButton.styleFrom(
                          backgroundColor: Colors.white,
                          foregroundColor: AppColors.primaryDark,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 10,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        icon: const Icon(Icons.copy_rounded, size: 17),
                        label: const Text('کپی'),
                      ),
                    ],
                  ),
                ),
                if (link != null && link.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      key: const Key('openReferralLinkButton'),
                      onPressed: () => _openLink(context),
                      icon: const Icon(Icons.open_in_new_rounded, size: 18),
                      label: const Text('رفتن به سایت ثبت‌نام سرویس'),
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 14),
          _DetailSection(
            icon: Icons.fact_check_outlined,
            title: 'شرایط دریافت پاداش',
            items: conditions.isEmpty
                ? const [
                    'شرایط ویژه‌ای ثبت نشده است؛ کافی است با کد معرف ما ثبت‌نام کنید و مدرک را بفرستید.',
                  ]
                : conditions,
            numbered: true,
          ),
          const SizedBox(height: 14),
          _DetailSection(
            icon: Icons.photo_camera_outlined,
            title: 'مدرک لازم چیست؟',
            items: proofLines.isEmpty
                ? const [
                    'عکسی واضح از صفحه‌ای که نشان دهد با کد معرف ما ثبت‌نام کرده‌اید.',
                    'اطلاعات حساس مانند کد ملی، شماره کارت و رمزها را بپوشانید.',
                    'حداکثر ۳ عکس؛ هر عکس JPG یا PNG و حداکثر ۳ مگابایت.',
                  ]
                : proofLines,
          ),
          const SizedBox(height: 14),
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(
                      Icons.schedule_rounded,
                      color: AppColors.primaryDark,
                      size: 20,
                    ),
                    const SizedBox(width: 8),
                    Text('بررسی و پرداخت', style: textTheme.titleMedium),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  'هر درخواست به‌صورت دستی بررسی می‌شود. پس از تأیید، پاداش به موجودی قابل برداشت اضافه می‌شود و می‌توانید از کیف پول، درخواست واریز به کارت خودتان را ثبت کنید.',
                  style: textTheme.bodyMedium,
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(
                      Icons.report_gmailerrorred_rounded,
                      color: AppColors.danger,
                      size: 20,
                    ),
                    const SizedBox(width: 8),
                    Text('چند دلیل رایج رد شدن', style: textTheme.titleMedium),
                  ],
                ),
                const SizedBox(height: 8),
                const _BulletItem(text: 'مدرک ناخوانا، تار یا ناقص باشد.'),
                const _BulletItem(
                  text: 'ثبت‌نام بدون وارد کردن کد معرف انجام شده باشد.',
                ),
                const _BulletItem(
                  text: 'شرایط اعلام‌شده سرویس رعایت نشده باشد.',
                ),
                const _BulletItem(
                  text: 'اطلاعات حساس روی مدرک پوشانده نشده باشد.',
                ),
              ],
            ),
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        child: Container(
          padding: const EdgeInsets.fromLTRB(18, 10, 18, 12),
          decoration: const BoxDecoration(
            color: Colors.white,
            border: Border(top: BorderSide(color: AppColors.line)),
          ),
          child: FutureBuilder<_ServiceLock>(
            future: _lockFuture,
            builder: (context, snapshot) {
              final loading =
                  snapshot.connectionState == ConnectionState.waiting;
              final lock = snapshot.data ?? const _ServiceLock();
              return Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (lock.locked) ...[
                    InfoBanner(
                      key: const Key('serviceLockBanner'),
                      text: lock.message,
                      icon: Icons.lock_outline_rounded,
                      foreground: AppColors.warn,
                      background: AppColors.warnSoft,
                    ),
                    const SizedBox(height: 10),
                  ],
                  PrimaryButton(
                    key: const Key('goToSubmitButton'),
                    label: loading
                        ? 'در حال بررسی وضعیت…'
                        : lock.locked
                        ? lock.message
                        : 'ثبت درخواست و ارسال مدرک',
                    icon: lock.locked
                        ? Icons.lock_rounded
                        : Icons.upload_file_rounded,
                    onPressed: loading || lock.locked ? null : _openSubmit,
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

class _DetailSection extends StatelessWidget {
  const _DetailSection({
    required this.icon,
    required this.title,
    required this.items,
    this.numbered = false,
  });

  final IconData icon;
  final String title;
  final List<String> items;
  final bool numbered;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: AppColors.primaryDark, size: 20),
              const SizedBox(width: 8),
              Text(title, style: Theme.of(context).textTheme.titleMedium),
            ],
          ),
          const SizedBox(height: 10),
          for (var i = 0; i < items.length; i++)
            Padding(
              padding: EdgeInsets.only(bottom: i == items.length - 1 ? 0 : 9),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (numbered)
                    Container(
                      width: 24,
                      height: 24,
                      margin: const EdgeInsets.only(top: 1),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: AppColors.primarySoft,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        toFaDigits(i + 1),
                        style: const TextStyle(
                          fontFamily: 'Vazirmatn',
                          fontSize: 11.5,
                          fontWeight: FontWeight.w800,
                          color: AppColors.primaryDark,
                        ),
                      ),
                    )
                  else
                    const Padding(
                      padding: EdgeInsets.only(top: 7, left: 8, right: 2),
                      child: Icon(
                        Icons.circle,
                        size: 6,
                        color: AppColors.primary,
                      ),
                    ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      items[i],
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _BulletItem extends StatelessWidget {
  const _BulletItem({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 7),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            padding: EdgeInsets.only(top: 8, left: 8),
            child: Icon(Icons.circle, size: 5, color: AppColors.danger),
          ),
          Expanded(
            child: Text(text, style: Theme.of(context).textTheme.bodyMedium),
          ),
        ],
      ),
    );
  }
}
