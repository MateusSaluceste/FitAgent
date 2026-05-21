import 'package:flutter/material.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../state/app_state.dart';
import '../theme/app_colors.dart';

Duration completionRemaining(DateTime? completedAt) {
  if (completedAt == null) return Duration.zero;
  final elapsed = DateTime.now().difference(completedAt);
  final remaining = AppState.completionCooldown - elapsed;
  return remaining.isNegative ? Duration.zero : remaining;
}

String formatCompletionRemaining(Duration remaining) {
  final hours = remaining.inHours;
  final minutes = remaining.inMinutes.remainder(60);
  if (hours <= 0) return '${minutes}min';
  return '${hours}h ${minutes.toString().padLeft(2, '0')}min';
}

void showCompletionSnack(
  BuildContext context, {
  required String label,
  DateTime? completedAt,
}) {
  final remaining = completionRemaining(completedAt);
  final message = remaining > Duration.zero
      ? '$label confirmado. Novo check libera em ${formatCompletionRemaining(remaining)}.'
      : '$label atualizado.';
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text(message),
        behavior: SnackBarBehavior.floating,
        backgroundColor: AppColors.surfaceHigh,
      ),
    );
}

class CompletionCooldownButton extends StatelessWidget {
  const CompletionCooldownButton({
    super.key,
    required this.completed,
    required this.completedAt,
    required this.onConfirm,
    this.confirmLabel = 'Confirmar',
    this.doneLabel = 'Meta batida',
  });

  final bool completed;
  final DateTime? completedAt;
  final VoidCallback onConfirm;
  final String confirmLabel;
  final String doneLabel;

  @override
  Widget build(BuildContext context) {
    final remaining = completionRemaining(completedAt);
    final locked = remaining > Duration.zero;

    return FilledButton.icon(
      onPressed: locked ? null : onConfirm,
      style: FilledButton.styleFrom(
        backgroundColor: completed ? AppColors.accentAlt : AppColors.accent,
        disabledBackgroundColor: AppColors.surfaceHigh,
        foregroundColor: completed
            ? AppColors.background
            : AppColors.textPrimary,
        disabledForegroundColor: AppColors.textSecondary,
        padding: const EdgeInsets.symmetric(vertical: 14),
      ),
      icon: Icon(
        locked
            ? PhosphorIcons.timer(PhosphorIconsStyle.bold)
            : completed
            ? PhosphorIcons.checkCircle(PhosphorIconsStyle.fill)
            : PhosphorIcons.target(PhosphorIconsStyle.bold),
      ),
      label: Text(
        locked
            ? formatCompletionRemaining(remaining)
            : completed
            ? doneLabel
            : confirmLabel,
      ),
    );
  }
}
