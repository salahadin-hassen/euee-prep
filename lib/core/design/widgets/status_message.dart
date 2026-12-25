import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app_button.dart';
import '../tokens.dart';

/// What a screen shows instead of content: nothing here yet, or something
/// went wrong, always with what to do next.
class StatusMessage extends StatelessWidget {
  const StatusMessage({
    super.key,
    required this.icon,
    required this.title,
    this.message,
    this.actionLabel,
    this.onAction,
  });

  final IconData icon;
  final String title;
  final String? message;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(AppSpacing.spaceXl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 72,
              height: 72,
              decoration: const BoxDecoration(
                color: AppColors.colorSurface,
                shape: BoxShape.circle,
              ),
              child: Icon(icon, size: 32, color: AppColors.colorSecondary),
            ),
            const SizedBox(height: AppSpacing.screen),
            Text(
              title,
              style: AppTypography.typeHeading2,
              textAlign: TextAlign.center,
            ),
            if (message != null) ...[
              const SizedBox(height: AppSpacing.spaceSm),
              Text(
                message!,
                style: AppTypography.typeBody
                    .copyWith(color: AppColors.colorTextSecondary),
                textAlign: TextAlign.center,
              ),
            ],
            if (actionLabel != null) ...[
              const SizedBox(height: AppSpacing.spaceLg),
              AppButton(label: actionLabel!, onPressed: onAction),
            ],
          ],
        ),
      ),
    );
  }
}

/// Shows an [AsyncValue]: content that stays on screen while it refreshes,
/// [loading] the first time, and a plain message with a retry on failure.
class AsyncView<T> extends StatelessWidget {
  const AsyncView({
    super.key,
    required this.value,
    required this.data,
    required this.onRetry,
    this.loading = const Center(child: CircularProgressIndicator()),
  });

  final AsyncValue<T> value;
  final Widget Function(T data) data;
  final VoidCallback onRetry;
  final Widget loading;

  @override
  Widget build(BuildContext context) {
    return value.when(
      skipLoadingOnReload: true,
      skipError: value.hasValue,
      loading: () => loading,
      data: data,
      error: (_, __) => StatusMessage(
        icon: Icons.refresh_rounded,
        title: 'This screen could not be loaded',
        message: 'Your answers and papers are still saved on this phone.',
        actionLabel: 'Try again',
        onAction: onRetry,
      ),
    );
  }
}

/// Quiet placeholder cards shown while a tab loads for the first time.
class CardListSkeleton extends StatelessWidget {
  const CardListSkeleton({super.key, this.count = 4, this.height = 84});

  final int count;
  final double height;

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: ListView.separated(
        padding: const EdgeInsets.all(AppSpacing.screen),
        physics: const NeverScrollableScrollPhysics(),
        itemCount: count,
        separatorBuilder: (_, __) => const SizedBox(height: AppSpacing.spaceMs),
        itemBuilder: (_, __) => Container(
          height: height,
          decoration: BoxDecoration(
            color: AppColors.colorSurfaceMuted,
            borderRadius: BorderRadius.circular(AppRadius.radiusCard),
          ),
        ),
      ),
    );
  }
}
