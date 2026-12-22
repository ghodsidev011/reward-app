import 'package:flutter/material.dart';

import '../app.dart';
import '../config.dart';
import '../models.dart';
import '../theme.dart';
import '../utils/format.dart';
import '../widgets/common.dart';
import 'rules_screen.dart';
import 'support_screen.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  late Future<ProfileInfo?> _profileFuture;
  bool _started = false;
  bool _loggingOut = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    _profileFuture = AppScope.of(context).repo.fetchProfile();
  }

  Future<void> _editName(String? currentName) async {
    final saved = await showDialog<bool>(
      context: context,
      builder: (_) => _EditNameDialog(initialName: currentName ?? ''),
    );
    if (saved == true && mounted) {
      AppSnack.show(context, 'نام با موفقیت ذخیره شد.');
      final future = AppScope.of(context).repo.fetchProfile();
      setState(() {
        _profileFuture = future;
      });
    }
  }

  Future<void> _editUsername(String? currentUsername) async {
    final saved = await showDialog<bool>(
      context: context,
      builder: (_) =>
          _EditUsernameDialog(initialUsername: currentUsername ?? ''),
    );
    if (saved == true && mounted) {
      AppSnack.show(context, 'نام کاربری ذخیره شد.');
      final future = AppScope.of(context).repo.fetchProfile();
      setState(() {
        _profileFuture = future;
      });
    }
  }

  Future<void> _logout() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('خروج از حساب'),
        content: const Text(
          'از حساب کاربری‌ات خارج می‌شوی. برای ورود دوباره به کد پیامکی نیاز داری.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('انصراف'),
          ),
          ElevatedButton(
            key: const Key('confirmLogoutButton'),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.danger,
              minimumSize: const Size(100, 46),
              padding: const EdgeInsets.symmetric(horizontal: 18),
            ),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('خروج'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() => _loggingOut = true);
    try {
      final scope = AppScope.of(context);
      await scope.repo.signOut();
      if (!mounted) return;
      Navigator.of(context).popUntil((route) => route.isFirst);
    } catch (e) {
      if (mounted) {
        setState(() => _loggingOut = false);
        AppSnack.show(context, friendlyError(e), error: true);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final scope = AppScope.of(context);
    final user = scope.repo.currentUser;
    final textTheme = Theme.of(context).textTheme;
    return FutureBuilder<ProfileInfo?>(
      future: _profileFuture,
      builder: (context, snapshot) {
        final name = snapshot.data?.fullName;
        final username = snapshot.data?.username;
        final displayName = (name == null || name.isEmpty) ? 'کاربر' : name;
        return ListView(
          padding: const EdgeInsets.fromLTRB(18, 14, 18, 28),
          children: [
            Text('پروفایل', style: textTheme.headlineSmall),
            const SizedBox(height: 3),
            Text('اطلاعات حساب و تنظیمات جایزک', style: textTheme.bodySmall),
            const SizedBox(height: 18),
            AppCard(
              child: Row(
                children: [
                  Container(
                    width: 62,
                    height: 62,
                    alignment: Alignment.center,
                    decoration: const BoxDecoration(
                      gradient: AppColors.brandGradient,
                      shape: BoxShape.circle,
                    ),
                    child: Text(
                      displayName.trim().isEmpty
                          ? 'ج'
                          : displayName.trim().characters.first,
                      style: const TextStyle(
                        fontFamily: 'Vazirmatn',
                        fontSize: 26,
                        fontWeight: FontWeight.w900,
                        color: Colors.white,
                      ),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(displayName, style: textTheme.titleLarge),
                        const SizedBox(height: 2),
                        Row(
                          children: [
                            const Icon(
                              Icons.phone_iphone_rounded,
                              size: 15,
                              color: AppColors.muted,
                            ),
                            const SizedBox(width: 5),
                            Directionality(
                              textDirection: TextDirection.ltr,
                              child: Text(
                                formatIranPhoneFa(user?.phone).isEmpty
                                    ? '—'
                                    : formatIranPhoneFa(user?.phone),
                                style: textTheme.bodyMedium?.copyWith(
                                  color: AppColors.muted,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 2),
                        Row(
                          children: [
                            const Icon(
                              Icons.alternate_email_rounded,
                              size: 14,
                              color: AppColors.muted,
                            ),
                            const SizedBox(width: 5),
                            Expanded(
                              child: Text(
                                (username == null || username.isEmpty)
                                    ? 'نام کاربری ثبت نشده'
                                    : '@$username',
                                key: const Key('profileUsernameText'),
                                style: textTheme.bodySmall?.copyWith(
                                  color: AppColors.muted,
                                  fontWeight: FontWeight.w600,
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            TextButton(
                              key: const Key('editUsernameButton'),
                              onPressed:
                                  snapshot.connectionState ==
                                      ConnectionState.waiting
                                  ? null
                                  : () => _editUsername(username),
                              style: TextButton.styleFrom(
                                minimumSize: const Size(0, 30),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                ),
                                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              ),
                              child: const Text('ویرایش'),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    key: const Key('editNameButton'),
                    tooltip: 'ویرایش نام',
                    onPressed:
                        snapshot.connectionState == ConnectionState.waiting
                        ? null
                        : () => _editName(name),
                    style: IconButton.styleFrom(
                      backgroundColor: AppColors.primarySoft,
                      foregroundColor: AppColors.primaryDark,
                    ),
                    icon: const Icon(Icons.edit_rounded, size: 19),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            AppCard(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
              child: Column(
                children: [
                  _MenuTile(
                    key: const Key('supportMenu'),
                    icon: Icons.support_agent_rounded,
                    title: 'پشتیبانی و سوالات پرتکرار',
                    subtitle: 'راهنمای ثبت درخواست، مدرک و برداشت',
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const SupportScreen(),
                      ),
                    ),
                  ),
                  const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 10),
                    child: Divider(height: 1),
                  ),
                  _MenuTile(
                    key: const Key('rulesMenu'),
                    icon: Icons.privacy_tip_outlined,
                    title: 'قوانین و حریم خصوصی',
                    subtitle: 'شرایط استفاده و نحوه نگهداری اطلاعات',
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const RulesScreen(),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            AppCard(
              padding: const EdgeInsets.all(16),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(
                    Icons.fingerprint_rounded,
                    color: AppColors.muted,
                    size: 20,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('شناسه کاربر', style: textTheme.bodySmall),
                        const SizedBox(height: 2),
                        Directionality(
                          textDirection: TextDirection.ltr,
                          child: SelectableText(
                            user?.id ?? '—',
                            style: textTheme.bodySmall?.copyWith(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                              color: AppColors.ink,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            OutlinedButton.icon(
              key: const Key('logoutButton'),
              onPressed: _loggingOut ? null : _logout,
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.danger,
                side: const BorderSide(color: AppColors.dangerSoft, width: 1.4),
                backgroundColor: AppColors.dangerSoft.withValues(alpha: 0.35),
              ),
              icon: _loggingOut
                  ? const SizedBox(
                      width: 17,
                      height: 17,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.logout_rounded, size: 19),
              label: const Text('خروج از حساب'),
            ),
            const SizedBox(height: 14),
            Center(
              child: Text(
                'جایزک • نسخه ${toFaDigits(AppConfig.appVersion)}',
                style: textTheme.bodySmall,
              ),
            ),
          ],
        );
      },
    );
  }
}

/// دیالوگ ویرایش نام کاربری؛ خطای تکراری بودن از سرور نمایش داده می‌شود.
class _EditUsernameDialog extends StatefulWidget {
  const _EditUsernameDialog({required this.initialUsername});

  final String initialUsername;

  @override
  State<_EditUsernameDialog> createState() => _EditUsernameDialogState();
}

class _EditUsernameDialogState extends State<_EditUsernameDialog> {
  late final TextEditingController _controller;
  final _formKey = GlobalKey<FormState>();
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialUsername);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await AppScope.of(context).repo.updateUsername(_controller.text.trim());
      if (mounted) Navigator.of(context).pop(true);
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
    return AlertDialog(
      title: const Text('ویرایش نام کاربری'),
      content: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextFormField(
              key: const Key('usernameField'),
              controller: _controller,
              enabled: !_saving,
              textDirection: TextDirection.ltr,
              textAlign: TextAlign.left,
              maxLength: 30,
              autocorrect: false,
              enableSuggestions: false,
              textInputAction: TextInputAction.done,
              decoration: const InputDecoration(
                labelText: 'نام کاربری',
                hintText: 'ehsan_gh',
                counterText: '',
                helperText: 'خالی بگذاری یعنی بدون نام کاربری',
              ),
              validator: (value) => validateUsername(value ?? ''),
              onFieldSubmitted: (_) => _saving ? null : _save(),
            ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: Text(
                  _error!,
                  style: const TextStyle(
                    fontFamily: 'Vazirmatn',
                    fontSize: 12,
                    color: AppColors.danger,
                  ),
                ),
              ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.of(context).pop(false),
          child: const Text('انصراف'),
        ),
        ElevatedButton(
          key: const Key('saveProfileUsernameButton'),
          style: ElevatedButton.styleFrom(
            minimumSize: const Size(100, 46),
            padding: const EdgeInsets.symmetric(horizontal: 18),
          ),
          onPressed: _saving ? null : _save,
          child: _saving
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                  ),
                )
              : const Text('ذخیره'),
        ),
      ],
    );
  }
}

/// دیالوگ ویرایش نام؛ کنترلر متن را خودش مدیریت و پس از بسته شدن کامل آزاد می‌کند.
class _EditNameDialog extends StatefulWidget {
  const _EditNameDialog({required this.initialName});

  final String initialName;

  @override
  State<_EditNameDialog> createState() => _EditNameDialogState();
}

class _EditNameDialogState extends State<_EditNameDialog> {
  late final TextEditingController _controller;
  final _formKey = GlobalKey<FormState>();
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialName);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await AppScope.of(context).repo.updateFullName(_controller.text.trim());
      if (mounted) Navigator.of(context).pop(true);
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
    return AlertDialog(
      title: const Text('ویرایش نام'),
      content: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextFormField(
              key: const Key('nameField'),
              controller: _controller,
              enabled: !_saving,
              textInputAction: TextInputAction.done,
              maxLength: 60,
              decoration: const InputDecoration(
                labelText: 'نام و نام خانوادگی',
                hintText: 'مثلاً احسان محمدی',
                counterText: '',
              ),
              validator: (value) {
                if (value == null || value.trim().isEmpty) {
                  return 'نام را وارد کنید.';
                }
                return null;
              },
              onFieldSubmitted: (_) => _saving ? null : _save(),
            ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: Text(
                  _error!,
                  style: const TextStyle(
                    fontFamily: 'Vazirmatn',
                    fontSize: 12,
                    color: AppColors.danger,
                  ),
                ),
              ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.of(context).pop(false),
          child: const Text('انصراف'),
        ),
        ElevatedButton(
          key: const Key('saveNameButton'),
          style: ElevatedButton.styleFrom(
            minimumSize: const Size(100, 46),
            padding: const EdgeInsets.symmetric(horizontal: 18),
          ),
          onPressed: _saving ? null : _save,
          child: _saving
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                  ),
                )
              : const Text('ذخیره'),
        ),
      ],
    );
  }
}

class _MenuTile extends StatelessWidget {
  const _MenuTile({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 11),
        child: Row(
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: AppColors.primarySoft,
                borderRadius: BorderRadius.circular(13),
              ),
              child: Icon(icon, color: AppColors.primaryDark, size: 21),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: textTheme.titleMedium?.copyWith(fontSize: 14),
                  ),
                  Text(subtitle, style: textTheme.bodySmall),
                ],
              ),
            ),
            const Icon(
              Icons.arrow_back_rounded,
              size: 19,
              color: AppColors.muted,
            ),
          ],
        ),
      ),
    );
  }
}
