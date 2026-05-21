import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/services/coach_api_service.dart';
import '../../../core/services/supabase_data_service.dart';
import '../../../core/widgets/calorie_estimate_sheet.dart';
import '../../../core/theme/app_colors.dart';
import '../../../data/mock_data.dart';
import '../../../models/chat_message.dart';

class ChatScreen extends StatefulWidget {
  const ChatScreen({super.key});

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final List<ChatMessage> _messages = [...MockData.chatMessages];
  final TextEditingController _controller = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  final CoachApiService _coachApiService = CoachApiService();
  final SupabaseDataService _dataService = SupabaseDataService();
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _loadPersistedHistory();
    SchedulerBinding.instance.addPostFrameCallback((_) => _scrollToBottom());
  }

  @override
  void dispose() {
    _controller.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _sendMessage() async {
    final message = _controller.text.trim();
    if (message.isEmpty || _isLoading) return;
    final userId = Supabase.instance.client.auth.currentUser?.id;

    setState(() {
      _messages.add(ChatMessage.user(message, 'Agora'));
      _controller.clear();
      _isLoading = true;
    });
    _scrollToBottom();
    if (userId != null) {
      await _dataService.saveChatMessage(
        userId: userId,
        role: 'user',
        content: message,
      );
    }

    try {
      final reply = await _coachApiService.sendChatMessage(
        message: message,
        history: _messages,
      );

      if (!mounted) return;
      setState(() {
        _messages.add(ChatMessage.agent(reply, 'Agora'));
      });
      if (userId != null) {
        await _dataService.saveChatMessage(
          userId: userId,
          role: 'assistant',
          content: reply,
        );
      }
    } catch (error, stack) {
      debugPrint('Chat send failed: $error\n$stack');
      if (!mounted) return;
      setState(() {
        _messages.add(
          ChatMessage.agent(
            'Nao consegui responder agora. Detalhe: $error\n\nConfira se o backend esta no ar em localhost:3000 e com a OPENAI_API_KEY configurada.',
            'Agora',
          ),
        );
      });
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
        _scrollToBottom();
      }
    }
  }

  void _scrollToBottom() {
    SchedulerBinding.instance.addPostFrameCallback((_) {
      if (!_scrollController.hasClients) return;
      _scrollController.animateTo(
        _scrollController.position.maxScrollExtent + 140,
        duration: const Duration(milliseconds: 280),
        curve: Curves.easeOutCubic,
      );
    });
  }

  Future<void> _loadPersistedHistory() async {
    final userId = Supabase.instance.client.auth.currentUser?.id;
    if (userId == null) return;

    try {
      final history = await _dataService.loadChatHistory(userId);
      if (!mounted || history.isEmpty) return;
      setState(() {
        _messages
          ..clear()
          ..addAll(
            history.map((item) {
              final role = item['role'] as String? ?? 'assistant';
              final content = item['content'] as String? ?? '';
              return role == 'user'
                  ? ChatMessage.user(content, 'Salvo')
                  : ChatMessage.agent(content, 'Salvo');
            }),
          );
      });
      _scrollToBottom();
    } catch (error) {
      debugPrint('Chat history load failed: $error');
    }
  }

  Future<void> _openCalorieEstimator() async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.backgroundSoft,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (context) => const CalorieEstimateSheet(),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 20, 24, 8),
          child: Row(
            children: [
              Container(
                width: 54,
                height: 54,
                decoration: BoxDecoration(
                  gradient: AppColors.primaryGradient,
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Icon(
                  PhosphorIcons.waveform(PhosphorIconsStyle.bold),
                  color: AppColors.background,
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Coach Atlas', style: Theme.of(context).textTheme.titleLarge),
                    const SizedBox(height: 4),
                    Text(
                      'Online e ajustando treino em tempo real',
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Calcular calorias',
                onPressed: _openCalorieEstimator,
                icon: Icon(
                  PhosphorIcons.cameraPlus(PhosphorIconsStyle.bold),
                  color: AppColors.textPrimary,
                ),
              ),
            ],
          ),
        ).animate().fadeIn(duration: 350.ms).slideX(begin: -0.04, end: 0),
        Expanded(
          child: ListView.separated(
            controller: _scrollController,
            padding: const EdgeInsets.fromLTRB(24, 18, 24, 24),
            itemBuilder: (context, index) {
              final message = _messages[index];
              return Align(
                alignment:
                    message.isUser ? Alignment.centerRight : Alignment.centerLeft,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 310),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 260),
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      gradient: message.isUser
                          ? const LinearGradient(
                              colors: [AppColors.accent, Color(0xFF6D5EFF)],
                            )
                          : AppColors.cardGradient,
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(
                        color: message.isUser
                            ? AppColors.accent.withValues(alpha: 0.3)
                            : AppColors.border,
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (!message.isUser)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: Text(
                              'FitAgent',
                              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                    color: AppColors.accentAlt,
                                    fontWeight: FontWeight.w700,
                                  ),
                            ),
                          ),
                        Text(message.text, style: Theme.of(context).textTheme.bodyLarge),
                        const SizedBox(height: 10),
                        Text(
                          message.time,
                          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                fontSize: 12,
                                color: message.isUser
                                    ? AppColors.textPrimary.withValues(alpha: 0.75)
                                    : AppColors.textSecondary,
                              ),
                        ),
                      ],
                    ),
                  )
                      .animate()
                      .fadeIn(
                        delay: Duration(milliseconds: 50 * index),
                        duration: 240.ms,
                      )
                      .slideY(begin: 0.06, end: 0),
                ),
              );
            },
            separatorBuilder: (context, index) => const SizedBox(height: 14),
            itemCount: _messages.length,
          ),
        ),
        Container(
          margin: const EdgeInsets.fromLTRB(20, 0, 20, 24),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: AppColors.surface.withValues(alpha: 0.98),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: AppColors.border),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.18),
                blurRadius: 24,
                offset: const Offset(0, 12),
              ),
            ],
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: TextField(
                  controller: _controller,
                  minLines: 1,
                  maxLines: 4,
                  onSubmitted: (_) => _sendMessage(),
                  decoration: const InputDecoration(
                    hintText: 'Ex: hoje meu ombro esta incomodando',
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                    filled: false,
                    contentPadding: EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 12,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Container(
                decoration: const BoxDecoration(
                  gradient: AppColors.primaryGradient,
                  shape: BoxShape.circle,
                ),
                child: IconButton(
                  onPressed: _isLoading ? null : _sendMessage,
                  icon: _isLoading
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: AppColors.background,
                          ),
                        )
                      : Icon(PhosphorIcons.arrowUp(PhosphorIconsStyle.bold)),
                  color: AppColors.background,
                ),
              ),
            ],
          ),
        ).animate().fadeIn(delay: 150.ms, duration: 320.ms).slideY(begin: 0.08, end: 0),
      ],
    );
  }
}
