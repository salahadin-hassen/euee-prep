import 'package:flutter/material.dart';

import '../tokens.dart';

/// Bottom tab bar: Home, Subjects, Progress, More.
///
/// The tinted pill behind the chosen icon slides to the tab that is tapped.
class AppBottomNav extends StatelessWidget {
  const AppBottomNav({
    super.key,
    required this.currentIndex,
    required this.onSelect,
  });

  final int currentIndex;
  final ValueChanged<int> onSelect;

  static const _items = [
    ('Home', Icons.home_outlined, Icons.home_rounded),
    ('Subjects', Icons.auto_stories_outlined, Icons.auto_stories_rounded),
    ('Progress', Icons.insights_outlined, Icons.insights_rounded),
    ('More', Icons.more_horiz_rounded, Icons.more_horiz_rounded),
  ];

  static const _pillWidth = 56.0;
  static const _pillHeight = 30.0;
  static const _top = 8.0;

  @override
  Widget build(BuildContext context) {
    final duration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 380);
    return Material(
      color: AppColors.colorSurface,
      child: DecoratedBox(
        decoration: const BoxDecoration(
          border: Border(top: BorderSide(color: AppColors.colorBorder)),
        ),
        child: SafeArea(
          top: false,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 64),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final slot = constraints.maxWidth / _items.length;
                return IntrinsicHeight(
                  child: Stack(
                    children: [
                      AnimatedPositioned(
                        duration: duration,
                        curve: Curves.easeOutCubic,
                        left: slot * currentIndex + (slot - _pillWidth) / 2,
                        top: _top,
                        width: _pillWidth,
                        height: _pillHeight,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            color: AppColors.colorTint,
                            borderRadius:
                                BorderRadius.circular(AppRadius.radiusFull),
                          ),
                        ),
                      ),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          for (var i = 0; i < _items.length; i++)
                            Expanded(child: _tab(i, duration)),
                        ],
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  Widget _tab(int index, Duration duration) {
    final (label, icon, selectedIcon) = _items[index];
    final selected = index == currentIndex;
    final color =
        selected ? AppColors.colorPrimary : AppColors.colorTextSecondary;
    return Semantics(
      label: label,
      selected: selected,
      button: true,
      excludeSemantics: true,
      onTap: () => onSelect(index),
      child: InkWell(
        onTap: () => onSelect(index),
        splashFactory: NoSplash.splashFactory,
        highlightColor: Colors.transparent,
        child: Padding(
          padding: const EdgeInsets.only(top: _top, bottom: 6),
          child: Column(
            children: [
              SizedBox(
                height: _pillHeight,
                child: Center(
                  child: AnimatedScale(
                    duration: duration,
                    curve: Curves.easeOutBack,
                    scale: selected ? 1.08 : 1,
                    child: TweenAnimationBuilder<Color?>(
                      duration: duration,
                      tween: ColorTween(end: color),
                      builder: (_, c, __) => Icon(
                        selected ? selectedIcon : icon,
                        size: AppIconSize.iconSizeMd,
                        color: c,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 3),
              AnimatedDefaultTextStyle(
                duration: duration,
                style: AppTypography.typeCaption.copyWith(
                  fontSize: 12,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  color: color,
                ),
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
