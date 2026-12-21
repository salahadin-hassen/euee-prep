import 'package:flutter/material.dart';

import '../design/tokens.dart';
import '../design/widgets/app_bottom_nav.dart';
import '../../features/home/presentation/home_screen.dart';
import '../../features/progress/presentation/progress_screen.dart';
import '../../features/settings/presentation/settings_screen.dart';
import '../../features/subjects/presentation/subject_list_screen.dart';

/// The four tabs. Each stays mounted, so it keeps its scroll position.
class AppShell extends StatefulWidget {
  const AppShell({super.key});

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  static const _home = 0;
  static const _subjects = 1;

  int _index = _home;

  void _select(int index) => setState(() => _index = index);

  @override
  Widget build(BuildContext context) {
    return PopScope(
      // Back goes to Home first, then out of the app.
      canPop: _index == _home,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _select(_home);
      },
      child: Scaffold(
        backgroundColor: AppColors.colorBackground,
        body: IndexedStack(
          index: _index,
          children: [
            HomeScreen(onViewAll: () => _select(_subjects)),
            const SubjectListScreen(),
            ProgressScreen(onChooseSubject: () => _select(_subjects)),
            const SettingsScreen(),
          ],
        ),
        bottomNavigationBar:
            AppBottomNav(currentIndex: _index, onSelect: _select),
      ),
    );
  }
}
