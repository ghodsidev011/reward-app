import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../app.dart';
import '../config.dart';
import '../theme.dart';
import '../widgets/common.dart';

class SupportScreen extends StatelessWidget {
  const SupportScreen({super.key});

  static const _faqs = [
    (
      'چطور درخواست پاداش ثبت کنم؟',
      'از تب «خانه» سرویس موردنظر را انتخاب کن، کد معرف را کپی کن و در آن سرویس با کد معرف ثبت‌نام کن. '
          'سپس از صفحه سرویس، دکمه «ثبت درخواست و ارسال مدرک» را بزن، شرایط را تأیید کن و عکس مدرک را بفرست.',
    ),
    (
      'چه عکسی به‌عنوان مدرک قبول است؟',
      'عکس باید واضح باشد و نشان دهد که با کد معرف ما در سرویس ثبت‌نام کرده‌ای. فقط عکس JPG یا PNG تا ۳ مگابایت قبول است. '
          'کد ملی، شماره کارت، CVV2، رمزها و اطلاعات حساس دیگر را حتماً بپوشان.',
    ),
    (
      'چرا وضعیت درخواستم «نیاز به اصلاح» شده؟',
      'یعنی ادمین مدرک را بررسی کرده و چیزی نیاز به اصلاح دارد؛ دلیل آن پایین همان درخواست نوشته شده است. '
          'در تب «درخواست‌ها» دکمه «اصلاح و ارسال مدرک جدید» را بزن و عکس جدید را بفرست.',
    ),
    (
      'پاداش من چه زمانی قابل برداشت می‌شود؟',
      'بررسی هر درخواست دستی است. وقتی ادمین درخواست را تأیید و آماده پرداخت کند، مبلغ پاداش به موجودی قابل برداشت اضافه می‌شود '
          'و در تب «کیف پول» نمایش داده می‌شود.',
    ),
    (
      'برداشت چطور انجام می‌شود؟',
      'برداشت فقط وقتی فعال است که موجودی قابل برداشت به حداقل ۱۰۰٬۰۰۰ تومان برسد. نام و نام خانوادگی صاحب حساب و شماره کارت ۱۶ رقمی خودت را وارد کن و تیک تأیید را بزن؛ '
          'کل موجودی قابل برداشت به همان کارت واریز می‌شود. کارت باید به نام خودت باشد و پرداخت دستی است.',
    ),
    (
      'کد تأیید به دستم نرسید، چه کنم؟',
      'شماره موبایل و آنتن‌دهی را بررسی کن. هر ۶۰ ثانیه یک بار می‌توانی کد جدید بگیری. '
          'اگر باز هم پیامک نیامد، کمی بعد دوباره تلاش کن.',
    ),
  ];

  Future<void> _copyUserId(BuildContext context) async {
    final id = AppScope.of(context).repo.currentUser?.id;
    if (id == null) return;
    await Clipboard.setData(ClipboardData(text: id));
    if (context.mounted) AppSnack.show(context, 'شناسه کاربر کپی شد.');
  }

  Future<void> _openEmail(BuildContext context) async {
    final uri = Uri(scheme: 'mailto', path: AppConfig.supportEmail);
    try {
      final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
      if (!ok && context.mounted) {
        AppSnack.show(context, 'باز کردن برنامه ایمیل ممکن نشد.', error: true);
      }
    } catch (_) {
      if (context.mounted) {
        AppSnack.show(context, 'باز کردن برنامه ایمیل ممکن نشد.', error: true);
      }
    }
  }

