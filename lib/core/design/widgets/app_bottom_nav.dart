import 'package:flutter/material.dart';

import '../tokens.dart';

/// Bottom tab bar: Home, Subjects, Progress, Settings.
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
    ('Settings', Icons.settings_outlined, Icons.settings_rounded),
  ];

  @override
  Widget build(BuildContext context) {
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
            child: IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (var i = 0; i < _items.length; i++)
                    Expanded(child: _tab(i)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _tab(int index) {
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
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              AnimatedContainer(
                duration: AppDuration.durationFast,
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 3),
                decoration: BoxDecoration(
                  color: selected ? AppColors.colorTint : Colors.transparent,
                  borderRadius: BorderRadius.circular(AppRadius.radiusFull),
                ),
                child: Icon(
                  selected ? selectedIcon : icon,
                  size: AppIconSize.iconSizeMd,
                  color: color,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.typeCaption.copyWith(
                  fontSize: 12,
                  fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                  color: color,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
