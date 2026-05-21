import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';
import 'package:provider/provider.dart';

import '../../../core/services/coach_api_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/completion_cooldown.dart';
import '../../../core/widgets/gradient_card.dart';
import '../../../core/widgets/metric_tile.dart';
import '../../../core/widgets/pill_chip.dart';
import '../../../core/widgets/rank_flare_badge.dart';
import '../../../core/widgets/section_header.dart';
import '../../../state/app_state.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final CoachApiService _coachApiService = CoachApiService();
  bool _checkingRecovery = false;
  Timer? _cooldownTimer;

  @override
  void initState() {
    super.initState();
    _cooldownTimer = Timer.periodic(const Duration(minutes: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _cooldownTimer?.cancel();
    super.dispose();
  }

  Future<void> _checkRecoveryWithAi(AppState appState) async {
    final today = appState.today;
    final checkin = appState.checkinFor(today);

    setState(() {
      _checkingRecovery = true;
    });

    try {
      final result = await _coachApiService.generateRecoveryCheck(
        waterLiters: checkin.waterLiters,
        sleepHours: checkin.sleepHours,
        profileSummary:
            '${appState.user.name}, ${appState.user.weightKg}kg, ${appState.user.heightCm}cm, ${appState.user.biotype}, objetivo ${appState.user.goal}.',
      );

      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
          backgroundColor: AppColors.surface,
          title: const Text('Analise da IA'),
          content: Text(result),
          actions: [
            FilledButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Fechar'),
            ),
          ],
        ),
      );
    } catch (error, stack) {
      debugPrint('Recovery check failed: $error\n$stack');
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
          backgroundColor: AppColors.surface,
          title: const Text('Nao consegui analisar agora'),
          content: Text('Detalhe: $error'),
          actions: [
            FilledButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Ok'),
            ),
          ],
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _checkingRecovery = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<AppState>(
      builder: (context, appState, child) {
        final user = appState.user;
        final today = appState.today;
        final todayWorkout = appState.workoutFor(today);
        final todayDiet = appState.dietFor(today);
        final todayCheckin = appState.checkinFor(today);

        return ListView(
          padding: const EdgeInsets.fromLTRB(24, 20, 24, 120),
          children: [
            Text(
              'Ola, ${user.name}',
              style: Theme.of(
                context,
              ).textTheme.bodyLarge?.copyWith(color: AppColors.textSecondary),
            ),
            const SizedBox(height: 8),
            Text(
              'Seu ecossistema fit da semana.',
              style: Theme.of(
                context,
              ).textTheme.displaySmall?.copyWith(fontSize: 30),
            ),
            const SizedBox(height: 20),
            GradientCard(
              child: Row(
                children: [
                  RankFlareBadge(rank: appState.currentRank),
                  const SizedBox(width: 18),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        PillChip(
                          label: appState.currentRank.label,
                          color: appState.currentRank.color,
                        ),
                        const SizedBox(height: 12),
                        Text(
                          '${appState.weeklyScore}/${appState.weeklyGoalCount} metas na semana',
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Win streak atual: ${appState.winStreak} dias completos',
                          style: Theme.of(context).textTheme.bodyMedium,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ).animate().fadeIn(duration: 420.ms).slideY(begin: 0.08, end: 0),
            const SizedBox(height: 22),
            Row(
                  children: [
                    Expanded(
                      child: MetricTile(
                        label: 'Pontos totais',
                        value: '${appState.lifetimePoints}',
                        icon: PhosphorIcons.trophy(PhosphorIconsStyle.bold),
                        highlight: appState.currentRank.color,
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: MetricTile(
                        label: 'Dia atual',
                        value: today.label,
                        icon: PhosphorIcons.calendarCheck(
                          PhosphorIconsStyle.bold,
                        ),
                      ),
                    ),
                  ],
                )
                .animate()
                .fadeIn(delay: 80.ms, duration: 420.ms)
                .slideY(begin: 0.08, end: 0),
            const SizedBox(height: 28),
            const SectionHeader(
              title: 'Resumo de hoje',
              subtitle: 'Treino, dieta, agua e sono do dia em um unico painel.',
            ),
            const SizedBox(height: 16),
            GradientCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _TodayLine(
                    icon: PhosphorIcons.barbell(PhosphorIconsStyle.bold),
                    title: todayWorkout.title,
                    subtitle: todayWorkout.focus,
                    checked: todayWorkout.completed,
                    completedAt: todayWorkout.completedAt,
                    onTap: () {
                      appState.toggleWorkoutCompleted(today);
                      showCompletionSnack(
                        context,
                        label: 'Treino',
                        completedAt: appState.workoutFor(today).completedAt,
                      );
                    },
                  ),
                  const SizedBox(height: 14),
                  _TodayLine(
                    icon: PhosphorIcons.bowlFood(PhosphorIconsStyle.bold),
                    title: todayDiet.title,
                    subtitle: '${todayDiet.targetCalories} kcal alvo',
                    checked: todayDiet.completed,
                    completedAt: todayDiet.completedAt,
                    onTap: () {
                      appState.toggleDietCompleted(today);
                      showCompletionSnack(
                        context,
                        label: 'Dieta',
                        completedAt: appState.dietFor(today).completedAt,
                      );
                    },
                  ),
                  const SizedBox(height: 18),
                  Text(
                    'Agua do dia',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Esse controle reseta automaticamente a cada novo dia.',
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                  const SizedBox(height: 8),
                  Slider(
                    value: todayCheckin.waterLiters,
                    min: 0,
                    max: 6,
                    divisions: 24,
                    label: '${todayCheckin.waterLiters.toStringAsFixed(1)}L',
                    onChanged: (value) => appState.updateWater(today, value),
                  ),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          '${todayCheckin.waterLiters.toStringAsFixed(1)} litros',
                          style: Theme.of(context).textTheme.bodyMedium,
                        ),
                      ),
                      Switch(
                        value: todayCheckin.waterChecked,
                        onChanged:
                            completionRemaining(todayCheckin.waterCheckedAt) >
                                Duration.zero
                            ? null
                            : (_) {
                                appState.toggleWaterChecked(today);
                                showCompletionSnack(
                                  context,
                                  label: 'Agua',
                                  completedAt: appState
                                      .checkinFor(today)
                                      .waterCheckedAt,
                                );
                              },
                      ),
                    ],
                  ),
                  _CooldownText(completedAt: todayCheckin.waterCheckedAt),
                  const SizedBox(height: 8),
                  Text(
                    'Sono do dia',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Voce registra o sono de hoje separadamente todos os dias.',
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                  const SizedBox(height: 8),
                  Slider(
                    value: todayCheckin.sleepHours,
                    min: 0,
                    max: 12,
                    divisions: 24,
                    label: '${todayCheckin.sleepHours.toStringAsFixed(1)}h',
                    onChanged: (value) => appState.updateSleep(today, value),
                  ),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          '${todayCheckin.sleepHours.toStringAsFixed(1)} horas',
                          style: Theme.of(context).textTheme.bodyMedium,
                        ),
                      ),
                      Switch(
                        value: todayCheckin.sleepChecked,
                        onChanged:
                            completionRemaining(todayCheckin.sleepCheckedAt) >
                                Duration.zero
                            ? null
                            : (_) {
                                appState.toggleSleepChecked(today);
                                showCompletionSnack(
                                  context,
                                  label: 'Sono',
                                  completedAt: appState
                                      .checkinFor(today)
                                      .sleepCheckedAt,
                                );
                              },
                      ),
                    ],
                  ),
                  _CooldownText(completedAt: todayCheckin.sleepCheckedAt),
                  const SizedBox(height: 16),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: _checkingRecovery
                          ? null
                          : () => _checkRecoveryWithAi(appState),
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.accentAlt,
                        foregroundColor: AppColors.background,
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(18),
                        ),
                      ),
                      icon: _checkingRecovery
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : Icon(
                              PhosphorIcons.sparkle(PhosphorIconsStyle.bold),
                            ),
                      label: const Text(
                        'Verificar com IA se foi uma boa quantidade',
                      ),
                    ),
                  ),
                ],
              ),
            ).animate().fadeIn(delay: 160.ms, duration: 420.ms).slideY(begin: 0.08, end: 0),
          ],
        );
      },
    );
  }
}

class _TodayLine extends StatelessWidget {
  const _TodayLine({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.checked,
    required this.completedAt,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final bool checked;
  final DateTime? completedAt;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: AppColors.surfaceHigh,
            borderRadius: BorderRadius.circular(14),
          ),
          child: Icon(icon, color: AppColors.accentAlt),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 4),
              Text(subtitle, style: Theme.of(context).textTheme.bodyMedium),
            ],
          ),
        ),
        Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Checkbox(
              value: checked,
              onChanged: completionRemaining(completedAt) > Duration.zero
                  ? null
                  : (_) => onTap(),
            ),
            _CooldownText(completedAt: completedAt),
          ],
        ),
      ],
    );
  }
}

class _CooldownText extends StatelessWidget {
  const _CooldownText({required this.completedAt});

  final DateTime? completedAt;

  @override
  Widget build(BuildContext context) {
    final remaining = completionRemaining(completedAt);
    if (remaining <= Duration.zero) return const SizedBox.shrink();
    return Text(
      'libera em ${formatCompletionRemaining(remaining)}',
      style: Theme.of(
        context,
      ).textTheme.bodySmall?.copyWith(color: AppColors.textSecondary),
    );
  }
}
