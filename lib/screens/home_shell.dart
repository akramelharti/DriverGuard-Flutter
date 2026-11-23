import 'package:flutter/material.dart';
import 'package:ionicons/ionicons.dart';

import '../i18n/i18n.dart';
import '../theme/app_colors.dart';
import '../widgets/floating_nav_bar.dart';
import 'home_screen.dart';
import 'settings_screen.dart';
import 'stats_screen.dart';

/// The signed-in shell: three tabs under a floating glass tab bar. Like
/// react-navigation's lazy tabs, a tab is built the first time it's opened and
/// then kept alive.
class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _index = 0;
  final Set<int> _built = {0};

  static const List<Widget> _screens = [
    HomeScreen(),
    StatsScreen(),
    SettingsScreen(),
  ];

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Scaffold(
      backgroundColor: c.background,
      // Content scrolls underneath the floating bar; the Scaffold adds the
      // bar's height to the body's bottom padding so nothing ends up hidden.
      extendBody: true,
      body: IndexedStack(
        index: _index,
        children: [
          for (var i = 0; i < _screens.length; i++)
            // Tabs that aren't visible must not keep animating (the Home
            // button's ripples) — TickerMode pauses their tickers.
            TickerMode(
              enabled: i == _index,
              child: _built.contains(i) ? _screens[i] : const SizedBox.shrink(),
            ),
        ],
      ),
      bottomNavigationBar: FloatingNavBar(
        index: _index,
        onTap: (i) => setState(() {
          _index = i;
          _built.add(i);
        }),
        items: [
          NavItem(
            icon: Ionicons.homeOutline,
            activeIcon: Ionicons.home,
            label: context.t('tab.home'),
          ),
          NavItem(
            icon: Ionicons.statsChartOutline,
            activeIcon: Ionicons.statsChart,
            label: context.t('tab.stats'),
          ),
          NavItem(
            icon: Ionicons.settingsOutline,
            activeIcon: Ionicons.settings,
            label: context.t('tab.settings'),
          ),
        ],
      ),
    );
  }
}
