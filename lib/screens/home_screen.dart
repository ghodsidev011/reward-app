import 'package:flutter/material.dart';

import '../app.dart';
import '../models.dart';
import '../theme.dart';
import '../utils/format.dart';
import '../widgets/common.dart';
import 'service_detail_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeData {
  const _HomeData({required this.offers, required this.applications});

  final List<ServiceOffer> offers;
  final List<ApplicationInfo> applications;
}

class _HomeScreenState extends State<HomeScreen> {
  late Future<_HomeData> _future;
  bool _started = false;

  Future<_HomeData> _load() async {
    final repo = AppScope.of(context).repo;
    final offers = await repo.fetchCatalog();
    List<ApplicationInfo> apps = const [];
    try {
      apps = await repo.fetchApplications();
    } catch (_) {
      // اگر خواندن درخواست‌ها ممکن نشد، فقط قفل‌ها نمایش داده نمی‌شوند.
    }
    return _HomeData(offers: offers, applications: apps);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    _future = _load();
  }

  Future<void> _refresh() async {
    final future = _load();
    setState(() {
      _future = future;
    });
    try {
      await future;
    } catch (_) {
      // خطا در FutureBuilder نمایش داده می‌شود.
    }
  }

  void _retry() {
    final future = _load();
    setState(() {
      _future = future;
    });
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<_HomeData>(
      future: _future,
      builder: (context, snapshot) {
        final now = DateTime.now();
        final offers = snapshot.data?.offers ?? const <ServiceOffer>[];
        final liveOffers = offers
            .where((offer) => offer.isLiveAt(now))
            .toList();
        const approvedStatuses = {
          'approved',
          'ready_for_payment',
          'paid',
        };
        final serviceByCampaign = {
          for (final offer in offers) offer.campaign.id: offer.service.id,
        };
        final approvedServices = <String>{
          for (final app in snapshot.data?.applications ?? const [])
            if (approvedStatuses.contains(app.status) &&
                serviceByCampaign[app.campaignId] != null)
              serviceByCampaign[app.campaignId]!,
        };
        return RefreshIndicator(
          color: AppColors.primary,
          onRefresh: _refresh,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(18, 12, 18, 28),
            children: [
              const _HomeHeader(),
              const SizedBox(height: 22),
              SectionTitle(
                title: 'سرویس‌های فعال',
                subtitle: snapshot.hasData
                    ? '${toFaDigits(liveOffers.length)} سرویس برای دریافت پاداش نقدی'
                    : 'در حال دریافت لیست سرویس‌ها…',
              ),
              if (snapshot.connectionState == ConnectionState.waiting)
                const LoadingView()
              else if (snapshot.hasError)
                ErrorView(
                  message: friendlyError(snapshot.error!),
                  onRetry: _retry,
                )
              else if (liveOffers.isEmpty)
                const EmptyView(
                  icon: Icons.storefront_outlined,
                  title: 'فعلاً سرویس فعالی وجود ندارد',
                  message:
                      'به‌زودی سرویس‌های جدید با پاداش نقدی اضافه می‌شوند.',
                )
              else
                ...List.generate(liveOffers.length, (index) {
                  final offer = liveOffers[index];
                  final approved = approvedServices.contains(offer.service.id);
                  return Padding(
                    padding: EdgeInsets.only(
                      bottom: index == liveOffers.length - 1 ? 0 : 12,
                    ),
                    child: _OfferCard(
                      offer: offer,
                      index: index,
                      lockedLabel: approved
                          ? 'قبلاً تأیید شده‌اید'
                          : offer.campaign.isFull
                          ? 'ظرفیت تکمیل شد'
                          : null,
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => ServiceDetailScreen(offer: offer),
                        ),
                      ),
                    ),
                  );
                }),
              const SizedBox(height: 22),
              const _HowItWorks(),
            ],
          ),
        );
      },
    );
  }
}