  Future<void> _openSupport(BuildContext context) async {
    final uri = Uri.tryParse(AppConfig.supportUrl);
    if (uri == null || uri.toString().isEmpty) return;
    try {
      final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
      if (!ok && context.mounted) {
        AppSnack.show(context, 'باز کردن لینک پشتیبانی ممکن نشد.', error: true);
      }
    } catch (_) {
      if (context.mounted) {
        AppSnack.show(context, 'باز کردن لینک پشتیبانی ممکن نشد.', error: true);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final userId = AppScope.of(context).repo.currentUser?.id ?? '—';
    final hasSupportUrl = AppConfig.supportUrl.trim().isNotEmpty;
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_forward_rounded),
          onPressed: () => Navigator.of(context).maybePop(),
        ),
        title: const Text('پشتیبانی'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(18, 4, 18, 28),
        children: [
          AppCard(
            gradient: AppColors.softGradient,
            borderColor: AppColors.primary.withValues(alpha: 0.2),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 46,
                      height: 46,
                      decoration: BoxDecoration(
                        color: AppColors.surface,
                        borderRadius: BorderRadius.circular(15),
                      ),
                      child: const Icon(
                        Icons.support_agent_rounded,
                        color: AppColors.primaryDark,
                        size: 25,
                      ),
                    ),
                    const SizedBox(width: 11),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'چطور می‌توانیم کمکت کنیم؟',
                            style: textTheme.titleMedium,
                          ),
                          Text(
                            'اول سوالات پرتکرار را ببین؛ اگر جواب نبود، شناسه‌ات را برای پشتیبانی بفرست.',
                            style: textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.fromLTRB(12, 8, 8, 8),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: AppColors.line),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'شناسه کاربر شما',
                              style: textTheme.bodySmall?.copyWith(
                                fontSize: 11,
                              ),
                            ),
                            const SizedBox(height: 1),
                            Directionality(
                              textDirection: TextDirection.ltr,
                              child: SelectableText(
                                userId,
                                style: const TextStyle(
                                  fontFamily: 'Vazirmatn',
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.ink,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      TextButton.icon(
                        key: const Key('copyUserIdButton'),
                        onPressed: () => _copyUserId(context),
                        icon: const Icon(Icons.copy_rounded, size: 16),
                        label: const Text('کپی'),
                      ),
                    ],
                  ),
                ),
                if (hasSupportUrl) ...[
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      key: const Key('openSupportButton'),
                      onPressed: () => _openSupport(context),
                      icon: const Icon(Icons.open_in_new_rounded, size: 18),
                      label: const Text('ارتباط با پشتیبانی جایزک'),
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 18),
          const SectionTitle(title: 'سوالات پرتکرار'),
          AppCard(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            child: Column(
              children: [
                for (var i = 0; i < _faqs.length; i++) ...[
                  ExpansionTile(
                    key: Key('faq_$i'),
                    tilePadding: const EdgeInsets.symmetric(horizontal: 10),
                    childrenPadding: const EdgeInsets.fromLTRB(12, 0, 12, 14),
                    iconColor: AppColors.primaryDark,
                    collapsedIconColor: AppColors.muted,
                    shape: const Border(),
                    collapsedShape: const Border(),
                    title: Text(
                      _faqs[i].$1,
                      style: textTheme.titleMedium?.copyWith(fontSize: 13.5),
                    ),
                    children: [
                      Align(
                        alignment: Alignment.centerRight,
                        child: Text(_faqs[i].$2, style: textTheme.bodyMedium),
                      ),
                    ],
                  ),
                  if (i != _faqs.length - 1)
                    const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 10),
                      child: Divider(height: 1),
                    ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 14),
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    const Icon(
                      Icons.email_outlined,
                      color: AppColors.primaryDark,
                      size: 20,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'ارتباط با پشتیبانی',
                        style: textTheme.titleMedium,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  'ایمیل بزن و شناسه کاربرت را هم بنویس تا سریع‌تر بررسی شود.',
                  style: textTheme.bodySmall,
                ),
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.fromLTRB(12, 6, 6, 6),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: AppColors.line),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Directionality(
                          textDirection: TextDirection.ltr,
                          child: SelectableText(
                            AppConfig.supportEmail,
                            key: const Key('supportEmailText'),
                            style: const TextStyle(
                              fontFamily: 'Vazirmatn',
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                              color: AppColors.ink,
                            ),
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: 'کپی ایمیل',
                        onPressed: () async {
                          await Clipboard.setData(
                            const ClipboardData(text: AppConfig.supportEmail),
                          );
                          if (context.mounted) {
                            AppSnack.show(context, 'ایمیل پشتیبانی کپی شد.');
                          }
                        },
                        icon: const Icon(Icons.copy_rounded, size: 17),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  key: const Key('emailSupportButton'),
                  onPressed: () => _openEmail(context),
                  icon: const Icon(Icons.mail_outline_rounded, size: 18),
                  label: const Text('ارسال ایمیل به پشتیبانی'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
