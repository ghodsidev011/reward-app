import 'package:flutter/material.dart';

import '../app.dart';
import '../theme.dart';
import '../utils/format.dart';
import '../utils/input_formatters.dart';
import '../widgets/common.dart';
import 'otp_screen.dart';
import 'rules_screen.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _phoneCtrl = TextEditingController();
  final _usernameCtrl = TextEditingController();
  bool _loading = false;
  String? _error;

  @override
  void dispose() {
    _phoneCtrl.dispose();
    _usernameCtrl.dispose();
    super.dispose();
  }

  Future<void> _sendOtp() async {
    FocusScope.of(context).unfocus();
    final phone = digitsOnly(_phoneCtrl.text);
    if (!isValidIranMobile(phone)) {
      setState(() => _error = 'شماره موبایل را به شکل ۰۹۱۲۳۴۵۶۷۸۹ وارد کنید.');
      return;
    }
    final username = _usernameCtrl.text.trim();
    final usernameError = validateUsername(username);
    if (usernameError != null) {
      setState(() => _error = usernameError);
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    final e164 = toE164Iran(phone);
    try {
      await AppScope.of(context).repo.sendOtp(e164);
      if (!mounted) return;
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => OtpScreen(phoneE164: e164, username: username),
        ),
      );
    } catch (e) {
      if (mounted) setState(() => _error = friendlyError(e));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(gradient: AppColors.softGradient),
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(22, 28, 22, 22),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 440),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Center(child: LogoMark(size: 104)),
                    const SizedBox(height: 18),
                    Text(
                      'جایزک',
                      textAlign: TextAlign.center,
                      style: textTheme.displaySmall?.copyWith(fontSize: 32),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'ثبت‌نام کن، مدرک بفرست، پاداش نقدی بگیر',
                      textAlign: TextAlign.center,
                      style: textTheme.bodyMedium?.copyWith(
                        color: AppColors.muted,
                      ),
                    ),
                    const SizedBox(height: 26),
                    AppCard(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text('ورود یا ثبت‌نام', style: textTheme.titleMedium),
                          const SizedBox(height: 4),
                          Text(
                            'شماره موبایلت را وارد کن تا کد تأیید برایت پیامک شود.',
                            style: textTheme.bodySmall,
                          ),
                          const SizedBox(height: 18),
                          Text(
                            'شماره موبایل',
                            style: textTheme.labelLarge?.copyWith(
                              fontSize: 13.5,
                            ),
                          ),
                          const SizedBox(height: 8),
                          TextField(
                            key: const Key('phoneField'),
                            controller: _phoneCtrl,
                            keyboardType: TextInputType.phone,
                            textDirection: TextDirection.ltr,
                            textAlign: TextAlign.left,
                            inputFormatters: const [
                              DigitsInputFormatter(maxLength: 11),
                            ],
                            decoration: InputDecoration(
                              hintText: '09123456789',
                              prefixIcon: const Padding(
                                padding: EdgeInsets.only(right: 14, left: 8),
                                child: Icon(
                                  Icons.phone_iphone_rounded,
                                  color: AppColors.primaryDark,
                                  size: 21,
                                ),
                              ),
                              prefixIconConstraints: const BoxConstraints(
                                minWidth: 48,
                              ),
                              errorText:
                                  _error != null && _error!.contains('موبایل')
                                  ? _error
                                  : null,
                            ),
                            onSubmitted: (_) => _loading ? null : _sendOtp(),
                          ),
                          const SizedBox(height: 14),
                          Text(
                            'نام کاربری (اختیاری)',
                            style: textTheme.labelLarge?.copyWith(
                              fontSize: 13.5,
                            ),
                          ),
                          const SizedBox(height: 8),
                          TextField(
                            key: const Key('loginUsernameField'),
                            controller: _usernameCtrl,
                            textDirection: TextDirection.ltr,
                            textAlign: TextAlign.left,
                            maxLength: 30,
                            autocorrect: false,
                            enableSuggestions: false,
                            decoration: const InputDecoration(
                              hintText: 'ehsan_gh',
                              counterText: '',
                              helperText:
                                  'اختیاری؛ فقط حروف انگلیسی، عدد و _ (۳ تا ۳۰ کاراکتر)',
                            ),
                            onSubmitted: (_) => _loading ? null : _sendOtp(),
                          ),
                          if (_error != null && !_error!.contains('موبایل'))
                            Padding(
                              padding: const EdgeInsets.only(top: 10),
                              child: InfoBanner(
                                text: _error!,
                                icon: Icons.error_outline_rounded,
                                foreground: AppColors.danger,
                                background: AppColors.dangerSoft,
                              ),
                            ),
                          const SizedBox(height: 18),
                          PrimaryButton(
                            key: const Key('sendOtpButton'),
                            label: 'دریافت کد تأیید',
                            icon: Icons.sms_outlined,
                            loading: _loading,
                            onPressed: _sendOtp,
                          ),
                          const SizedBox(height: 12),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const Icon(
                                Icons.lock_outline_rounded,
                                size: 15,
                                color: AppColors.muted,
                              ),
                              const SizedBox(width: 6),
                              Flexible(
                                child: Text(
                                  'ورود امن فقط با شماره موبایل؛ بدون رمز عبور.',
                                  style: textTheme.bodySmall?.copyWith(
                                    fontSize: 11.5,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 18),
                    Wrap(
                      alignment: WrapAlignment.center,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text('با ورود، ', style: textTheme.bodySmall),
                        GestureDetector(
                          key: const Key('loginRulesLink'),
                          onTap: () => Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) => const RulesScreen(),
                            ),
                          ),
                          child: Text(
                            'قوانین و حریم خصوصی',
                            style: textTheme.bodySmall?.copyWith(
                              color: AppColors.primaryDark,
                              fontWeight: FontWeight.w700,
                              decoration: TextDecoration.underline,
                              decorationColor: AppColors.primaryDark,
                            ),
                          ),
                        ),
                        Text(' را می‌پذیری.', style: textTheme.bodySmall),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(
                          Icons.verified_user_outlined,
                          size: 15,
                          color: AppColors.success,
                        ),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            'بررسی مدارک به‌صورت دستی و توسط تیم جایزک',
                            style: textTheme.bodySmall,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
