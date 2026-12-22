import 'dart:async';

import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../config.dart';
import '../data/reward_repository.dart';
import '../models.dart';
import '../theme.dart';
import 'common.dart';

/// تنظیمات سرور (قفل اپ و حداقل نسخه) را در شروع اپ می‌خواند و صفحهٔ قفل یا
/// دیالوگ اجباری آپدیت را روی کل اپ نشان می‌دهد. با خطای شبکه، اپ مثل قبل
/// کار می‌کند و قفل یا آپدیت نادرست نشان داده نمی‌شود.
class RemoteConfigGate extends StatefulWidget {
  const RemoteConfigGate({super.key, required this.repo, required this.child});

  final RewardRepository repo;
  final Widget child;

  @override
  State<RemoteConfigGate> createState() => _RemoteConfigGateState();
}

class _RemoteConfigGateState extends State<RemoteConfigGate> {
  @override
  void initState() {
    super.initState();
    unawaited(_loadInitialConfig());
  }

  Future<void> _loadInitialConfig() async {
    try {
      await widget.repo.refreshRemoteConfig().timeout(
        const Duration(seconds: 8),
      );
    } catch (_) {
      // اگر سرور در دسترس نبود، اپ با تنظیمات پیش‌فرض (باز) کار می‌کند.
    }
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<RemoteConfig>(
      valueListenable: widget.repo.remoteConfig,
      builder: (context, config, _) {
        if (config.locked) {
          final message = (config.lockMessage ?? '').trim().isEmpty
              ? AppConfig.defaultLockMessage
              : config.lockMessage!.trim();
          return _LockScreen(message: message);
        }
        if (config.isUpdateRequired(AppConfig.appVersion)) {
          final message = (config.updateMessage ?? '').trim().isEmpty
              ? AppConfig.defaultUpdateMessage
              : config.updateMessage!.trim();
          return Stack(
            fit: StackFit.expand,
            children: [
              widget.child,
              _ForceUpdateOverlay(
                message: message,
                downloadUrl: config.downloadUrl,
              ),
            ],
          );
        }
        return widget.child;
      },
    );
  }
}

class _LockScreen extends StatelessWidget {
  const _LockScreen({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Scaffold(
      key: const Key('lockScreen'),
      backgroundColor: AppColors.bg,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(28),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const LogoMark(size: 68, radius: 20),
                const SizedBox(height: 26),
                Container(
                  width: 74,
                  height: 74,
                  decoration: const BoxDecoration(
                    color: AppColors.primarySoft,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.lock_rounded,
                    size: 34,
                    color: AppColors.primaryDark,
                  ),
                ),
                const SizedBox(height: 18),
                Text(
                  'اپ موقتاً قفل است',
                  key: const Key('lockTitle'),
                  textAlign: TextAlign.center,
                  style: textTheme.headlineSmall,
                ),
                const SizedBox(height: 10),
                Text(
                  message,
                  key: const Key('lockMessage'),
                  textAlign: TextAlign.center,
                  style: textTheme.bodyLarge,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ForceUpdateOverlay extends StatelessWidget {
  const _ForceUpdateOverlay({required this.message, this.downloadUrl});

  final String message;
  final String? downloadUrl;

  Future<void> _openDownload(BuildContext context) async {
    final raw = (downloadUrl ?? '').trim();
    final uri = Uri.tryParse(raw);
    if (uri == null || !(uri.scheme == 'http' || uri.scheme == 'https')) {
      if (context.mounted) {
        AppSnack.show(
          context,
          'لینک دانلود نسخهٔ جدید در دسترس نیست.',
          error: true,
        );
      }
      return;
    }
    try {
      final opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
      if (!opened && context.mounted) {
        AppSnack.show(context, 'باز کردن لینک دانلود ممکن نشد.', error: true);
      }
    } catch (_) {
      if (context.mounted) {
        AppSnack.show(context, 'باز کردن لینک دانلود ممکن نشد.', error: true);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Material(
      color: const Color(0x99000000),
      child: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Container(
              key: const Key('forceUpdateDialog'),
              width: double.infinity,
              constraints: const BoxConstraints(maxWidth: 420),
              padding: const EdgeInsets.all(22),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(24),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 66,
                    height: 66,
                    decoration: const BoxDecoration(
                      color: AppColors.primarySoft,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.system_update_rounded,
                      size: 31,
                      color: AppColors.primaryDark,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    'آپدیت اجباری',
                    key: const Key('updateTitle'),
                    textAlign: TextAlign.center,
                    style: textTheme.titleLarge,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    message,
                    key: const Key('updateMessage'),
                    textAlign: TextAlign.center,
                    style: textTheme.bodyMedium,
                  ),
                  const SizedBox(height: 18),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      key: const Key('downloadUpdateButton'),
                      onPressed: () => _openDownload(context),
                      icon: const Icon(Icons.download_rounded, size: 19),
                      label: const Text('دانلود نسخه جدید'),
                    ),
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
