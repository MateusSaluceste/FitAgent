import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/gradient_card.dart';
import '../../../core/widgets/pill_chip.dart';
import '../../../core/widgets/rank_flare_badge.dart';
import '../../../core/widgets/section_header.dart';
import '../../../state/app_state.dart';
import '../../auth/services/auth_service.dart';

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  Future<void> _openProfileEditor(
    BuildContext context,
    AppState appState,
  ) async {
    final user = appState.user;
    final nameController = TextEditingController(text: user.name);
    final weightController = TextEditingController(
      text: user.weightKg.toString(),
    );
    final heightController = TextEditingController(
      text: user.heightCm.toString(),
    );
    final biotypeController = TextEditingController(text: user.biotype);
    final goalController = TextEditingController(text: user.goal);
    final restrictionsController = TextEditingController(
      text: user.medicalRestrictions,
    );

    final saved = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: const Text('Editar perfil'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _ProfileTextField(label: 'Nome', controller: nameController),
              _ProfileTextField(
                label: 'Peso (kg)',
                controller: weightController,
                keyboardType: TextInputType.number,
              ),
              _ProfileTextField(
                label: 'Altura (cm)',
                controller: heightController,
                keyboardType: TextInputType.number,
              ),
              _ProfileTextField(
                label: 'Biotipo',
                controller: biotypeController,
              ),
              _ProfileTextField(label: 'Objetivo', controller: goalController),
              _ProfileTextField(
                label: 'Restricoes',
                controller: restrictionsController,
                minLines: 2,
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Salvar'),
          ),
        ],
      ),
    );

    if (!context.mounted) return;

    if (saved != true) {
      nameController.dispose();
      weightController.dispose();
      heightController.dispose();
      biotypeController.dispose();
      goalController.dispose();
      restrictionsController.dispose();
      return;
    }

    final messenger = ScaffoldMessenger.of(context);
    final weight = double.tryParse(weightController.text.replaceAll(',', '.'));
    final height = double.tryParse(heightController.text.replaceAll(',', '.'));
    final name = nameController.text.trim();
    final goal = goalController.text.trim();
    final biotype = biotypeController.text.trim();
    final restrictions = restrictionsController.text.trim();

    nameController.dispose();
    weightController.dispose();
    heightController.dispose();
    biotypeController.dispose();
    goalController.dispose();
    restrictionsController.dispose();

    if (name.isEmpty || goal.isEmpty || weight == null || height == null) {
      messenger.showSnackBar(
        const SnackBar(
          content: Text('Preencha nome, peso, altura e objetivo.'),
        ),
      );
      return;
    }

    await appState.saveProfile(
      name: name,
      weightKg: weight,
      heightCm: height,
      biotype: biotype.isEmpty ? user.biotype : biotype,
      goal: goal,
      medicalRestrictions: restrictions,
    );

    messenger.showSnackBar(
      const SnackBar(content: Text('Perfil atualizado com sucesso.')),
    );
  }

  Future<void> _confirmResetWeek(
    BuildContext context,
    AppState appState,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: const Text('Reiniciar semana?'),
        content: const Text(
          'Isso limpa as confirmacoes da semana atual, mas mantem seus pontos e rank acumulados.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Resetar semana'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      appState.resetWeek();
    }
  }

  Future<void> _confirmSignOut(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: const Text('Sair da conta?'),
        content: const Text(
          'Voce vai precisar do email novamente para entrar. Seus dados ficam guardados.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Sair'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      await AuthService.instance.signOut();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<AppState>(
      builder: (context, appState, child) {
        final user = appState.user;

        return ListView(
          padding: const EdgeInsets.fromLTRB(24, 20, 24, 120),
          children: [
            GradientCard(
              child: Row(
                children: [
                  RankFlareBadge(rank: appState.currentRank),
                  const SizedBox(width: 18),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          user.name,
                          style: Theme.of(context).textTheme.headlineMedium,
                        ),
                        const SizedBox(height: 6),
                        Text(
                          '${appState.currentRank.label} • ${appState.lifetimePoints} pontos',
                          style: Theme.of(context).textTheme.bodyMedium,
                        ),
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            PillChip(
                              label: '${appState.winStreak} win streak',
                              color: AppColors.accentAlt,
                            ),
                            PillChip(
                              label: '${appState.weeklyScore}/28 esta semana',
                              color: AppColors.accent,
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ).animate().fadeIn(duration: 380.ms).slideY(begin: 0.08, end: 0),
            const SizedBox(height: 24),
            const SectionHeader(
              title: 'Perfil e progresso',
              subtitle:
                  'Sua evolucao influencia a experiencia e a leitura da IA.',
            ),
            const SizedBox(height: 16),
            GradientCard(
                  child: Column(
                    children: [
                      _ProfileRow(
                        label: 'Peso',
                        value: '${user.weightKg} kg',
                        onTap: () => _openProfileEditor(context, appState),
                      ),
                      _ProfileRow(
                        label: 'Altura',
                        value: '${user.heightCm} cm',
                        onTap: () => _openProfileEditor(context, appState),
                      ),
                      _ProfileRow(
                        label: 'Biotipo',
                        value: user.biotype,
                        onTap: () => _openProfileEditor(context, appState),
                      ),
                      _ProfileRow(
                        label: 'Objetivo',
                        value: user.goal,
                        onTap: () => _openProfileEditor(context, appState),
                      ),
                      _ProfileRow(
                        label: 'Restricoes',
                        value: user.medicalRestrictions,
                        isLast: true,
                        onTap: () => _openProfileEditor(context, appState),
                      ),
                    ],
                  ),
                )
                .animate()
                .fadeIn(delay: 120.ms, duration: 420.ms)
                .slideY(begin: 0.08, end: 0),
            const SizedBox(height: 20),
            GradientCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Metas fit da semana',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 16),
                  _SettingsTile(
                    icon: PhosphorIcons.barbell(PhosphorIconsStyle.bold),
                    title: 'Treinos concluidos',
                    subtitle:
                        '${appState.workoutPlans.where((item) => item.completed).length} de 7 dias',
                  ),
                  _SettingsTile(
                    icon: PhosphorIcons.bowlFood(PhosphorIconsStyle.bold),
                    title: 'Dietas batidas',
                    subtitle:
                        '${appState.dietPlans.where((item) => item.completed).length} de 7 dias',
                  ),
                  _SettingsTile(
                    icon: PhosphorIcons.drop(PhosphorIconsStyle.bold),
                    title: 'Agua confirmada',
                    subtitle:
                        '${appState.checkins.where((item) => item.waterChecked).length} de 7 dias',
                  ),
                  _SettingsTile(
                    icon: PhosphorIcons.moonStars(PhosphorIconsStyle.bold),
                    title: 'Sono confirmado',
                    subtitle:
                        '${appState.checkins.where((item) => item.sleepChecked).length} de 7 dias',
                  ),
                  const SizedBox(height: 8),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed: () => _confirmResetWeek(context, appState),
                      style: OutlinedButton.styleFrom(
                        side: const BorderSide(color: AppColors.border),
                        foregroundColor: AppColors.textPrimary,
                        padding: const EdgeInsets.symmetric(vertical: 16),
                      ),
                      icon: Icon(
                        PhosphorIcons.arrowClockwise(PhosphorIconsStyle.bold),
                      ),
                      label: const Text('Resetar semana'),
                    ),
                  ),
                ],
              ),
            ).animate().fadeIn(delay: 220.ms, duration: 420.ms).slideY(begin: 0.08, end: 0),
            const SizedBox(height: 20),
            GradientCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Conta',
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        AuthService.instance.currentUser?.email ?? 'Sem email',
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: AppColors.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 16),
                      SizedBox(
                        width: double.infinity,
                        child: OutlinedButton.icon(
                          onPressed: () => _confirmSignOut(context),
                          style: OutlinedButton.styleFrom(
                            side: BorderSide(
                              color: Colors.redAccent.withValues(alpha: 0.5),
                            ),
                            foregroundColor: Colors.redAccent,
                            padding: const EdgeInsets.symmetric(vertical: 16),
                          ),
                          icon: Icon(
                            PhosphorIcons.signOut(PhosphorIconsStyle.bold),
                          ),
                          label: const Text('Sair da conta'),
                        ),
                      ),
                    ],
                  ),
                )
                .animate()
                .fadeIn(delay: 280.ms, duration: 420.ms)
                .slideY(begin: 0.08, end: 0),
          ],
        );
      },
    );
  }
}

