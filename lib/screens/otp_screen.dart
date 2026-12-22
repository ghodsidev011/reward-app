import 'dart:async';

import 'package:flutter/material.dart';

import '../app.dart';
import '../config.dart';
import '../theme.dart';
import '../utils/format.dart';
import '../utils/input_formatters.dart';
import '../widgets/common.dart';

class OtpScreen extends StatefulWidget {
  const OtpScreen({super.key, required this.phoneE164, this.username = ''});

  final String phoneE164;

  /// نام کاربری اختیاری که کاربر در صفحهٔ ورود وارد کرده است.
  final String username;

  @override
  State<OtpScreen> createState() => _OtpScreenState();
}

class _OtpScreenState extends State<OtpScreen> {
  final _codeCtrl = TextEditingController();
  late final TextEditingController _usernameCtrl;
  Timer? _timer;
  int _secondsLeft = AppConfig.resendSeconds;
  bool _verifying = false;
  bool _resending = false;
  bool _needsUsername = false;
  bool _savingUsername = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _usernameCtrl = TextEditingController(text: widget.username.trim());
    _startTimer();
  }

  void _startTimer() {
    _timer?.cancel();
    _secondsLeft = AppConfig.resendSeconds;
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (_secondsLeft <= 1) {
        timer.cancel();
        setState(() => _secondsLeft = 0);
      } else {
        setState(() => _secondsLeft--);
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _codeCtrl.dispose();
    _usernameCtrl.dispose();
    super.dispose();
  }

  Future<void> _verify() async {
    FocusScope.of(context).unfocus();
    final code = digitsOnly(_codeCtrl.text);
    if (code.length != AppConfig.otpLength) {
      setState(() => _error = 'کد ۶ رقمی را کامل وارد کنید.');
      return;
    }
    setState(() {
      _verifying = true;
      _error = null;
    });
    try {
      await AppScope.of(context).repo
          .verifyOtp(phoneE164: widget.phoneE164, code: code);
      if (!mounted) return;
      final username = _usernameCtrl.text.trim();
      if (username.isEmpty) {
        Navigator.of(context).popUntil((route) => route.isFirst);
        return;
      }
      try {
        await AppScope.of(context).repo.updateUsername(username);
        if (!mounted) return;
        Navigator.of(context).popUntil((route) => route.isFirst);
      } catch (e) {
        if (!mounted) return;
        setState(() {
          _needsUsername = true;
          _error = friendlyError(e);
        });
      }
    } catch (e) {
      if (mounted) setState(() => _error = friendlyError(e));
    } finally {
      if (mounted) setState(() => _verifying = false);
    }
  }

  Future<void> _saveUsername() async {
    final username = _usernameCtrl.text.trim();
    if (username.isEmpty) {
      setState(
        () => _error = 'نام کاربری را وارد کن یا «ادامه بدون نام کاربری» را بزن.',
      );
      return;
    }
    final localError = validateUsername(username);
    if (localError != null) {
      setState(() => _error = localError);
      return;
    }
    setState(() {
      _savingUsername = true;
      _error = null;
    });
    try {
      await AppScope.of(context).repo.updateUsername(username);
      if (!mounted) return;
      Navigator.of(context).popUntil((route) => route.isFirst);
    } catch (e) {
      if (mounted) setState(() => _error = friendlyError(e));
    } finally {
      if (mounted) setState(() => _savingUsername = false);
    }
  }

  void _continueWithoutUsername() {
    Navigator.of(context).popUntil((route) => route.isFirst);
  }

  Future<void> _resend() async {
    if (_secondsLeft > 0 || _resending) return;
    setState(() {
      _resending = true;
      _error = null;
    });
    try {
      await AppScope.of(context).repo.sendOtp(widget.phoneE164);
      if (!mounted) return;
      _codeCtrl.clear();
      _startTimer();
      AppSnack.show(context, 'کد تأیید جدید پیامک شد.');
      setState(() {});
    } catch (e) {
      if (mounted) setState(() => _error = friendlyError(e));
    } finally {
      if (mounted) setState(() => _resending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final canResend = _secondsLeft == 0 && !_resending;
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_forward_rounded),
          onPressed: () => Navigator.of(context).maybePop(),
        ),
        title: const Text('تأیید شماره موبایل'),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(22, 12, 22, 24),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  AppCard(
                    padding: const EdgeInsets.all(22),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Container(
                          width: 64,
                          height: 64,
                          alignment: Alignment.center,
                          decoration: const BoxDecoration(
                            color: AppColors.primarySoft,
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.mark_email_read_outlined,
                            size: 30,
                            color: AppColors.primaryDark,
                          ),
                        ),
                        const SizedBox(height: 16),
                        Text(
                          'کد تأیید را وارد کن',
                          textAlign: TextAlign.center,
                          style: textTheme.headlineSmall,
                        ),
                        const SizedBox(height: 6),
                        Text.rich(
                          TextSpan(
                            style: textTheme.bodyMedium?.copyWith(
                              color: AppColors.muted,
                            ),
                            children: [
                              const TextSpan(text: 'کد ۶ رقمی به شماره '),
                              TextSpan(
                                text: formatIranPhoneFa(widget.phoneE164),
                                style: const TextStyle(
                                  color: AppColors.ink,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const TextSpan(text: ' پیامک شد.'),
                            ],
                          ),
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 22),
                        TextField(
                          key: const Key('otpField'),
                          controller: _codeCtrl,
                          autofocus: true,
                          keyboardType: TextInputType.number,
                          textDirection: TextDirection.ltr,
                          textAlign: TextAlign.center,
                          inputFormatters: const [
                            DigitsInputFormatter(
                              maxLength: AppConfig.otpLength,
                            ),
                          ],
                          style: const TextStyle(
                            fontFamily: 'Vazirmatn',
                            fontSize: 28,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 12,
                            color: AppColors.ink,
                          ),
                          decoration: InputDecoration(
                            hintText: '------',
                            hintStyle: TextStyle(
                              fontFamily: 'Vazirmatn',
                              fontSize: 26,
                              letterSpacing: 12,
                              color: AppColors.muted.withValues(alpha: 0.45),
                            ),
                            errorText:
                                _error != null && _error!.contains('۶ رقمی')
                                ? _error
                                : null,
                          ),
                          onSubmitted: (_) =>
                              _verifying || _needsUsername ? null : _verify(),
                        ),
                        if (_error != null && !_error!.contains('۶ رقمی'))
                          Padding(
                            padding: const EdgeInsets.only(top: 12),
                            child: InfoBanner(
                              text: _error!,
                              icon: Icons.error_outline_rounded,
                              foreground: AppColors.danger,
                              background: AppColors.dangerSoft,
                            ),
                          ),
                        const SizedBox(height: 20),
                        if (_needsUsername) ...[
                          Text(
                            'نام کاربری را اصلاح کن',
                            style: textTheme.labelLarge?.copyWith(fontSize: 13.5),
                          ),
                          const SizedBox(height: 8),
                          TextField(
                            key: const Key('otpUsernameField'),
                            controller: _usernameCtrl,
                            enabled: !_savingUsername,
                            textDirection: TextDirection.ltr,
                            textAlign: TextAlign.left,
                            maxLength: 30,
                            autocorrect: false,
                            enableSuggestions: false,
                            decoration: const InputDecoration(
                              hintText: 'ehsan_gh',
                              counterText: '',
                            ),
                          ),
                          const SizedBox(height: 10),
                          PrimaryButton(
                            key: const Key('saveUsernameButton'),
                            label: 'ذخیره نام کاربری و ادامه',
                            icon: Icons.check_rounded,
                            loading: _savingUsername,
                            onPressed: _saveUsername,
                          ),
                          const SizedBox(height: 4),
                          Center(
                            child: TextButton(
                              key: const Key('skipUsernameButton'),
                              onPressed: _savingUsername
                                  ? null
                                  : _continueWithoutUsername,
                              child: const Text('ادامه بدون نام کاربری'),
                            ),
                          ),
                        ] else ...[
                          PrimaryButton(
                            key: const Key('verifyOtpButton'),
                            label: 'تأیید و ورود',
                            icon: Icons.login_rounded,
                            loading: _verifying,
                            onPressed: _verify,
                          ),
                          const SizedBox(height: 10),
                          Center(
                            child: canResend
                                ? TextButton(
                                    key: const Key('resendOtpButton'),
                                    onPressed: _resend,
                                    child: const Text('ارسال مجدد کد'),
                                  )
                                : Text(
                                    _resending
                                        ? 'در حال ارسال مجدد…'
                                        : 'ارسال مجدد کد تا ${toFaDigits('${_secondsLeft ~/ 60}:${(_secondsLeft % 60).toString().padLeft(2, '0')}')}',
                                    key: const Key('resendTimer'),
                                    style: textTheme.bodySmall?.copyWith(
                                      fontSize: 12.5,
                                    ),
                                  ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  InfoBanner(
                    text: 'کد تأیید را در اختیار کسی قرار ندهید. اگر شماره را اشتباه وارد کرده‌اید، به صفحه قبل برگردید و شماره درست را وارد کنید.',
                    icon: Icons.shield_outlined,
                    foreground: AppColors.muted,
                    background: const Color(0xFFF7EFE8),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
