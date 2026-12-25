import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../tokens.dart';

/// Opens the app's side menu from any header inside the tabs.
class AppMenu extends InheritedWidget {
  const AppMenu({super.key, required this.open, required super.child});

  final VoidCallback open;

  static VoidCallback? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AppMenu>()?.open;

  @override
  bool updateShouldNotify(AppMenu old) => old.open != open;
}

enum HeaderLeading { menu, back, none }

/// The navy band at the top of a screen: the menu or a way back, the title
/// and a line under it.
///
/// [child] sits on the navy under the title, such as the Home hero;
/// [bottom] is a white strip joined to the band, such as year tabs.
class AppHeader extends StatelessWidget {
  const AppHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.leading = HeaderLeading.menu,
    this.actions = const [],
    this.child,
    this.bottom,
  });

  /// The same quiet header on every tab: only the app's name. The bottom bar
  /// already says which tab is open, and nothing moves up here on a switch.
  const AppHeader.tab({super.key})
      : title = 'EUEE Prep',
        subtitle = null,
        leading = HeaderLeading.menu,
        actions = const [],
        child = null,
        bottom = null;

  final String title;
  final String? subtitle;
  final HeaderLeading leading;
  final List<Widget> actions;
  final Widget? child;
  final Widget? bottom;

  @override
  Widget build(BuildContext context) {
    final openMenu = AppMenu.maybeOf(context);
    final Widget? lead = switch (leading) {
      HeaderLeading.menu when openMenu != null => IconButton(
          icon: const Icon(Icons.menu_rounded),
          color: Colors.white,
          tooltip: 'Menu',
          onPressed: openMenu,
        ),
      HeaderLeading.back => IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
          color: Colors.white,
          tooltip: 'Back',
          onPressed: () => Navigator.of(context).maybePop(),
        ),
      _ => null,
    };

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Material(
            color: AppColors.colorPrimary,
            child: SafeArea(
              bottom: false,
              child: Padding(
                padding: EdgeInsets.fromLTRB(
                  lead == null ? AppSpacing.screen : AppSpacing.spaceXs,
                  AppSpacing.spaceSm,
                  AppSpacing.spaceXs,
                  child != null
                      ? 0
                      : subtitle == null
                          ? AppSpacing.spaceSm
                          : AppSpacing.spaceMd,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        if (lead != null) ...[
                          lead,
                          const SizedBox(width: AppSpacing.spaceXs),
                        ],
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppTypography.typeHeading2.copyWith(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              if (subtitle != null)
                                Text(
                                  subtitle!,
                                  maxLines: 2,
                                  style: AppTypography.typeCaption.copyWith(
                                    color: Colors.white.withValues(alpha: 0.72),
                                  ),
                                ),
                            ],
                          ),
                        ),
                        ...actions,
                      ],
                    ),
                    if (child != null)
                      Padding(
                        padding: EdgeInsets.fromLTRB(
                          lead == null ? 0 : AppSpacing.spaceMd,
                          AppSpacing.spaceMd,
                          AppSpacing.spaceMd,
                          AppSpacing.screen,
                        ),
                        child: child,
                      ),
                  ],
                ),
              ),
            ),
          ),
          if (bottom != null)
            DecoratedBox(
              decoration: const BoxDecoration(
                color: AppColors.colorSurface,
                border:
                    Border(bottom: BorderSide(color: AppColors.colorBorder)),
              ),
              child: bottom,
            ),
        ],
      ),
    );
  }
}

/// Runs from 0 to 1 when the tab around it is chosen.
class TabEntrance extends InheritedWidget {
  const TabEntrance({super.key, required this.animation, required super.child});

  final Animation<double> animation;

  @override
  bool updateShouldNotify(TabEntrance old) => old.animation != animation;
}

/// Content under a tab's header: settles up a few pixels when the tab opens.
/// Outside the tabs it does nothing.
class TabRise extends StatelessWidget {
  const TabRise({super.key, required this.child});

  final Widget child;

  static const _distance = 10.0;

  @override
  Widget build(BuildContext context) {
    final animation =
        context.dependOnInheritedWidgetOfExactType<TabEntrance>()?.animation ??
            kAlwaysCompleteAnimation;
    return ClipRect(
      child: AnimatedBuilder(
        animation: animation,
        builder: (_, child) => Transform.translate(
          offset: Offset(0, _distance * (1 - animation.value)),
          child: child,
        ),
        child: child,
      ),
    );
  }
}

/// A tab or screen under an [AppHeader].
class HeaderPage extends StatelessWidget {
  const HeaderPage({
    super.key,
    required this.header,
    required this.child,
    this.rise = true,
  });

  final Widget header;
  final Widget child;

  /// False when the content carries on the header's navy, where moving it
  /// would open a pale strip between the two.
  final bool rise;

  @override
  Widget build(BuildContext context) {
    final content = SafeArea(top: false, child: child);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        header,
        Expanded(
          child: MediaQuery.removePadding(
            context: context,
            removeTop: true,
            child: rise ? TabRise(child: content) : content,
          ),
        ),
      ],
    );
  }
}