class _ProfileRow extends StatelessWidget {
  const _ProfileRow({
    required this.label,
    required this.value,
    this.isLast = false,
    this.onTap,
  });

  final String label;
  final String value;
  final bool isLast;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: isLast ? 0 : 18),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 92,
              child: Text(label, style: Theme.of(context).textTheme.bodyMedium),
            ),
            Expanded(
              child: Text(value, style: Theme.of(context).textTheme.bodyLarge),
            ),
            Icon(
              PhosphorIcons.pencilSimpleLine(PhosphorIconsStyle.bold),
              size: 18,
              color: AppColors.textSecondary,
            ),
          ],
        ),
      ),
    );
  }
}

class _ProfileTextField extends StatelessWidget {
  const _ProfileTextField({
    required this.label,
    required this.controller,
    this.keyboardType,
    this.minLines = 1,
  });

  final String label;
  final TextEditingController controller;
  final TextInputType? keyboardType;
  final int minLines;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextField(
        controller: controller,
        keyboardType: keyboardType,
        minLines: minLines,
        maxLines: minLines == 1 ? 1 : 3,
        decoration: InputDecoration(labelText: label),
      ),
    );
  }
}

class _SettingsTile extends StatelessWidget {
  const _SettingsTile({
    required this.icon,
    required this.title,
    required this.subtitle,
  });

  final IconData icon;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: Row(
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
        ],
      ),
    );
  }
}
