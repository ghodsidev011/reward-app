import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'data/reward_repository.dart';
import 'models.dart';
import 'screens/login_screen.dart';
import 'screens/main_scaffold.dart';
import 'screens/terms_screen.dart';
import 'services/proof_picker.dart';
import 'terms.dart';
import 'theme.dart';
import 'utils/format.dart';
import 'widgets/common.dart';
import 'widgets/remote_config_gate.dart';

/// دسترسی صفحات به مخزن داده، انتخابگر عکس، تب فعال و پیام‌رسان سراسری.
class AppScope extends InheritedWidget {
  const AppScope({
    super.key,
    required this.repo,
    required this.picker,
    required this.tabIndex,
    required this.messengerKey,
    required super.child,
  });

  final RewardRepository repo;
  final ProofPicker picker;
  final ValueNotifier<int> tabIndex;
  final GlobalKey<ScaffoldMessengerState> messengerKey;

  static AppScope of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<AppScope>();
    assert(scope != null, 'AppScope در درخت ویجت‌ها پیدا نشد.');
    return scope!;
  }

  @override
  bool updateShouldNotify(AppScope oldWidget) {
    return oldWidget.repo != repo ||
        oldWidget.picker != picker ||
        oldWidget.tabIndex != tabIndex;
  }
}

class JaizekApp extends StatefulWidget {
  const JaizekApp({super.key, required this.repository, required this.picker});

  final RewardRepository repository;
  final ProofPicker picker;

  @override
  State<JaizekApp> createState() => _JaizekAppState();
}

class _JaizekAppState extends State<JaizekApp> {
  final _tabIndex = ValueNotifier<int>(0);
  final _messengerKey = GlobalKey<ScaffoldMessengerState>();

  @override
  void dispose() {
    _tabIndex.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AppScope(
      repo: widget.repository,
      picker: widget.picker,
      tabIndex: _tabIndex,
      messengerKey: _messengerKey,
      child: MaterialApp(
        title: 'جایزک',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light(),
        scaffoldMessengerKey: _messengerKey,
        locale: const Locale('fa', 'IR'),
        supportedLocales: const [Locale('fa', 'IR'), Locale('en', 'US')],
        localizationsDelegates: const [
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        builder: (context, child) {
          return Directionality(
            textDirection: TextDirection.rtl,
            child: RemoteConfigGate(
              repo: widget.repository,
              child: child ?? const SizedBox.shrink(),
            ),
          );
        },
        home: const AuthGate(),
      ),
    );
  }
}

/// بر اساس نشست Supabase تصمیم می‌گیرد صفحه ورود یا بخش اصلی را نشان دهد.
class AuthGate extends StatefulWidget {
  const AuthGate({super.key});

  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> {
  AppUser? _user;
  StreamSubscription<AppUser?>? _subscription;
  bool _initialized = false;
  Future<ProfileInfo?>? _profileFuture;

  void _startProfileLoad(AppUser? user) {
    _profileFuture = user == null
        ? null
        : AppScope.of(context).repo.fetchProfile();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_initialized) return;
    _initialized = true;
    final repo = AppScope.of(context).repo;
    _user = repo.currentUser;
    _startProfileLoad(_user);
    _subscription = repo.authChanges.listen((user) {
      if (!mounted) return;
      setState(() {
        _user = user;
        _startProfileLoad(user);
      });
    });
  }

  @override
  void dispose() {
    _subscription?.cancel();
    super.dispose();
  }

  void _reloadProfile() {
    setState(() => _startProfileLoad(_user));
  }

  @override
  Widget build(BuildContext context) {
    final user = _user;
    if (user == null) {
      return const LoginScreen(key: ValueKey('auth-login'));
    }
    return FutureBuilder<ProfileInfo?>(
      key: ValueKey('auth-gate-${user.id}'),
      future: _profileFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            key: Key('profileGateLoading'),
            body: Center(child: CircularProgressIndicator()),
          );
        }
        if (snapshot.hasError) {
          return Scaffold(
            key: const Key('profileGateError'),
            body: SafeArea(
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: ErrorView(
                    message: friendlyError(snapshot.error!),
                    onRetry: _reloadProfile,
                  ),
                ),
              ),
            ),
          );
        }
        final profile = snapshot.data;
        final accepted =
            profile != null && profile.hasAcceptedTerms(kTermsVersion);
        if (!accepted) {
          return TermsAcceptScreen(
            key: ValueKey('auth-terms-${user.id}'),
            onAccepted: _reloadProfile,
          );
        }
        return MainScaffold(key: ValueKey('auth-main-${user.id}'));
      },
    );
  }
}
