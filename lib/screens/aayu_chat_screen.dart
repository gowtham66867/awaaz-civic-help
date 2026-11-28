import 'package:flutter/material.dart';

import '../services/aayu_program_service.dart';
import '../services/wellness_store.dart';
import 'premium_screen.dart';

class AayuChatScreen extends StatefulWidget {
  const AayuChatScreen({super.key});

  @override
  State<AayuChatScreen> createState() => _AayuChatScreenState();
}

class _AayuChatScreenState extends State<AayuChatScreen> {
  final _controller = TextEditingController();
  final _scrollController = ScrollController();
  final _messages = <_CoachMessage>[];
  bool _typing = false;

  @override
  void initState() {
    super.initState();
    final store = WellnessStore.shared;
    final plan = AayuProgramService.todayPlan(store);
    _messages.add(_CoachMessage.bot(
      'Welcome to your first day, ${store.profileName.isEmpty ? "Friend" : store.profileName}! Your ${plan.conditionLabel} program is ready.\n\n${plan.coachMessage}',
    ));
  }

  @override
  void dispose() {
    _controller.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _send(String text) async {
    final clean = text.trim();
    if (clean.isEmpty || _typing) return;
    _controller.clear();
    setState(() {
      _messages.add(_CoachMessage.user(clean));
      _typing = true;
    });
    _scrollToBottom();
    await Future.delayed(const Duration(milliseconds: 700));
    if (!mounted) return;
    final reply = AayuProgramService.coachReply(
      store: WellnessStore.shared,
      userMessage: clean,
    );
    setState(() {
      _typing = false;
      _messages.add(_CoachMessage.bot(reply));
    });
    _scrollToBottom();
  }

  void _scrollToBottom() {
    Future.delayed(const Duration(milliseconds: 100), () {
      if (!_scrollController.hasClients) return;
      _scrollController.animateTo(
        _scrollController.position.maxScrollExtent,
        duration: const Duration(milliseconds: 240),
        curve: Curves.easeOut,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ListenableBuilder(
      listenable: WellnessStore.shared,
      builder: (context, _) {
        final store = WellnessStore.shared;
        final plan = AayuProgramService.todayPlan(store);
        return Scaffold(
          appBar: AppBar(
            title: const Text('Aayu Coach'),
            actions: [
              IconButton(tooltip:'Aayu Premium', icon:const Icon(Icons.auto_awesome),
                onPressed:() => Navigator.of(context).push(MaterialPageRoute<void>(builder:(_) => const PremiumScreen()))),
              Padding(
                padding: const EdgeInsets.only(right: 12),
                child: Center(
                  child: Text(
                    '${store.todayReadiness.status} ${store.todayReadiness.score}',
                    style: theme.textTheme.labelLarge
                        ?.copyWith(color: theme.colorScheme.primary),
                  ),
                ),
              )
            ],
          ),
          body: Column(
            children: [
              _PlanStrip(plan: plan),
              Expanded(
                child: ListView.builder(
                  controller: _scrollController,
                  padding: const EdgeInsets.all(16),
                  itemCount: _messages.length + (_typing ? 1 : 0),
                  itemBuilder: (context, index) {
                    if (index == _messages.length) {
                      return const _TypingBubble();
                    }
                    return _MessageBubble(message: _messages[index]);
                  },
                ),
              ),
              _QuickPrompts(onPrompt: _send),
              _InputBar(controller: _controller, onSend: _send),
            ],
          ),
        );
      },
    );
  }
}

class _PlanStrip extends StatelessWidget {
  const _PlanStrip({required this.plan});

  final AayuProgramDay plan;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
      color: theme.colorScheme.secondaryContainer,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('${plan.title} · ${plan.conditionLabel}',
            style: theme.textTheme.titleSmall?.copyWith(
                color: theme.colorScheme.onSecondaryContainer,
                fontWeight: FontWeight.w800)),
        const SizedBox(height: 4),
        Text(plan.focus,
            style: theme.textTheme.bodySmall
                ?.copyWith(color: theme.colorScheme.onSecondaryContainer)),
      ]),
    );
  }
}

class _QuickPrompts extends StatelessWidget {
  const _QuickPrompts({required this.onPrompt});

  final ValueChanged<String> onPrompt;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
      child: Row(children: [
        _PromptChip('What is my plan today?', onPrompt),
        _PromptChip('What should I eat?', onPrompt),
        _PromptChip('I feel tired', onPrompt),
      ]),
    );
  }
}

class _PromptChip extends StatelessWidget {
  const _PromptChip(this.label, this.onPrompt);

  final String label;
  final ValueChanged<String> onPrompt;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: ActionChip(
        avatar: const Icon(Icons.auto_awesome_rounded, size: 16),
        label: Text(label),
        onPressed: () => onPrompt(label),
      ),
    );
  }
}

class _InputBar extends StatelessWidget {
  const _InputBar({required this.controller, required this.onSend});

  final TextEditingController controller;
  final ValueChanged<String> onSend;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
        child: Row(children: [
          Expanded(
            child: TextField(
              controller: controller,
              minLines: 1,
              maxLines: 4,
              textInputAction: TextInputAction.send,
              onSubmitted: onSend,
              decoration: const InputDecoration(
                hintText: 'Ask Aayu...',
                border: OutlineInputBorder(),
              ),
            ),
          ),
          const SizedBox(width: 8),
          IconButton.filled(
            onPressed: () => onSend(controller.text),
            icon: const Icon(Icons.send_rounded),
          ),
        ]),
      ),
    );
  }
}

class _MessageBubble extends StatelessWidget {
  const _MessageBubble({required this.message});

  final _CoachMessage message;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isBot = message.isBot;
    return Align(
      alignment: isBot ? Alignment.centerLeft : Alignment.centerRight,
      child: Container(
        constraints:
            BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * 0.78),
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: isBot
              ? theme.colorScheme.surfaceContainerHighest
              : theme.colorScheme.primaryContainer,
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(16),
            topRight: const Radius.circular(16),
            bottomLeft: Radius.circular(isBot ? 4 : 16),
            bottomRight: Radius.circular(isBot ? 16 : 4),
          ),
        ),
        child: Text(
          message.text,
          style: theme.textTheme.bodyMedium?.copyWith(height: 1.35),
        ),
      ),
    );
  }
}

class _TypingBubble extends StatelessWidget {
  const _TypingBubble();

  @override
  Widget build(BuildContext context) {
    return const Align(
      alignment: Alignment.centerLeft,
      child: Padding(
        padding: EdgeInsets.only(bottom: 10),
        child: Chip(
          avatar: SizedBox(
            width: 14,
            height: 14,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
          label: Text('Aayu is thinking'),
        ),
      ),
    );
  }
}

class _CoachMessage {
  const _CoachMessage({required this.text, required this.isBot});

  factory _CoachMessage.bot(String text) =>
      _CoachMessage(text: text, isBot: true);
  factory _CoachMessage.user(String text) =>
      _CoachMessage(text: text, isBot: false);

  final String text;
  final bool isBot;
}
