import 'package:flutter/material.dart';

import '../app.dart';
import '../terms.dart';
import '../theme.dart';
import '../utils/format.dart';
import '../widgets/common.dart';
import 'rules_screen.dart';

/// صفحهٔ اجباری پذیرش قوانین؛ بعد از ورود با پیامک و پیش از صفحهٔ اصلی
/// نمایش داده می‌شود و تا زدن «می‌پذیرم» کاربر به بخش اصلی نمی‌رود.
class TermsAcceptScreen extends StatefulWidget {
  const TermsAcceptScreen({super.key, required this.onAccepted});

  final VoidCallback onAccepted;

  @override
  State<TermsAcceptScreen> createState() => _TermsAcceptScreenState();
}

class _TermsAcceptScreenState extends State<TermsAcceptScreen> {
  bool _saving = false;
  bool _ageConfirmed = false;
  String? _error;

  Future<void> _accept() async {
    if (_saving || !_ageConfirmed) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await AppScope.of(context).repo.acceptTerms(kTermsVersion);
      if (!mounted) return;
      widget.onAccepted();
    } catch (e) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = friendlyError(e);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Scaffold(
      key: const Key('termsAcceptScreen'),
      appBar: AppBar(
        automaticallyImplyLeading: false,
        title: const Text('قوانین و شرایط جایزک'),
      ),
      body: Column(
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(18, 12, 18, 12),
            color: AppColors.primarySoft.withValues(alpha: 0.6),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(
                  Icons.gavel_rounded,
                  size: 20,
                  color: AppColors.primaryDark,
                ),
                const SizedBox(width: 9),
                Expanded(
                  child: Text(
                    'قبل از استفاده از جایزک، لطفاً قوانین و شرایط زیر را کامل بخوان. برای ادامه باید آن‌ها را بپذیری.',
                    style: textTheme.bodySmall?.copyWith(
                      color: AppColors.primaryDark,
                      fontWeight: FontWeight.w600,
                      height: 1.7,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const Expanded(child: RulesContent()),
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
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (_error != null) ...[
                InfoBanner(
                  text: _error!,
                  icon: Icons.error_outline_rounded,
                  foreground: AppColors.danger,
                  background: AppColors.dangerSoft,
                ),
                const SizedBox(height: 10),
              ],
              Material(
                type: MaterialType.transparency,
                child: CheckboxListTile(
                  key: const Key('termsAgeCheck'),
                  value: _ageConfirmed,
                  onChanged: _saving
                      ? null
                      : (value) => setState(() {
                          _ageConfirmed = value ?? false;
                          _error = null;
                        }),
                  controlAffinity: ListTileControlAffinity.leading,
                  contentPadding: EdgeInsets.zero,
                  dense: true,
                  activeColor: AppColors.primary,
                  title: Text(
                    'تأیید می‌کنم حداقل ۱۸ سالمه و تمام مسئولیت استفاده با خودمه و قوانین را می‌پذیرم.',
                    style: textTheme.bodySmall?.copyWith(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: AppColors.ink,
                      height: 1.7,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              PrimaryButton(
                key: const Key('acceptTermsButton'),
                label: 'می‌پذیرم',
                icon: Icons.check_circle_outline_rounded,
                loading: _saving,
                onPressed: _saving || !_ageConfirmed ? null : _accept,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
