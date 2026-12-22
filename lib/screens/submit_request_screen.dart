import 'package:flutter/material.dart';

import '../app.dart';
import '../config.dart';
import '../models.dart';
import '../services/proof_picker.dart';
import '../theme.dart';
import '../utils/format.dart';
import '../widgets/common.dart';

class SubmitRequestScreen extends StatefulWidget {
  const SubmitRequestScreen({super.key, required this.offer});

  final ServiceOffer offer;

  @override
  State<SubmitRequestScreen> createState() => _SubmitRequestScreenState();
}

/// وضعیت انتخاب و آپلود یک عکس مدرک.
class _ProofItem {
  _ProofItem({required this.proof});

  final PickedProof proof;
  bool uploading = false;
  bool done = false;
  double progress = 0;
  String? error;
}

class _SubmitRequestScreenState extends State<SubmitRequestScreen> {
  bool _referralAccepted = false;
  bool _conditionsAccepted = false;
  final List<_ProofItem> _proofs = [];
  bool _picking = false;
  bool _submitting = false;
  String? _error;

  bool get _canAddMore => _proofs.length < AppConfig.maxProofsPerRequest;

  Future<void> _pickProof() async {
    if (_picking || _submitting) return;
    if (!_canAddMore) {
      setState(
        () => _error =
            'حداکثر ۳ عکس برای هر درخواست مجاز است. برای عوض کردن عکس، اول یکی را حذف کن.',
      );
      return;
    }
    setState(() {
      _picking = true;
      _error = null;
    });
    try {
      final picked = await AppScope.of(context).picker.pick();
      if (!mounted) return;
      if (picked != null) {
        if (picked.bytes.length > AppConfig.maxUploadBytes) {
          setState(
            () => _error =
                'حجم عکس انتخاب‌شده بیشتر از ۳ مگابایت است. لطفاً عکس دیگری انتخاب کن.',
          );
          return;
        }
        setState(() {
          _proofs.add(_ProofItem(proof: picked));
          _error = null;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _error = friendlyError(e));
    } finally {
      if (mounted) setState(() => _picking = false);
    }
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    if (!_referralAccepted || !_conditionsAccepted) {
      setState(() => _error = 'لطفاً هر دو مورد تأیید را تیک بزنید.');
      return;
    }
    if (_proofs.isEmpty) {
      setState(() => _error = 'لطفاً حداقل یک عکس مدرک انتخاب کنید.');
      return;
    }
    setState(() {
      _submitting = true;
      _error = null;
      for (final item in _proofs) {
        item.uploading = false;
        item.done = false;
        item.progress = 0;
        item.error = null;
      }
    });
    final scope = AppScope.of(context);
    final items = List<_ProofItem>.of(_proofs);
    ApplicationInfo? created;
    final failedMessages = <String>[];
    try {
      created = await scope.repo.submitApplication(
        campaignId: widget.offer.campaign.id,
      );
      for (var i = 0; i < items.length; i++) {
        final item = items[i];
        if (mounted) {
          setState(() {
            item.uploading = true;
            item.progress = 0.02;
            item.error = null;
          });
        }
        try {
          await scope.repo.attachDocument(
            applicationId: created.id,
            bytes: item.proof.bytes,
            mime: item.proof.mime,
            extension: item.proof.extension,
            onProgress: (value) {
              if (!mounted) return;
              setState(() {
                item.progress = value.clamp(0.0, 1.0).toDouble();
              });
            },
          );
          if (mounted) {
            setState(() {
              item.uploading = false;
              item.done = true;
              item.progress = 1;
              item.error = null;
            });
          }
        } catch (e) {
          final message = friendlyError(e);
          failedMessages.add('عکس ${toFaDigits(i + 1)}: $message');
          if (mounted) {
            setState(() {
              item.uploading = false;
              item.done = false;
              item.progress = 0;
              item.error = message;
            });
          }
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = friendlyError(e);
          _submitting = false;
          for (final item in _proofs) {
            item.uploading = false;
          }
        });
      }
      return;
    }

    if (!mounted) return;
    // پیش از نمایش دیالوگ، حالت ارسال را تمام می‌کنیم تا نشانگر دکمه متوقف شود.
    setState(() => _submitting = false);
    final uploadedCount = items.length - failedMessages.length;
    if (failedMessages.isNotEmpty) {
      await showDialog<void>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: Text(
            uploadedCount > 0
                ? 'درخواست ثبت شد؛ بعضی عکس‌ها آپلود نشد'
                : 'درخواست ثبت شد؛ عکس‌ها آپلود نشد',
          ),
          content: Text(
            'درخواست شما با موفقیت ثبت شد و ${toFaDigits(uploadedCount)} عکس از ${toFaDigits(items.length)} عکس آپلود شد.\n'
            '${failedMessages.join('\n')}\n\n'
            'از صفحه «درخواست‌ها» دکمه «افزودن یا تغییر مدرک» را بزنید و عکس‌های باقی‌مانده را دوباره آپلود کنید.',
          ),
          actions: [
            TextButton(
              key: const Key('partialErrorOkButton'),
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('متوجه شدم'),
            ),
          ],
        ),
      );
    }
    if (!mounted) return;
    scope.tabIndex.value = 1;
    Navigator.of(context).popUntil((route) => route.isFirst);
    scope.messengerKey.currentState?.showSnackBar(
      SnackBar(
        backgroundColor: failedMessages.isEmpty ? AppColors.ink : AppColors.warn,
        content: Text(
          failedMessages.isEmpty
              ? 'درخواستت ثبت شد و برای بررسی فرستاده شد.'
              : 'درخواست ثبت شد؛ لطفاً از صفحه درخواست‌ها عکس‌های ناموفق را دوباره آپلود کن.',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final offer = widget.offer;

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_forward_rounded),
          onPressed: _submitting
              ? null
              : () => Navigator.of(context).maybePop(),
        ),
        title: const Text('ثبت درخواست'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(18, 6, 18, 28),
        children: [
          AppCard(
            color: AppColors.primarySoft.withValues(alpha: 0.55),
            borderColor: AppColors.primary.withValues(alpha: 0.18),
            child: Row(
              children: [
                const LogoMark(size: 44, radius: 13),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(offer.service.name, style: textTheme.titleMedium),
                      Text(
                        'کد معرف: ${offer.campaign.referralCode}',
                        style: textTheme.bodySmall?.copyWith(
                          color: AppColors.primaryDark,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
                Text(
                  formatToman(offer.campaign.userReward),
                  style: const TextStyle(
                    fontFamily: 'Vazirmatn',
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                    color: AppColors.primaryDark,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          AppCard(
            padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
            child: Column(
              children: [
                _CheckRow(
                  key: const Key('acceptReferralCheck'),
                  value: _referralAccepted,
                  title:
                      'با کد معرف ${offer.campaign.referralCode} ثبت‌نام کرده‌ام',
                  subtitle:
                      'کد معرف باید هنگام ثبت‌نام در خود سرویس وارد شده باشد.',
                  onChanged: _submitting
                      ? null
                      : (v) => setState(() {
                          _referralAccepted = v;
                          _error = null;
                        }),
                ),
                const Divider(height: 1),
                _CheckRow(
                  key: const Key('acceptConditionsCheck'),
                  value: _conditionsAccepted,
                  title: 'شرایط سرویس را رعایت کرده‌ام',
                  subtitle: 'شرایط را در صفحه قبل خواندم و همه موارد آن را انجام داده‌ام.',
                  onChanged: _submitting
                      ? null
                      : (v) => setState(() {
                          _conditionsAccepted = v;
                          _error = null;
                        }),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          SectionTitle(
            title: 'عکس‌های مدرک (${toFaDigits(_proofs.length)} از ۳)',
            subtitle: 'حداکثر ۳ عکس • هر عکس حداکثر ۳ مگابایت • فقط JPG یا PNG',
          ),
          AppCard(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var i = 0; i < _proofs.length; i++) ...[
                  _ProofTile(
                    key: Key('proofTile_$i'),
                    index: i,
                    item: _proofs[i],
                    textTheme: textTheme,
                    onRemove: _submitting
                        ? null
                        : () => setState(() => _proofs.removeAt(i)),
                  ),
                  const SizedBox(height: 10),
                ],
                if (_canAddMore)
                  InkWell(
                    key: const Key('pickProofButton'),
                    onTap: _picking || _submitting ? null : _pickProof,
                    borderRadius: BorderRadius.circular(18),
                    child: Container(
                      width: double.infinity,
                      padding: EdgeInsets.symmetric(
                        vertical: _proofs.isEmpty ? 26 : 18,
                        horizontal: 16,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFFFAF5),
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(
                          color: AppColors.primary.withValues(alpha: 0.35),
                          width: 1.3,
                        ),
                      ),
                      child: Column(
                        children: [
                          Container(
                            width: _proofs.isEmpty ? 52 : 42,
                            height: _proofs.isEmpty ? 52 : 42,
                            decoration: const BoxDecoration(
                              color: AppColors.primarySoft,
                              shape: BoxShape.circle,
                            ),
                            child: _picking
                                ? Padding(
                                    padding: EdgeInsets.all(
                                      _proofs.isEmpty ? 15 : 11,
                                    ),
                                    child: const CircularProgressIndicator(
                                      strokeWidth: 2.4,
                                    ),
                                  )
                                : Icon(
                                    Icons.add_photo_alternate_outlined,
                                    color: AppColors.primaryDark,
                                    size: _proofs.isEmpty ? 26 : 21,
                                  ),
                          ),
                          const SizedBox(height: 10),
                          Text(
                            _picking
                                ? 'در حال باز کردن گالری…'
                                : (_proofs.isEmpty
                                      ? 'انتخاب عکس از گالری'
                                      : 'افزودن عکس دیگر (${toFaDigits(_proofs.length)} از ۳)'),
                            style: textTheme.titleMedium?.copyWith(
                              fontSize: 14,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            _proofs.isEmpty
                                ? 'عکس واضح بگیر و اطلاعات حساس را بپوشان.'
                                : 'می‌توانی تا ۳ عکس اضافه کنی؛ همه با هم برای بررسی فرستاده می‌شوند.',
                            textAlign: TextAlign.center,
                            style: textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                  )
                else
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Text(
                      'به حداکثر ۳ عکس رسیدی. برای عوض کردن، یکی را حذف کن.',
                      textAlign: TextAlign.center,
                      style: textTheme.bodySmall,
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          if (offer.campaign.proofInstructions != null)
            InfoBanner(
              text: offer.campaign.proofInstructions!,
              icon: Icons.lightbulb_outline_rounded,
              foreground: AppColors.warn,
              background: AppColors.warnSoft,
            ),
          const SizedBox(height: 12),
          const InfoBanner(
            text: 'بررسی درخواست دستی است. اگر مدرک ناخوانا باشد یا اطلاعات حساس پوشانده نشده باشد، ادمین برای شما «نیاز به اصلاح» ثبت می‌کند و می‌توانید عکس جدید بفرستید.',
          ),
          if (_error != null) ...[
            const SizedBox(height: 12),
            InfoBanner(
              text: _error!,
              icon: Icons.error_outline_rounded,
              foreground: AppColors.danger,
              background: AppColors.dangerSoft,
            ),
          ],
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
          child: PrimaryButton(
            key: const Key('submitRequestButton'),
            label: 'ارسال درخواست برای بررسی',
            icon: Icons.send_rounded,
            loading: _submitting,
            onPressed: _submit,
          ),
        ),
      ),
    );
  }
}

class _ProofTile extends StatelessWidget {
  const _ProofTile({
    super.key,
    required this.index,
    required this.item,
    required this.textTheme,
    required this.onRemove,
  });

  final int index;
  final _ProofItem item;
  final TextTheme textTheme;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) {
    final proof = item.proof;
    final percent = (item.progress.clamp(0.0, 1.0) * 100).round();
    Widget status;
    if (item.done) {
      status = Row(
        children: [
          const Icon(
            Icons.check_circle_rounded,
            size: 17,
            color: AppColors.success,
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              'آپلود شد',
              style: textTheme.bodySmall?.copyWith(
                color: AppColors.success,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      );
    } else if (item.error != null) {
      status = Text(
        'عکس ${toFaDigits(index + 1)}: ${item.error}',
        style: textTheme.bodySmall?.copyWith(
          color: AppColors.danger,
          fontWeight: FontWeight.w700,
        ),
      );
    } else if (item.uploading) {
      status = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'در حال آپلود عکس ${toFaDigits(index + 1)}…',
                  style: textTheme.bodySmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Text(
                '${toFaDigits(percent)}٪',
                style: textTheme.bodySmall?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(99),
            child: LinearProgressIndicator(
              value: item.progress > 0 ? item.progress : null,
              minHeight: 7,
            ),
          ),
        ],
      );
    } else {
      status = Text(
        'حجم فایل: ${formatFileSize(proof.bytes.length)}',
        style: textTheme.bodySmall,
      );
    }

    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: const Color(0xFFFFFAF5),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: Image.memory(
              proof.bytes,
              height: 140,
              width: double.infinity,
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) => Container(
                height: 120,
                color: AppColors.graySoft,
                alignment: Alignment.center,
                child: const Icon(
                  Icons.image_outlined,
                  size: 38,
                  color: AppColors.muted,
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: Text(
                  'عکس ${toFaDigits(index + 1)} • ${formatFileSize(proof.bytes.length)}',
                  style: textTheme.bodySmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              TextButton(
                key: Key('removeProofButton_$index'),
                onPressed: onRemove,
                child: const Text('حذف'),
              ),
            ],
          ),
          status,
        ],
      ),
    );
  }
}

class _CheckRow extends StatelessWidget {
  const _CheckRow({
    super.key,
    required this.value,
    required this.title,
    required this.subtitle,
    required this.onChanged,
  });

  final bool value;
  final String title;
  final String subtitle;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: onChanged == null ? null : () => onChanged!(!value),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 9),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Checkbox(
              value: value,
              onChanged: onChanged == null
                  ? null
                  : (v) => onChanged!(v ?? false),
              activeColor: AppColors.primary,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(5),
              ),
            ),
            const SizedBox(width: 4),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(
                      title,
                      style: Theme.of(context).textTheme.titleMedium
                          ?.copyWith(fontSize: 13.5),
                    ),
                  ),
                  Text(subtitle, style: Theme.of(context).textTheme.bodySmall),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
