import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';
import 'package:provider/provider.dart';

import '../../../core/services/coach_api_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/assistant_request_sheet.dart';
import '../../../core/widgets/completion_cooldown.dart';
import '../../../core/widgets/gradient_card.dart';
import '../../../core/widgets/pill_chip.dart';
import '../../../core/widgets/section_header.dart';
import '../../../models/diet_day_plan.dart';
import '../../../state/app_state.dart';
import 'diet_day_screen.dart';

class DietScreen extends StatefulWidget {
  const DietScreen({super.key});

  @override
  State<DietScreen> createState() => _DietScreenState();
}

class _DietScreenState extends State<DietScreen> {
  final CoachApiService _coachApiService = CoachApiService();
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

  Future<void> _openDietAssistant() async {
    final appState = context.read<AppState>();
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.backgroundSoft,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (context) => AssistantRequestSheet(
        title: 'Ajuda para criar dieta',
        description:
            'A IA monta uma dieta com base em rotina, gostos, objetivo e restricoes alimentares.',
        hintText:
            'Ex: nao gosto de carne vermelha, treino a noite, quero emagrecer sem perder massa.',
        onSubmit: (prompt) async {
          final plans = await _coachApiService.generateStructuredDietPlan(
            prompt,
          );
          for (final entry in plans.entries) {
            appState.updateDietPlan(entry.key, entry.value);
          }
          return 'Dieta estruturada salva na semana. Voce ja pode abrir cada dia e editar as refeicoes.';
        },
      ),
    );
  }

  Future<void> _openDayEditor(
    BuildContext context,
    DietDayPlan plan,
    AppState appState,
  ) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => DietDayScreen(
          plan: plan,
          onSave: (updated) => appState.updateDietPlan(plan.day, updated),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<AppState>(
      builder: (context, appState, child) {
        return ListView(
          padding: const EdgeInsets.fromLTRB(24, 20, 24, 32),
          children: [
            SectionHeader(
              title: 'Dieta da semana',
              subtitle:
                  'Organize cada dia, ajuste refeicoes e confirme quando bater a meta.',
              trailing: _IconActionButton(
                icon: PhosphorIcons.sparkle(PhosphorIconsStyle.bold),
                onTap: _openDietAssistant,
              ),
            ),
            const SizedBox(height: 18),
            ...appState.dietPlans.asMap().entries.map(
              (entry) =>
                  Padding(
                        padding: const EdgeInsets.only(bottom: 14),
                        child: GradientCard(
                          child: InkWell(
                            onTap: () =>
                                _openDayEditor(context, entry.value, appState),
                            borderRadius: BorderRadius.circular(28),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    PillChip(
                                      label: entry.value.day.shortLabel,
                                      color: entry.value.day == appState.today
                                          ? AppColors.accentAlt
                                          : AppColors.accent,
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Text(
                                        entry.value.title,
                                        style: Theme.of(
                                          context,
                                        ).textTheme.titleLarge,
                                      ),
                                    ),
                                    Icon(
                                      PhosphorIcons.caretRight(
                                        PhosphorIconsStyle.bold,
                                      ),
                                      color: AppColors.textSecondary,
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 14),
                                Text(
                                  '${entry.value.targetCalories} kcal alvo',
                                  style: Theme.of(context).textTheme.bodyLarge,
                                ),
                                const SizedBox(height: 10),
                                Text(
                                  entry.value.notes,
                                  style: Theme.of(context).textTheme.bodyMedium,
                                ),
                                const SizedBox(height: 14),
                                ...entry.value.meals
                                    .take(3)
                                    .map(
                                      (meal) => Padding(
                                        padding: const EdgeInsets.only(
                                          bottom: 8,
                                        ),
                                        child: Row(
                                          children: [
                                            Icon(
                                              PhosphorIcons.checkCircle(
                                                PhosphorIconsStyle.fill,
                                              ),
                                              size: 14,
                                              color: AppColors.accent,
                                            ),
                                            const SizedBox(width: 10),
                                            Expanded(
                                              child: Text(
                                                meal,
                                                style: Theme.of(
                                                  context,
                                                ).textTheme.bodyMedium,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                const SizedBox(height: 14),
                                Row(
                                  children: [
                                    Expanded(
                                      child: OutlinedButton.icon(
                                        onPressed: () => _openDayEditor(
                                          context,
                                          entry.value,
                                          appState,
                                        ),
                                        style: OutlinedButton.styleFrom(
                                          side: const BorderSide(
                                            color: AppColors.border,
                                          ),
                                          foregroundColor:
                                              AppColors.textPrimary,
                                          padding: const EdgeInsets.symmetric(
                                            vertical: 14,
                                          ),
                                        ),
                                        icon: Icon(
                                          PhosphorIcons.pencilSimpleLine(
                                            PhosphorIconsStyle.bold,
                                          ),
                                        ),
                                        label: const Text('Editar'),
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: CompletionCooldownButton(
                                        completed: entry.value.completed,
                                        completedAt: entry.value.completedAt,
                                        onConfirm: () {
                                          appState.toggleDietCompleted(
                                            entry.value.day,
                                          );
                                          final updated = appState.dietFor(
                                            entry.value.day,
                                          );
                                          showCompletionSnack(
                                            context,
                                            label: 'Dieta',
                                            completedAt: updated.completedAt,
                                          );
                                        },
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                      )
                      .animate()
                      .fadeIn(
                        delay: Duration(milliseconds: 90 * entry.key),
                        duration: 380.ms,
                      )
                      .slideY(begin: 0.08, end: 0),
            ),
          ],
        );
      },
    );
  }
}

class _IconActionButton extends StatelessWidget {
  const _IconActionButton({required this.icon, required this.onTap});

  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Ink(
        width: 42,
        height: 42,
        decoration: BoxDecoration(
          color: AppColors.surfaceHigh,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppColors.border),
        ),
        child: Icon(icon, color: AppColors.textPrimary, size: 18),
      ),
    );
  }
}
