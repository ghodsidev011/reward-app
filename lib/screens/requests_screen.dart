import 'package:flutter/material.dart';

import '../app.dart';
import '../models.dart';
import '../theme.dart';
import '../utils/format.dart';
import '../widgets/common.dart';

class RequestsScreen extends StatefulWidget {
  const RequestsScreen({super.key});

  @override
  State<RequestsScreen> createState() => _RequestsScreenState();
}

class _RequestsData {
  const _RequestsData({required this.offersById, required this.applications});

  final Map<String, ServiceOffer> offersById;
  final List<ApplicationInfo> applications;
}

class _RequestsScreenState extends State<RequestsScreen> {
  late Future<_RequestsData> _future;
  bool _started = false;
  String? _busyId;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    _future = _load();
  }

  Future<_RequestsData> _load() async {
    final repo = AppScope.of(context).repo;
    final offers = await repo.fetchCatalog();
    final applications = await repo.fetchApplications();
    return _RequestsData(
      offersById: {for (final offer in offers) offer.campaign.id: offer},
      applications: applications,
    );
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

  Future<void> _attachProof(ApplicationInfo app) async {
    if (_busyId != null) return;
    final scope = AppScope.of(context);
    try {
      final proof = await scope.picker.pick();
      if (proof == null) return;
      setState(() => _busyId = app.id);
      await scope.repo.attachDocument(
        applicationId: app.id,
        bytes: proof.bytes,
        mime: proof.mime,
        extension: proof.extension,
      );
      if (!mounted) return;
      AppSnack.show(context, 'مدرک جدید ارسال شد و در انتظار بررسی است.');
      await _refresh();
    } catch (e) {
      if (mounted) AppSnack.show(context, friendlyError(e), error: true);
    } finally {
      if (mounted) setState(() => _busyId = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<_RequestsData>(
      future: _future,
      builder: (context, snapshot) {
        final data = snapshot.data;
        return RefreshIndicator(
          color: AppColors.primary,
          onRefresh: _refresh,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(18, 14, 18, 28),
            children: [
              Text(
                'درخواست‌های من',
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              const SizedBox(height: 3),
              Text(
                'وضعیت درخواست‌ها و مدارک ارسالی‌ات را اینجا ببین.',
                style: Theme.of(context).textTheme.bodySmall,
              ),
              const SizedBox(height: 18),
              if (snapshot.connectionState == ConnectionState.waiting)
                const LoadingView()
              else if (snapshot.hasError)
                ErrorView(
                  message: friendlyError(snapshot.error!),
                  onRetry: _retry,
                )
              else if (data == null || data.applications.isEmpty)
                const EmptyView(
                  icon: Icons.receipt_long_outlined,
                  title: 'هنوز درخواستی ثبت نکرده‌ای',
                  message: 'از تب خانه یک سرویس انتخاب کن، با کد معرف ثبت‌نام کن و مدرکت را بفرست.',
                )
              else ...[
                Padding(
                  padding: const EdgeInsets.only(bottom: 8, right: 4),
                  child: Text(
                    '${toFaDigits(data.applications.length)} درخواست',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ),
                for (var i = 0; i < data.applications.length; i++)
                  Padding(
                    padding: EdgeInsets.only(
                      bottom: i == data.applications.length - 1 ? 0 : 12,
                    ),
                    child: _ApplicationCard(
                      application: data.applications[i],
                      offer: data.offersById[data.applications[i].campaignId],
                      busy: _busyId == data.applications[i].id,
                      onAttach: () => _attachProof(data.applications[i]),
                    ),
                  ),
              ],
            ],
          ),
        );
      },
    );
  }
}

class _ApplicationCard extends StatelessWidget {
  const _ApplicationCard({
    required this.application,
    required this.offer,
    required this.busy,
    required this.onAttach,
  });

  final ApplicationInfo application;
  final ServiceOffer? offer;
  final bool busy;
  final VoidCallback onAttach;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final status = applicationStatusMeta(application.status);
    final canAttach =
        application.status == 'submitted' ||
        application.status == 'needs_correction';
    final note = application.reviewNote;
    final isNegative =
        application.status == 'rejected' ||
        application.status == 'needs_correction';

    return AppCard(
      key: Key('application_${application.id}'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      offer?.service.name ?? 'سرویس جایزک',
                      style: textTheme.titleLarge,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'ثبت‌شده در ${formatJalaliDate(application.createdAt, withTime: true)}',
                      style: textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              StatusBadge(meta: status),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              const Icon(
                Icons.card_giftcard_rounded,
                size: 18,
                color: AppColors.primaryDark,
              ),
              const SizedBox(width: 6),
              Text(
                offer == null
                    ? 'پاداش طبق کمپین'
                    : formatToman(offer!.campaign.userReward),
                style: textTheme.titleMedium?.copyWith(
                  fontSize: 13.5,
                  color: AppColors.primaryDark,
                ),
              ),
              if (offer != null) ...[
                const SizedBox(width: 10),
                Text(
                  'کد ${offer!.campaign.referralCode}',
                  style: textTheme.bodySmall,
                  textDirection: TextDirection.rtl,
                ),
              ],
            ],
          ),
          if (note != null && note.isNotEmpty) ...[
            const SizedBox(height: 12),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: isNegative ? AppColors.warnSoft : AppColors.infoSoft,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    application.status == 'rejected'
                        ? 'دلیل رد شدن:'
                        : application.status == 'needs_correction'
                        ? 'نیاز به اصلاح:'
                        : 'یادداشت بررسی:',
                    style: TextStyle(
                      fontFamily: 'Vazirmatn',
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      color: isNegative ? AppColors.warn : AppColors.info,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(note, style: textTheme.bodyMedium),
                ],
              ),
            ),
          ],
          if (application.status == 'needs_correction') ...[
            const SizedBox(height: 10),
            Text(
              'عکس جدید را مطابق راهنمای مدرک بفرست تا دوباره بررسی شود.',
              style: textTheme.bodySmall,
            ),
          ],
          if (canAttach) ...[
            const SizedBox(height: 12),
            Text(
              'هر درخواست می‌تواند تا ۳ عکس داشته باشد؛ هر عکس حداکثر ۳ مگابایت.',
              style: textTheme.bodySmall,
            ),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: SoftButton(
                key: Key('attachProof_${application.id}'),
                label: application.status == 'needs_correction'
                    ? 'اصلاح و ارسال مدرک جدید'
                    : 'افزودن عکس مدرک',
                icon: Icons.upload_file_rounded,
                loading: busy,
                onPressed: busy ? null : onAttach,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
