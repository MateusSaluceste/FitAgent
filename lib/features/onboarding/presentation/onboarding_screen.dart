import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/gradient_card.dart';
import '../../../core/widgets/pill_chip.dart';
import '../../../models/user_profile.dart';

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key, required this.onComplete});

  final ValueChanged<UserProfile> onComplete;

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController(text: 'Rafael');
  final _weightController = TextEditingController(text: '84');
  final _heightController = TextEditingController(text: '178');
  final _restrictionsController = TextEditingController(
    text: 'Leve sensibilidade no ombro direito',
  );
  String _selectedGoal = 'Hipertrofia';
  String _preferredDivision = 'ABCDE';
  String? _bodyType;
  String _methodology = 'geral';

  @override
  void dispose() {
    _nameController.dispose();
    _weightController.dispose();
    _heightController.dispose();
    _restrictionsController.dispose();
    super.dispose();
  }

  void _submit() {
    if (_formKey.currentState?.validate() ?? false) {
      widget.onComplete(
        UserProfile(
          name: _nameController.text.trim(),
          weightKg: int.tryParse(_weightController.text.trim()) ?? 0,
          heightCm: int.tryParse(_heightController.text.trim()) ?? 0,
          biotype: _bodyType ?? 'Nao informado',
          bodyType: _bodyType,
          goal: _selectedGoal,
          medicalRestrictions: _restrictionsController.text.trim(),
          preferredMethodology: _methodology,
          preferredDivision: _preferredDivision,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 16),
              const PillChip(
                label: 'FitAgent AI',
                color: AppColors.accentAlt,
                textColor: AppColors.textPrimary,
              ),
              const SizedBox(height: 20),
              Text(
                'Seu personal trainer no bolso.',
                style: Theme.of(
                  context,
                ).textTheme.displaySmall?.copyWith(fontSize: 34),
              ),
              const SizedBox(height: 14),
              Text(
                'Treino inteligente. Dieta personalizada. Me conte quem voce e e eu preparo sua experiencia.',
                style: Theme.of(context).textTheme.bodyLarge,
              ),
              const SizedBox(height: 28),
              GradientCard(
                child: Form(
                  key: _formKey,
                  child: Column(
                    children: [
                      TextFormField(
                        controller: _nameController,
                        validator: (value) => value == null || value.isEmpty
                            ? 'Informe seu nome'
                            : null,
                        decoration: const InputDecoration(labelText: 'Nome'),
                      ),
                      const SizedBox(height: 16),
                      Row(
                        children: [
                          Expanded(
                            child: TextFormField(
                              controller: _weightController,
                              keyboardType: TextInputType.number,
                              decoration: const InputDecoration(
                                labelText: 'Peso (kg)',
                              ),
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: TextFormField(
                              controller: _heightController,
                              keyboardType: TextInputType.number,
                              decoration: const InputDecoration(
                                labelText: 'Altura (cm)',
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      DropdownButtonFormField<String>(
                        initialValue: _selectedGoal,
                        decoration: const InputDecoration(
                          labelText: 'Objetivo principal',
                        ),
                        items: const [
                          DropdownMenuItem(
                            value: 'Hipertrofia',
                            child: Text('Hipertrofia'),
                          ),
                          DropdownMenuItem(
                            value: 'Emagrecimento',
                            child: Text('Emagrecimento'),
                          ),
                          DropdownMenuItem(
                            value: 'Condicionamento',
                            child: Text('Condicionamento'),
                          ),
                        ],
                        onChanged: (value) {
                          if (value == null) return;
                          setState(() => _selectedGoal = value);
                        },
                      ),
                      const SizedBox(height: 16),
                      DropdownButtonFormField<String>(
                        initialValue: _bodyType,
                        decoration: const InputDecoration(
                          labelText: 'Seu biotipo corporal',
                        ),
                        items: const [
                          DropdownMenuItem(
                            value: 'ectomorfo',
                            child: Text('Ectomorfo (dificil ganhar massa)'),
                          ),
                          DropdownMenuItem(
                            value: 'mesomorfo',
                            child: Text('Mesomorfo (responde bem ao treino)'),
                          ),
                          DropdownMenuItem(
                            value: 'endomorfo',
                            child: Text('Endomorfo (facilidade para engordar)'),
                          ),
                          DropdownMenuItem(
                            value: 'nao_sei',
                            child: Text('Nao sei / misto'),
                          ),
                        ],
                        onChanged: (value) =>
                            setState(() => _bodyType = value),
                      ),
                      const SizedBox(height: 16),
                      DropdownButtonFormField<String>(
                        initialValue: _methodology,
                        decoration: const InputDecoration(
                          labelText: 'Metodologia de treino',
                        ),
                        items: const [
                          DropdownMenuItem(
                            value: 'cariani',
                            child: Text('Renato Cariani (curto e intenso)'),
                          ),
                          DropdownMenuItem(
                            value: 'muzy',
                            child: Text('Dr. Paulo Muzy (periodizacao)'),
                          ),
                          DropdownMenuItem(
                            value: 'ramon_dino',
                            child: Text('Ramon Dino (classico + avancado)'),
                          ),
                          DropdownMenuItem(
                            value: 'balestrin',
                            child: Text('Julio Balestrin (ABCD natural)'),
                          ),
                          DropdownMenuItem(
                            value: 'geral',
                            child: Text('Sem preferencia'),
                          ),
                        ],
                        onChanged: (value) {
                          if (value == null) return;
                          setState(() => _methodology = value);
                        },
                      ),
                      const SizedBox(height: 16),
                      DropdownButtonFormField<String>(
                        initialValue: _preferredDivision,
                        decoration: const InputDecoration(
                          labelText: 'Divisao de treino preferida',
                        ),
                        items: const [
                          DropdownMenuItem(
                            value: 'FULLBODY',
                            child: Text('Full Body (2-3x/semana)'),
                          ),
                          DropdownMenuItem(
                            value: 'ABC',
                            child: Text('Treino ABC (3x/semana)'),
                          ),
                          DropdownMenuItem(
                            value: 'ABCD',
                            child: Text('Treino ABCD (4x/semana)'),
                          ),
                          DropdownMenuItem(
                            value: 'ABCDE',
                            child: Text('Treino ABCDE (5x/semana)'),
                          ),
                        ],
                        onChanged: (value) {
                          if (value == null) return;
                          setState(() => _preferredDivision = value);
                        },
                      ),
                      const SizedBox(height: 16),
                      TextFormField(
                        controller: _restrictionsController,
                        minLines: 3,
                        maxLines: 4,
                        decoration: const InputDecoration(
                          labelText: 'Restricoes medicas ou dores',
                        ),
                      ),
                      const SizedBox(height: 24),
                      _QuickChoices(
                        title: 'Foco atual',
                        selected: _selectedGoal,
                        onSelected: (value) =>
                            setState(() => _selectedGoal = value),
                        options: const [
                          'Hipertrofia',
                          'Emagrecimento',
                          'Condicionamento',
                        ],
                      ),
                      const SizedBox(height: 24),
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton(
                          onPressed: _submit,
                          style: FilledButton.styleFrom(
                            backgroundColor: AppColors.accentAlt,
                            foregroundColor: AppColors.background,
                            padding: const EdgeInsets.symmetric(vertical: 18),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(20),
                            ),
                          ),
                          child: const Text(
                            'Entrar no FitAgent',
                            style: TextStyle(fontWeight: FontWeight.w700),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _QuickChoices extends StatelessWidget {
  const _QuickChoices({
    required this.title,
    required this.options,
    required this.selected,
    required this.onSelected,
  });

  final String title;
  final List<String> options;
  final String selected;
  final ValueChanged<String> onSelected;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 12),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: options
              .map(
                (option) => InkWell(
                  onTap: () => onSelected(option),
                  borderRadius: BorderRadius.circular(999),
                  child: PillChip(
                    label: option,
                    color: option == selected
                        ? AppColors.accent
                        : AppColors.surfaceHigh,
                  ),
                ),
              )
              .toList(),
        ),
      ],
    );
  }
}
