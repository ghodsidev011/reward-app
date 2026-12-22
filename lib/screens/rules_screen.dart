import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../config.dart';
import '../terms.dart';
import '../theme.dart';
import '../utils/format.dart';
import '../widgets/common.dart';

/// محتوای مشترک قوانین (صفحه قوانین و صفحه پذیرش اجباری قوانین).
class RulesContent extends StatelessWidget {
  const RulesContent({super.key});

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 4, 18, 28),
      children: [
        Text(
          'نسخه ${toFaDigits(kTermsVersion)} • آخرین به‌روزرسانی: $kTermsUpdatedFa',
          style: textTheme.bodySmall,
        ),
        const SizedBox(height: 12),
        for (var i = 0; i < kTermsSections.length; i++) ...[
          _RuleSection(section: kTermsSections[i]),
          const SizedBox(height: 12),
        ],
        const _SupportEmailCard(),
      ],
    );
  }
}

class RulesScreen extends StatelessWidget {
  const RulesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_forward_rounded),
          onPressed: () => Navigator.of(context).maybePop(),
        ),
        title: const Text('قوانین و حریم خصوصی'),
      ),
      body: const RulesContent(),
    );
  }
}

class _SupportEmailCard extends StatelessWidget {
  const _SupportEmailCard();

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

  Future<void> _copyEmail(BuildContext context) async {
    await Clipboard.setData(const ClipboardData(text: AppConfig.supportEmail));
    if (context.mounted) AppSnack.show(context, 'ایمیل پشتیبانی کپی شد.');
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: AppColors.primarySoft,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(
                  Icons.support_agent_rounded,
                  color: AppColors.primaryDark,
                  size: 20,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('پشتیبانی جایزک', style: textTheme.titleMedium),
                    Text(
                      'برای هر سوال یا پیگیری با این ایمیل در تماس باش.',
                      style: textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.fromLTRB(12, 8, 8, 8),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppColors.line),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.email_outlined,
                  size: 18,
                  color: AppColors.primaryDark,
                ),
                const SizedBox(width: 8),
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
                  key: const Key('copySupportEmailButton'),
                  tooltip: 'کپی ایمیل',
                  onPressed: () => _copyEmail(context),
                  icon: const Icon(Icons.copy_rounded, size: 17),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              key: const Key('rulesEmailButton'),
              onPressed: () => _openEmail(context),
              icon: const Icon(Icons.mail_outline_rounded, size: 18),
              label: const Text('ارسال ایمیل به پشتیبانی'),
            ),
          ),
        ],
      ),
    );
  }
}

class _RuleSection extends StatelessWidget {
  const _RuleSection({required this.section});

  final TermsSection section;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: AppColors.primarySoft,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  section.icon,
                  color: AppColors.primaryDark,
                  size: 20,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(child: Text(section.title, style: textTheme.titleMedium)),
            ],
          ),
          const SizedBox(height: 10),
          for (var i = 0; i < section.items.length; i++)
            Padding(
              padding: EdgeInsets.only(
                bottom: i == section.items.length - 1 ? 0 : 9,
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Padding(
                    padding: EdgeInsets.only(top: 8, left: 8),
                    child: Icon(
                      Icons.circle,
                      size: 5,
                      color: AppColors.primary,
                    ),
                  ),
                  Expanded(
                    child: Text(section.items[i], style: textTheme.bodyMedium),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