class _HomeHeader extends StatelessWidget {
  const _HomeHeader();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: AppColors.brandGradient,
        borderRadius: BorderRadius.circular(28),
        boxShadow: [
          BoxShadow(
            color: AppColors.primary.withValues(alpha: 0.28),
            blurRadius: 26,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: Stack(
        children: [
          Positioned(
            left: -38,
            top: -48,
            child: Container(
              width: 140,
              height: 140,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white.withValues(alpha: 0.09),
              ),
            ),
          ),
          Positioned(
            left: 46,
            bottom: -62,
            child: Container(
              width: 110,
              height: 110,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white.withValues(alpha: 0.07),
              ),
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const LogoMark(size: 44, radius: 13),
                  const SizedBox(width: 10),
                  const Text(
                    'جایزک',
                    style: TextStyle(
                      fontFamily: 'Vazirmatn',
                      fontSize: 21,
                      fontWeight: FontWeight.w900,
                      color: Colors.white,
                    ),
                  ),
                  const Spacer(),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 11,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.18),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.payments_outlined,
                          size: 15,
                          color: Colors.white,
                        ),
                        SizedBox(width: 5),
                        Text(
                          'پاداش نقدی',
                          style: TextStyle(
                            fontFamily: 'Vazirmatn',
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                            color: Colors.white,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              const Text(
                'ثبت‌نام با کد معرف،\nپاداش نقدی بگیر!',
                style: TextStyle(
                  fontFamily: 'Vazirmatn',
                  fontSize: 24,
                  fontWeight: FontWeight.w900,
                  color: Colors.white,
                  height: 1.5,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'یکی از سرویس‌های زیر را انتخاب کن، با کد معرف ما ثبت‌نام کن و عکس مدرک را بفرست.',
                style: TextStyle(
                  fontFamily: 'Vazirmatn',
                  fontSize: 12.5,
                  fontWeight: FontWeight.w400,
                  color: Colors.white.withValues(alpha: 0.9),
                  height: 1.8,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _OfferCard extends StatelessWidget {
  const _OfferCard({
    required this.offer,
    required this.index,
    this.lockedLabel,
    required this.onTap,
  });

  final ServiceOffer offer;
  final int index;
  final String? lockedLabel;
  final VoidCallback onTap;

  static const _palettes = [
    [Color(0xFF3B82F6), Color(0xFF1D4ED8)],
    [Color(0xFF8B5CF6), Color(0xFF5B21B6)],
    [Color(0xFFF59E0B), Color(0xFFB45309)],
    [Color(0xFF10B981), Color(0xFF047857)],
    [Color(0xFFEF4444), Color(0xFFB91C1C)],
    [Color(0xFF06B6D4), Color(0xFF0E7490)],
  ];

  @override
  Widget build(BuildContext context) {
    final palette = _palettes[index % _palettes.length];
    final service = offer.service;
    final campaign = offer.campaign;
    final letter = service.name.trim().isEmpty
        ? 'ج'
        : service.name.trim().characters.first;
    return AppCard(
      key: Key('offer_${campaign.id}'),
      onTap: onTap,
      padding: const EdgeInsets.all(16),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 54,
            height: 54,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: palette,
                begin: Alignment.topRight,
                end: Alignment.bottomLeft,
              ),
              borderRadius: BorderRadius.circular(18),
            ),
            child: Text(
              letter,
              style: const TextStyle(
                fontFamily: 'Vazirmatn',
                fontSize: 23,
                fontWeight: FontWeight.w900,
                color: Colors.white,
              ),
            ),
          ),
          const SizedBox(width: 13),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  service.name,
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                if (service.description != null) ...[
                  const SizedBox(height: 3),
                  Text(
                    service.description!,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodySmall
                        ?.copyWith(fontSize: 12.5),
                  ),
                ],
                const SizedBox(height: 10),
                Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.primarySoft,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        '${formatToman(campaign.userReward)} پاداش',
                        style: const TextStyle(
                          fontFamily: 'Vazirmatn',
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: AppColors.primaryDark,
                        ),
                      ),
                    ),
                    if (lockedLabel != null)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.warnSoft,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.lock_rounded,
                              size: 13,
                              color: AppColors.warn,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              lockedLabel!,
                              style: const TextStyle(
                                fontFamily: 'Vazirmatn',
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                                color: AppColors.warn,
                              ),
                            ),
                          ],
                        ),
                      )
                    else
                      const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            'مشاهده و شرکت',
                            style: TextStyle(
                              fontFamily: 'Vazirmatn',
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: AppColors.primaryDark,
                            ),
                          ),
                          SizedBox(width: 2),
                          Icon(
                            Icons.arrow_back_rounded,
                            size: 16,
                            color: AppColors.primaryDark,
                          ),
                        ],
                      ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _HowItWorks extends StatelessWidget {
  const _HowItWorks();

  @override
  Widget build(BuildContext context) {
    const steps = [
      (
        Icons.touch_app_outlined,
        'سرویس را انتخاب کن',
        'شرایط و کد معرف را ببین.',
      ),
      (
        Icons.person_add_alt_1_outlined,
        'با کد معرف ثبت‌نام کن',
        'در سرویس موردنظر با کد ما ثبت‌نام کن.',
      ),
      (
        Icons.upload_file_outlined,
        'مدرک را بفرست',
        'عکس واضح با اطلاعات حساس پوشانده‌شده.',
      ),
      (
        Icons.account_balance_wallet_outlined,
        'پاداش را بگیر',
        'پس از تأیید، پاداش به موجودی اضافه می‌شود.',
      ),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionTitle(title: 'جایزک چطور کار می‌کند؟'),
        AppCard(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
          child: Column(
            children: [
              for (var i = 0; i < steps.length; i++)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 11),
                  child: Row(
                    children: [
                      Container(
                        width: 40,
                        height: 40,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: AppColors.primarySoft,
                          borderRadius: BorderRadius.circular(13),
                        ),
                        child: Icon(
                          steps[i].$1,
                          size: 20,
                          color: AppColors.primaryDark,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              steps[i].$2,
                              style: Theme.of(context).textTheme.titleMedium
                                  ?.copyWith(fontSize: 13.5),
                            ),
                            Text(
                              steps[i].$3,
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                          ],
                        ),
                      ),
                      Text(
                        toFaDigits(i + 1),
                        style: const TextStyle(
                          fontFamily: 'Vazirmatn',
                          fontSize: 20,
                          fontWeight: FontWeight.w900,
                          color: AppColors.primarySoft,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}
