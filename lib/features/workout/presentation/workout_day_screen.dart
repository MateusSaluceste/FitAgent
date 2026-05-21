import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../models/workout_day_plan.dart';

class WorkoutDayScreen extends StatefulWidget {
  const WorkoutDayScreen({
    super.key,
    required this.plan,
    required this.onSave,
  });

  final WorkoutDayPlan plan;
  final ValueChanged<WorkoutDayPlan> onSave;

  @override
  State<WorkoutDayScreen> createState() => _WorkoutDayScreenState();
}

class _WorkoutDayScreenState extends State<WorkoutDayScreen> {
  late final TextEditingController _titleController;
  late final TextEditingController _focusController;
  late final TextEditingController _cardioController;
  late final TextEditingController _notesController;
  late final TextEditingController _exercisesController;
  bool _dirty = false;

  @override
  void initState() {
    super.initState();
    _titleController = TextEditingController(text: widget.plan.title);
    _focusController = TextEditingController(text: widget.plan.focus);
    _cardioController = TextEditingController(text: widget.plan.cardio);
    _notesController = TextEditingController(text: widget.plan.notes);
    _exercisesController =
        TextEditingController(text: widget.plan.exercises.join('\n'));

    for (final controller in [
      _titleController,
      _focusController,
      _cardioController,
      _notesController,
      _exercisesController,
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
    _focusController.dispose();
    _cardioController.dispose();
    _notesController.dispose();
    _exercisesController.dispose();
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
          'Voce fez mudancas nesse dia. Tem certeza que quer sair sem salvar?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Continuar editando'),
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
        title: const Text('Salvar treino do dia?'),
        content: Text(
          'Deseja salvar as alteracoes do treino de ${widget.plan.day.label.toLowerCase()}?',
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
        focus: _focusController.text.trim(),
        cardio: _cardioController.text.trim(),
        notes: _notesController.text.trim(),
        exercises: _exercisesController.text
            .split('\n')
            .map((line) => line.trim())
            .where((line) => line.isNotEmpty)
            .toList(),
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
              decoration: const InputDecoration(labelText: 'Nome do treino'),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _focusController,
              decoration: const InputDecoration(labelText: 'Foco do dia'),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _cardioController,
              decoration: const InputDecoration(labelText: 'Cardio'),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _exercisesController,
              minLines: 5,
              maxLines: 8,
              decoration: const InputDecoration(
                labelText: 'Exercicios',
                hintText: 'Um exercicio por linha. Ex: Supino reto - 4x10',
              ),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _notesController,
              minLines: 3,
              maxLines: 5,
              decoration: const InputDecoration(labelText: 'Observacoes e ajustes'),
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
                child: const Text('Salvar treino do dia'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
