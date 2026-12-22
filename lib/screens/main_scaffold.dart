import 'package:flutter/material.dart';

import '../app.dart';
import '../theme.dart';
import 'home_screen.dart';
import 'profile_screen.dart';
import 'requests_screen.dart';
import 'wallet_screen.dart';

class MainScaffold extends StatelessWidget {
  const MainScaffold({super.key});

  @override
  Widget build(BuildContext context) {
    final scope = AppScope.of(context);
    return ValueListenableBuilder<int>(
      valueListenable: scope.tabIndex,
      builder: (context, index, _) {
        final Widget page;
        switch (index) {
          case 1:
            page = const RequestsScreen(key: ValueKey('tab-requests'));
            break;
          case 2:
            page = const WalletScreen(key: ValueKey('tab-wallet'));
            break;
          case 3:
            page = const ProfileScreen(key: ValueKey('tab-profile'));
            break;
          default:
            page = const HomeScreen(key: ValueKey('tab-home'));
        }
        return Scaffold(
          body: SafeArea(bottom: false, child: page),
          bottomNavigationBar: DecoratedBox(
            decoration: const BoxDecoration(
              color: Colors.white,
              border: Border(top: BorderSide(color: AppColors.line)),
              boxShadow: [
                BoxShadow(
                  color: Color(0x0F5A2A05),
                  blurRadius: 18,
                  offset: Offset(0, -6),
                ),
              ],
            ),
            child: SafeArea(
              top: false,
              child: NavigationBar(
                selectedIndex: index,
                onDestinationSelected: (value) => scope.tabIndex.value = value,
                destinations: const [
                  NavigationDestination(
                    icon: Icon(
                      Icons.storefront_outlined,
                      key: Key('navHomeIcon'),
                    ),
                    selectedIcon: Icon(Icons.storefront_rounded),
                    label: 'خانه',
                  ),
                  NavigationDestination(
                    icon: Icon(
                      Icons.receipt_long_outlined,
                      key: Key('navRequestsIcon'),
                    ),
                    selectedIcon: Icon(Icons.receipt_long_rounded),
                    label: 'درخواست‌ها',
                  ),
                  NavigationDestination(
                    icon: Icon(
                      Icons.account_balance_wallet_outlined,
                      key: Key('navWalletIcon'),
                    ),
                    selectedIcon: Icon(Icons.account_balance_wallet_rounded),
                    label: 'کیف پول',
                  ),
                  NavigationDestination(
                    icon: Icon(
                      Icons.person_outline_rounded,
                      key: Key('navProfileIcon'),
                    ),
                    selectedIcon: Icon(Icons.person_rounded),
                    label: 'پروفایل',
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
