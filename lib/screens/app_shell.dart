import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../main.dart';
import '../state/account_privacy.dart';
import 'accounts_screen.dart';
import 'entry_screen.dart';
import 'home_screen.dart';
import 'settings_screen.dart';
import 'statistics_screen.dart';

class AppShell extends ConsumerStatefulWidget {
  const AppShell({super.key});

  @override
  ConsumerState<AppShell> createState() => _AppShellState();
}

class _AppShellState extends ConsumerState<AppShell> {
  int index = 0;
  late final PageController _pageController;
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    _pageController = PageController();
    _lifecycle = AppLifecycleListener(
      onHide: () => ref.read(accountPrivacyProvider).lock(),
    );
  }

  @override
  void dispose() {
    _pageController.dispose();
    _lifecycle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(appStateProvider);
    return Scaffold(
      body: Stack(
        fit: StackFit.expand,
        children: [
          PageView(
            controller: _pageController,
            scrollBehavior: ScrollConfiguration.of(context).copyWith(
              dragDevices: {
                ...ScrollConfiguration.of(context).dragDevices,
                PointerDeviceKind.mouse,
              },
            ),
            onPageChanged: (value) {
              if (index == 2 && value != 2) {
                ref.read(accountPrivacyProvider).lock();
              }
              setState(() => index = value);
            },
            children: const [
              _TabPage(child: HomeScreen()),
              _TabPage(child: StatisticsScreen()),
              _TabPage(child: AccountsScreen()),
              _TabPage(child: SettingsScreen()),
            ],
          ),
          if (state.isLoading)
            ColoredBox(
              color: Theme.of(context).colorScheme.surface,
              child: const Center(child: CircularProgressIndicator()),
            ),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: index,
        onDestinationSelected: (value) {
          if ((value - index).abs() > 1) {
            _pageController.jumpToPage(value);
          } else {
            _pageController.animateToPage(
              value,
              duration: const Duration(milliseconds: 240),
              curve: Curves.easeOutCubic,
            );
          }
        },
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.receipt_long_outlined),
            selectedIcon: Icon(Icons.receipt_long),
            label: '明细',
          ),
          NavigationDestination(
            icon: Icon(Icons.pie_chart_outline),
            selectedIcon: Icon(Icons.pie_chart),
            label: '统计',
          ),
          NavigationDestination(
            icon: Icon(Icons.account_balance_wallet_outlined),
            selectedIcon: Icon(Icons.account_balance_wallet),
            label: '账户',
          ),
          NavigationDestination(
            icon: Icon(Icons.person_outline),
            selectedIcon: Icon(Icons.person),
            label: '我的',
          ),
        ],
      ),
      floatingActionButton: index == 0
          ? FloatingActionButton.extended(
              onPressed: () => Navigator.of(
                context,
              ).push(MaterialPageRoute(builder: (_) => const EntryScreen())),
              icon: const Icon(Icons.add),
              label: const Text('记一笔'),
            )
          : null,
    );
  }
}

class _TabPage extends StatefulWidget {
  const _TabPage({required this.child});

  final Widget child;

  @override
  State<_TabPage> createState() => _TabPageState();
}

class _TabPageState extends State<_TabPage>
    with AutomaticKeepAliveClientMixin<_TabPage> {
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return widget.child;
  }
}
