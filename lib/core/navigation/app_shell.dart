import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../design/tokens.dart';
import '../design/widgets/app_bottom_nav.dart';
import '../design/widgets/app_header.dart';
import '../providers.dart';
import '../../features/home/presentation/home_screen.dart';
import '../../features/more/presentation/more_screen.dart';
import '../../features/progress/presentation/progress_screen.dart';
import '../../features/subjects/presentation/subject_list_screen.dart';
import 'app_menu_drawer.dart';

/// The four tabs and the side menu. Each tab stays mounted, so it keeps its
/// scroll position.
class AppShell extends ConsumerStatefulWidget {
  const AppShell({super.key});

  @override
  ConsumerState<AppShell> createState() => _AppShellState();
}

class _AppShellState extends ConsumerState<AppShell> {
  static const _home = 0;
  static const _subjects = 1;

  final _scaffold = GlobalKey<ScaffoldState>();
  int _index = _home;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _refreshAccess();
      _sealStoredPapers();
    });
  }

  /// Once per launch, when signed in and online: brings the cached unlock in
  /// line with the server (a purchase on another phone, or a refund). Never
  /// blocks anything; offline, the cache stands (Decision 046).
  Future<void> _refreshAccess() async {
    final account = ref.read(accountRepositoryProvider);
    try {
      if (await account.current() == null) return;
      await account.syncEntitlements();
    } catch (_) {
      return;
    }
    if (mounted) ref.read(accountRevisionProvider.notifier).state++;
  }

  /// Papers saved in plain text by older versions are sealed once, in the
  /// background; they keep opening throughout.
  Future<void> _sealStoredPapers() async {
    try {
      await ref.read(questionLocalDataSourceProvider).sealExisting();
    } catch (_) {
      // Tried again at the next launch.
    }
  }

  void _select(int index) {
    if (index != _index) setState(() => _index = index);
  }

  void _openMenu() => _scaffold.currentState?.openDrawer();

  @override
  Widget build(BuildContext context) {
    return PopScope(
      // Back goes to Home first, then out of the app.
      canPop: _index == _home,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _select(_home);
      },
      child: AppMenu(
        open: _openMenu,
        child: Scaffold(
          key: _scaffold,
          backgroundColor: AppColors.colorBackground,
          drawer: const AppMenuDrawer(),
          body: _FadeIndexedStack(
            index: _index,
            children: [
              HomeScreen(onViewAll: () => _select(_subjects)),
              const SubjectListScreen(),
              ProgressScreen(onChooseSubject: () => _select(_subjects)),
              const MoreScreen(),
            ],
          ),
          bottomNavigationBar:
              AppBottomNav(currentIndex: _index, onSelect: _select),
        ),
      ),
    );
  }
}

/// An [IndexedStack] whose newly chosen child fades in and rises a little.
class _FadeIndexedStack extends StatefulWidget {
  const _FadeIndexedStack({required this.index, required this.children});

  final int index;
  final List<Widget> children;

  @override
  State<_FadeIndexedStack> createState() => _FadeIndexedStackState();
}

class _FadeIndexedStackState extends State<_FadeIndexedStack>
    with SingleTickerProviderStateMixin {
  late final _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 260),
    value: 1,
  );
  late final _fade =
      CurvedAnimation(parent: _controller, curve: Curves.easeOut);
  late final _rise = Tween(begin: const Offset(0, 0.015), end: Offset.zero)
      .animate(
          CurvedAnimation(parent: _controller, curve: Curves.easeOutCubic));

  static const _still = AlwaysStoppedAnimation(Offset.zero);

  @override
  void didUpdateWidget(_FadeIndexedStack old) {
    super.didUpdateWidget(old);
    if (old.index != widget.index) {
      if (MediaQuery.disableAnimationsOf(context)) {
        _controller.value = 1;
      } else {
        _controller.forward(from: 0);
      }
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return IndexedStack(
      index: widget.index,
      children: [
        // Every tab is wrapped alike, so switching keeps each one's state.
        for (var i = 0; i < widget.children.length; i++)
          FadeTransition(
            opacity: i == widget.index ? _fade : kAlwaysCompleteAnimation,
            child: SlideTransition(
              position: i == widget.index ? _rise : _still,
              child: widget.children[i],
            ),
          ),
      ],
    );
  }
}
