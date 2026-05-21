import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../models/diet_day_plan.dart';

class DietDayScreen extends StatefulWidget {
  const DietDayScreen({
    super.key,
    required this.plan,
    required this.onSave,
  });

  final DietDayPlan plan;
  final ValueChanged<DietDayPlan> onSave;

  @override
  State<DietDayScreen> createState() => _DietDayScreenState();
}

class _DietDayScreenState extends State<DietDayScreen> {
  late final TextEditingController _titleController;
  late final TextEditingController _caloriesController;
  late final TextEditingController _mealsController;
  late final TextEditingController _notesController;
  bool _dirty = false;

  @override
  void initState() {
    super.initState();
    _titleController = TextEditingController(text: widget.plan.title);
    _caloriesController =
        TextEditingController(text: widget.plan.targetCalories.toString());
    _mealsController = TextEditingController(text: widget.plan.meals.join('\n'));
    _notesController = TextEditingController(text: widget.plan.notes);

    for (final controller in [
      _titleController,
      _caloriesController,
      _mealsController,
      _notesController,
    ]) {
      controller.addListener(() {
        if (!_dirty) {
          setState(() {
            _dirty = true;
          });
        }
      });
    }
  }

  @override
  void dispose() {
    _titleController.dispose();
    _caloriesController.dispose();
    _mealsController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  Future<bool> _confirmDiscardIfNeeded() async {
    if (!_dirty) return true;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: const Text('Descartar alteracoes?'),
        content: const Text(
          'Voce fez mudancas nessa dieta do dia. Tem certeza que quer sair sem salvar?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Continuar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Descartar'),
          ),
        ],
      ),
    );

    return confirmed ?? false;
  }

  Future<void> _save() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: const Text('Salvar dieta do dia?'),
        content: const Text(
          'Tem certeza que quer aplicar as alteracoes desta dieta?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Revisar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Salvar'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    widget.onSave(
      widget.plan.copyWith(
        title: _titleController.text.trim(),
        targetCalories: int.tryParse(_caloriesController.text.trim()) ??
            widget.plan.targetCalories,
        meals: _mealsController.text
            .split('\n')
            .map((line) => line.trim())
            .where((line) => line.isNotEmpty)
            .toList(),
        notes: _notesController.text.trim(),
      ),
    );

    if (!mounted) return;
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) async {
        if (didPop) return;
        final canLeave = await _confirmDiscardIfNeeded();
        if (context.mounted && canLeave) {
          Navigator.pop(context);
        }
      },
      child: Scaffold(
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          title: Text(widget.plan.day.label),
          leading: IconButton(
            onPressed: () async {
              final canLeave = await _confirmDiscardIfNeeded();
              if (context.mounted && canLeave) {
                Navigator.pop(context);
              }
            },
            icon: const Icon(Icons.arrow_back_ios_new_rounded),
          ),
        ),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
          children: [
            TextField(
              controller: _titleController,
              decoration: const InputDecoration(labelText: 'Nome do plano do dia'),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _caloriesController,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Calorias alvo'),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _mealsController,
              minLines: 5,
              maxLines: 8,
              decoration: const InputDecoration(
                labelText: 'Refeicoes',
                hintText: 'Uma refeicao por linha. Ex: 07:30 - ovos, aveia e fruta',
              ),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _notesController,
              minLines: 3,
              maxLines: 5,
              decoration: const InputDecoration(labelText: 'Observacoes e substituicoes'),
            ),
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: _save,
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.accentAlt,
                  foregroundColor: AppColors.background,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                ),
                child: const Text('Salvar dieta do dia'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
