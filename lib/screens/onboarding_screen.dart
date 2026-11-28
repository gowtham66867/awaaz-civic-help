import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:speech_to_text/speech_to_text.dart' as speech;

import '../services/notification_service.dart';
import '../services/wellness_store.dart';

const _bg = Color(0xFF04120E);
const _surface = Color(0xFF0A1F17);
const _field = Color(0xFF0F2D1F);
const _teal = Color(0xFF1D9E75);
const _tealText = Color(0xFF5DCAA5);
const _darkText = Color(0xFF04342C);
const _gold = Color(0xFFE8C66A);

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final _messages = <ChatMessage>[];
  final _userData = <String, dynamic>{};
  final _inputController = TextEditingController();
  final _scrollController = ScrollController();
  final _speech = speech.SpeechToText();
  final _selectedMulti = <String>{};

  int _currentStep = 0;
  bool _isTyping = false;
  bool _isListening = false;
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    _loadProgress();
  }

  @override
  void dispose() {
    _inputController.dispose();
    _scrollController.dispose();
    _speech.stop();
    super.dispose();
  }

  Future<void> _loadProgress() async {
    final prefs = await SharedPreferences.getInstance();
    final dataJson = prefs.getString('aayuOnboardingData');
    final messagesJson = prefs.getString('aayuOnboardingMessages');
    _currentStep = prefs.getInt('aayuOnboardingStep') ?? 0;

    if (dataJson != null) {
      final restored = jsonDecode(dataJson) as Map<String, dynamic>;
      _userData.addAll(restored);
    }
    if (messagesJson != null) {
      final restored = jsonDecode(messagesJson) as List<dynamic>;
      _messages.addAll(
          restored.map((e) => ChatMessage.fromJson(e as Map<String, dynamic>)));
    }

    setState(() => _loaded = true);
    if (_messages.isEmpty) {
      _queueBotForCurrentStep();
    }
  }

  Future<void> _saveProgress() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('aayuOnboardingStep', _currentStep);
    await prefs.setString('aayuOnboardingData', jsonEncode(_userData));
    await prefs.setString(
      'aayuOnboardingMessages',
      jsonEncode(_messages.map((m) => m.toJson()).toList()),
    );
  }

  void _queueBotForCurrentStep() {
    _showBotMessage(_botTextForStep(_currentStep));
  }

  Future<void> _showBotMessage(String text) async {
    setState(() => _isTyping = true);
    _scrollToBottom();
    await Future.delayed(const Duration(milliseconds: 900));
    if (!mounted) return;
    setState(() {
      _isTyping = false;
      _messages.add(ChatMessage.bot(text));
    });
    await _saveProgress();
    _scrollToBottom();
  }

  void _submitText() {
    if (!_isTextStep || _isTyping) return;
    final text = _inputController.text.trim();
    if (text.isEmpty) return;
    _inputController.clear();
    _handleAnswer(label: text, value: text);
  }

  void _handleAnswer({required String label, required dynamic value}) {
    if (_currentStep >= 7 || _isTyping) return;
    setState(() {
      _messages.add(ChatMessage.user(label));
      _storeAnswer(value, label);
      _currentStep++;
      _selectedMulti.clear();
    });
    _saveProgress();
    _scrollToBottom();
    Future.delayed(const Duration(milliseconds: 500), () {
      if (mounted) _queueBotForCurrentStep();
    });
  }

  void _storeAnswer(dynamic value, String label) {
    switch (_currentStep) {
      case 0:
        _userData['name'] = label;
        return;
      case 1:
        _userData['condition'] = value;
        _userData['conditionLabel'] = label;
        return;
      case 2:
        _userData['duration'] = value;
        _userData['durationLabel'] = label;
        return;
      case 3:
        _userData['baseline'] = value;
        _userData['baselineLabel'] = label;
        return;
      case 5:
        _userData['commitment'] = value;
        _userData['commitmentLabel'] = label;
        return;
      case 6:
        _userData['goal'] = value;
        _userData['goalLabel'] = label;
        return;
    }
  }

  void _toggleMulti(ChipOption option) {
    setState(() {
      if (_selectedMulti.contains(option.label)) {
        _selectedMulti.remove(option.label);
      } else {
        _selectedMulti.add(option.label);
      }
    });
  }

  void _completeMulti() {
    if (_selectedMulti.isEmpty || _isTyping) return;
    final selected = _selectedMulti.toList();
    _userData['tried'] = selected;
    _userData['triedLabel'] = selected.join(', ');
    _handleAnswer(label: selected.join(', '), value: selected);
  }

  Future<void> _startVoiceInput() async {
    if (_currentStep != 0 || _isTyping) return;
    final available = await _speech.initialize();
    if (!available) return;
    setState(() => _isListening = true);
    _speech.listen(
      listenOptions: speech.SpeechListenOptions(
        listenFor: const Duration(seconds: 8),
      ),
      onResult: (result) {
        _inputController.text = result.recognizedWords;
        if (result.finalResult && result.recognizedWords.trim().isNotEmpty) {
          setState(() => _isListening = false);
          _speech.stop();
          _submitText();
        }
      },
    );
  }

  Future<void> _completeSignup(String method) async {
    final now = DateTime.now();
    _userData['signup_method'] = method;
    _userData['onboarding_completed_at'] = now.toIso8601String();
    _userData['program'] = {
      'condition': _userData['condition'],
      'week': 1,
      'day': 1,
      'start_date': now.toIso8601String().split('T').first,
    };

    WellnessStore.shared.completeAayuOnboarding(_userData);
    if (!kIsWeb) {
      await NotificationService.shared.requestPermissions();
      await NotificationService.shared.scheduleDailyReminders();
      await NotificationService.shared.scheduleBedtimeReminder(
        WellnessStore.shared.suggestedBedtime(),
      );
    }

    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('aayuOnboardingStep');
    await prefs.remove('aayuOnboardingData');
    await prefs.remove('aayuOnboardingMessages');
  }

  void _scrollToBottom() {
    Future.delayed(const Duration(milliseconds: 100), () {
      if (!_scrollController.hasClients) return;
      _scrollController.animateTo(
        _scrollController.position.maxScrollExtent,
        duration: const Duration(milliseconds: 260),
        curve: Curves.easeOut,
      );
    });
  }

  bool get _isTextStep => _currentStep == 0;
  bool get _showSummary => _currentStep >= 7 && _messages.isNotEmpty;

  @override
  Widget build(BuildContext context) {
    if (!_loaded) {
      return const Scaffold(
        backgroundColor: _bg,
        body: Center(child: CircularProgressIndicator(color: _teal)),
      );
    }

    return PopScope(
      canPop: false,
      child: Scaffold(
        backgroundColor: _bg,
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 760),
              child: Column(
                children: [
                  _Header(progress: (_currentStep + 1).clamp(1, 8) / 8),
                  Expanded(
                    child: ListView.builder(
                      controller: _scrollController,
                      padding: const EdgeInsets.symmetric(
                          horizontal: 16, vertical: 18),
                      itemCount: _messages.length + (_isTyping ? 1 : 0) + 1,
                      itemBuilder: (context, index) {
                        if (index < _messages.length) {
                          return _MessageBubble(message: _messages[index]);
                        }
                        if (_isTyping && index == _messages.length) {
                          return const _TypingBubble();
                        }
                        return _StepInteraction(
                          step: _currentStep,
                          userData: _userData,
                          selectedMulti: _selectedMulti,
                          onChip: (option) => _currentStep == 4
                              ? _toggleMulti(option)
                              : _handleAnswer(
                                  label: option.label,
                                  value: option.value,
                                ),
                          onMultiDone: _completeMulti,
                          onSignup: _completeSignup,
                          showSummary: _showSummary,
                          disabled: _isTyping,
                        );
                      },
                    ),
                  ),
                  _InputBar(
                    controller: _inputController,
                    enabled: _isTextStep && !_isTyping,
                    placeholder: _isTextStep
                        ? 'Type your answer...'
                        : 'Tap a choice above...',
                    showMic: _currentStep == 0,
                    isListening: _isListening,
                    onMic: _startVoiceInput,
                    onSubmit: _submitText,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  String _botTextForStep(int step) {
    final name = _userData['name'] as String? ?? 'there';
    final condition = _userData['condition'] as String?;
    final conditionLabel = _userData['conditionLabel'] as String? ?? 'health';
    switch (step) {
      case 0:
        return "Hi there! I'm Aayu, your personal health coach.\n\nI'm here to help you reverse your condition - naturally, with science-backed daily guidance.\n\nBefore we start, can I ask your name?";
      case 1:
        return "Nice to meet you, $name! I work with people managing serious health conditions - and I've seen real reversals happen.\n\nWhat brings you here today?";
      case 2:
        return _durationPrompt(condition, name);
      case 3:
        return _baselinePrompt(condition);
      case 4:
        return "$name, what have you already tried to manage your $conditionLabel? Select all that apply - I want to understand what has not worked so we do not repeat it.";
      case 5:
        return "I love that you've been trying, $name. The missing piece for most people is daily, personalised guidance - not generic advice.\n\nHow much time can you give to your health each day?";
      case 6:
        return _goalPrompt(condition, name);
      default:
        Future.delayed(const Duration(milliseconds: 500), _scrollToBottom);
        return "$name, I have everything I need to build your personalised reversal plan.\n\nHere's what I've captured:";
    }
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.progress});

  final double progress;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
      decoration: const BoxDecoration(
        color: _bg,
        border: Border(bottom: BorderSide(color: Color(0x3327B58A))),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: _surface,
                  border: Border.all(color: _teal, width: 1.5),
                ),
                child: const Icon(Icons.eco_rounded, color: _tealText),
              ),
              const SizedBox(width: 12),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Aayu',
                        style: TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w700,
                            fontSize: 18)),
                    SizedBox(height: 2),
                    Text('Online now',
                        style: TextStyle(color: _tealText, fontSize: 12)),
                  ],
                ),
              ),
              const Icon(Icons.more_horiz_rounded, color: _tealText),
            ],
          ),
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(99),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 3,
              color: _teal,
              backgroundColor: _field,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            _stageLabel(progress),
            style: const TextStyle(color: Color(0xB35DCAA5), fontSize: 11),
          ),
        ],
      ),
    );
  }
}

class _MessageBubble extends StatelessWidget {
  const _MessageBubble({required this.message});

  final ChatMessage message;

  @override
  Widget build(BuildContext context) {
    final isBot = message.type == ChatMessageType.bot;
    return Align(
      alignment: isBot ? Alignment.centerLeft : Alignment.centerRight,
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        constraints:
            BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * 0.78),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: isBot ? _surface : _teal,
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(16),
            topRight: const Radius.circular(16),
            bottomLeft: Radius.circular(isBot ? 4 : 16),
            bottomRight: Radius.circular(isBot ? 16 : 4),
          ),
          border: isBot ? Border.all(color: _teal, width: 0.5) : null,
        ),
        child: Text(
          message.text,
          style: TextStyle(
            color: isBot ? Colors.white : _darkText,
            height: 1.35,
            fontWeight: isBot ? FontWeight.w500 : FontWeight.w700,
          ),
        ),
      ),
    );
  }
}

class _TypingBubble extends StatefulWidget {
  const _TypingBubble();

  @override
  State<_TypingBubble> createState() => _TypingBubbleState();
}

class _TypingBubbleState extends State<_TypingBubble>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          color: _surface,
          border: Border.all(color: _teal, width: 0.5),
          borderRadius: const BorderRadius.only(
            topLeft: Radius.circular(16),
            topRight: Radius.circular(16),
            bottomLeft: Radius.circular(4),
            bottomRight: Radius.circular(16),
          ),
        ),
        child: AnimatedBuilder(
          animation: _controller,
          builder: (context, _) => Row(
            mainAxisSize: MainAxisSize.min,
            children: List.generate(3, (i) {
              final phase = (_controller.value + i * 0.18) % 1;
              return Container(
                width: 7,
                height: 7,
                margin: const EdgeInsets.symmetric(horizontal: 3),
                decoration: BoxDecoration(
                  color: _tealText.withValues(alpha: phase < 0.5 ? 1 : 0.35),
                  shape: BoxShape.circle,
                ),
              );
            }),
          ),
        ),
      ),
    );
  }
}

class _StepInteraction extends StatelessWidget {
  const _StepInteraction({
    required this.step,
    required this.userData,
    required this.selectedMulti,
    required this.onChip,
    required this.onMultiDone,
    required this.onSignup,
    required this.showSummary,
    required this.disabled,
  });

  final int step;
  final Map<String, dynamic> userData;
  final Set<String> selectedMulti;
  final ValueChanged<ChipOption> onChip;
  final VoidCallback onMultiDone;
  final ValueChanged<String> onSignup;
  final bool showSummary;
  final bool disabled;

  @override
  Widget build(BuildContext context) {
    if (disabled) return const SizedBox(height: 4);
    if (showSummary) {
      return _SummaryAndSignup(userData: userData, onSignup: onSignup);
    }
    if (step == 0) return const SizedBox(height: 4);

    final options = _optionsForStep(step, userData['condition'] as String?);
    final showSkip = step >= 2 && step <= 6;
    final allOptions = [
      ...options,
      if (showSkip) const ChipOption('Skip for now', null),
    ];

    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        ...allOptions.map(
          (option) => _ChoicePill(
            option: option,
            selected: selectedMulti.contains(option.label),
            onTap: () => onChip(option),
          ),
        ),
        if (step == 4 && selectedMulti.isNotEmpty)
          _ChoicePill(
            option: const ChipOption('Done', 'done'),
            selected: true,
            gold: true,
            onTap: onMultiDone,
          ),
      ],
    );
  }
}

class _ChoicePill extends StatelessWidget {
  const _ChoicePill({
    required this.option,
    required this.selected,
    required this.onTap,
    this.gold = false,
  });

  final ChipOption option;
  final bool selected;
  final bool gold;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final fill = gold ? _gold : _teal;
    return OutlinedButton(
      key: Key('aayu_chip_${option.label}'),
      onPressed: onTap,
      style: OutlinedButton.styleFrom(
        backgroundColor: selected ? fill : _surface,
        side: BorderSide(color: gold ? _gold : _teal),
        foregroundColor: selected ? _darkText : (gold ? _gold : _tealText),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      ),
      child: Text(option.label),
    );
  }
}

class _SummaryAndSignup extends StatelessWidget {
  const _SummaryAndSignup({required this.userData, required this.onSignup});

  final Map<String, dynamic> userData;
  final ValueChanged<String> onSignup;

  @override
  Widget build(BuildContext context) {
    final name = userData['name'] as String? ?? 'Friend';
    final condition = userData['conditionLabel'] as String? ?? '-';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          margin: const EdgeInsets.only(top: 4, bottom: 12),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: _field,
            border: Border.all(color: const Color(0x5527B58A)),
            borderRadius: BorderRadius.circular(16),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Health profile',
                  style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w800,
                      fontSize: 18)),
              const SizedBox(height: 14),
              _SummaryRow('Name', name),
              _SummaryRow('Condition', condition),
              _SummaryRow('Duration', userData['durationLabel'] as String?),
              _SummaryRow('Baseline', userData['baselineLabel'] as String?),
              _SummaryRow(
                  'Daily time', '${userData['commitmentLabel'] ?? '-'} / day'),
              _SummaryRow('Goal', userData['goalLabel'] as String?),
            ],
          ),
        ),
        _MessageBubble(
          message: ChatMessage.bot(
            "Based on what you've told me, $name, I'm building your personalised $condition reversal program right now.\n\nCreate your free account to unlock it - takes 10 seconds.",
          ),
        ),
        FilledButton.icon(
          onPressed: () => onSignup('google'),
          icon: const Icon(Icons.g_mobiledata_rounded),
          label: const Text('Continue with Google'),
          style: FilledButton.styleFrom(
            backgroundColor: _teal,
            foregroundColor: _darkText,
            padding: const EdgeInsets.symmetric(vertical: 14),
          ),
        ),
        const SizedBox(height: 10),
        OutlinedButton.icon(
          onPressed: () => onSignup('phone'),
          icon: const Icon(Icons.phone_rounded),
          label: const Text('Continue with Phone'),
          style: OutlinedButton.styleFrom(
            foregroundColor: _tealText,
            side: const BorderSide(color: _teal),
            padding: const EdgeInsets.symmetric(vertical: 14),
          ),
        ),
        const SizedBox(height: 10),
        TextButton(
          onPressed: () => onSignup('email'),
          child: const Text('Use email instead',
              style: TextStyle(color: _tealText)),
        ),
      ],
    );
  }
}

class _SummaryRow extends StatelessWidget {
  const _SummaryRow(this.label, this.value);

  final String label;
  final String? value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          SizedBox(
            width: 96,
            child:
                Text(label, style: const TextStyle(color: Color(0xAAFFFFFF))),
          ),
          Expanded(
            child: Text(
              value == null || value!.isEmpty ? '-' : value!,
              style: const TextStyle(
                  color: Colors.white, fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }
}

class _InputBar extends StatelessWidget {
  const _InputBar({
    required this.controller,
    required this.enabled,
    required this.placeholder,
    required this.showMic,
    required this.isListening,
    required this.onMic,
    required this.onSubmit,
  });

  final TextEditingController controller;
  final bool enabled;
  final String placeholder;
  final bool showMic;
  final bool isListening;
  final VoidCallback onMic;
  final VoidCallback onSubmit;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
      decoration: const BoxDecoration(
        color: _bg,
        border: Border(top: BorderSide(color: Color(0x3327B58A))),
      ),
      child: Row(
        children: [
          Expanded(
            child: TextField(
              controller: controller,
              enabled: enabled,
              onSubmitted: (_) => onSubmit(),
              style: const TextStyle(color: Colors.white),
              decoration: InputDecoration(
                hintText: placeholder,
                hintStyle: const TextStyle(color: Color(0x885DCAA5)),
                filled: true,
                fillColor: _field,
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(18),
                  borderSide: const BorderSide(color: Color(0x5527B58A)),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(18),
                  borderSide: const BorderSide(color: Color(0x5527B58A)),
                ),
              ),
            ),
          ),
          if (showMic) ...[
            const SizedBox(width: 8),
            IconButton.filled(
              onPressed: enabled ? onMic : null,
              style: IconButton.styleFrom(
                backgroundColor: isListening ? _gold : _field,
                foregroundColor: isListening ? _darkText : _tealText,
              ),
              icon: const Icon(Icons.mic_rounded),
            ),
          ],
          const SizedBox(width: 8),
          IconButton.filled(
            onPressed: enabled ? onSubmit : null,
            style: IconButton.styleFrom(
              backgroundColor: _teal,
              foregroundColor: _darkText,
            ),
            icon: const Icon(Icons.send_rounded),
          ),
        ],
      ),
    );
  }
}

enum ChatMessageType { bot, user }

class ChatMessage {
  const ChatMessage({
    required this.type,
    required this.text,
    required this.timestamp,
  });

  factory ChatMessage.bot(String text) => ChatMessage(
        type: ChatMessageType.bot,
        text: text,
        timestamp: DateTime.now(),
      );

  factory ChatMessage.user(String text) => ChatMessage(
        type: ChatMessageType.user,
        text: text,
        timestamp: DateTime.now(),
      );

  final ChatMessageType type;
  final String text;
  final DateTime timestamp;

  Map<String, dynamic> toJson() => {
        'type': type.name,
        'text': text,
        'timestamp': timestamp.toIso8601String(),
      };

  factory ChatMessage.fromJson(Map<String, dynamic> json) => ChatMessage(
        type:
            json['type'] == 'user' ? ChatMessageType.user : ChatMessageType.bot,
        text: json['text'] as String? ?? '',
        timestamp: DateTime.tryParse(json['timestamp'] as String? ?? '') ??
            DateTime.now(),
      );
}

class ChipOption {
  const ChipOption(this.label, this.value);

  final String label;
  final dynamic value;
}

List<ChipOption> _optionsForStep(int step, String? condition) {
  switch (step) {
    case 1:
      return const [
        ChipOption('Type 2 diabetes', 'diabetes'),
        ChipOption('PCOS / PCOD', 'pcos'),
        ChipOption('Thyroid disorder', 'thyroid'),
        ChipOption('Weight loss', 'weight'),
      ];
    case 2:
      return const [
        ChipOption('Just diagnosed', 'new'),
        ChipOption('6 months - 1 year', 'mid'),
        ChipOption('1 - 3 years', 'established'),
        ChipOption('Over 3 years', 'long'),
      ];
    case 3:
      return _baselineOptions(condition);
    case 4:
      return const [
        ChipOption('Diet changes', 'Diet changes'),
        ChipOption('Exercise', 'Exercise'),
        ChipOption('Medication', 'Medication'),
        ChipOption('Supplements', 'Supplements'),
        ChipOption('Nothing yet', 'Nothing yet'),
      ];
    case 5:
      return const [
        ChipOption('5 minutes', 5),
        ChipOption('15 minutes', 15),
        ChipOption('30 minutes', 30),
        ChipOption('1 hour', 60),
      ];
    case 6:
      return _goalOptions(condition);
    default:
      return const [];
  }
}

List<ChipOption> _baselineOptions(String? condition) {
  switch (condition) {
    case 'diabetes':
      return const [
        ChipOption('Below 7%', 'Below 7%'),
        ChipOption('7% - 9%', '7% - 9%'),
        ChipOption('Above 9%', 'Above 9%'),
        ChipOption("Don't know yet", null),
      ];
    case 'pcos':
      return const [
        ChipOption('Under 35 days', 'Under 35 days'),
        ChipOption('35-60 days', '35-60 days'),
        ChipOption('Over 60 days', 'Over 60 days'),
        ChipOption('Very irregular', 'Very irregular'),
      ];
    case 'thyroid':
      return const [
        ChipOption('Under 4 (normal)', 'Under 4'),
        ChipOption('4-10', '4-10'),
        ChipOption('Above 10', 'Above 10'),
        ChipOption("Don't know", null),
      ];
    default:
      return const [
        ChipOption('Under 70 kg', 'Under 70 kg'),
        ChipOption('70-90 kg', '70-90 kg'),
        ChipOption('90-110 kg', '90-110 kg'),
        ChipOption('Above 110 kg', 'Above 110 kg'),
      ];
  }
}

List<ChipOption> _goalOptions(String? condition) {
  switch (condition) {
    case 'diabetes':
      return const [
        ChipOption('HbA1c below 7%', 'hba1c_below_7'),
        ChipOption('Reduce medication', 'reduce_medication'),
        ChipOption('More energy daily', 'energy'),
        ChipOption('Full reversal', 'full_reversal'),
      ];
    case 'pcos':
      return const [
        ChipOption('Regular cycle', 'regular_cycle'),
        ChipOption('Reduce symptoms', 'reduce_symptoms'),
        ChipOption('Lose weight', 'lose_weight'),
        ChipOption('Improve fertility', 'fertility'),
      ];
    case 'thyroid':
      return const [
        ChipOption('TSH in normal range', 'normal_tsh'),
        ChipOption('More energy', 'energy'),
        ChipOption('Weight management', 'weight_management'),
        ChipOption('Reduce medication', 'reduce_medication'),
      ];
    default:
      return const [
        ChipOption('Lose 5% body weight', 'lose_5_percent'),
        ChipOption('Lose 10+ kg', 'lose_10kg'),
        ChipOption('Fit into old clothes', 'old_clothes'),
        ChipOption('Better energy & health', 'energy_health'),
      ];
  }
}

String _durationPrompt(String? condition, String name) {
  switch (condition) {
    case 'diabetes':
      return "Diabetes is tough - but type 2 is reversible for most people with the right approach.\n\nHow long have you been managing it, $name?";
    case 'pcos':
      return "PCOS affects so many women and most feel completely alone in it.\n\nHow long have you been dealing with symptoms?";
    case 'thyroid':
      return "Thyroid issues are often misunderstood and under-treated.\n\nHow long have you been managing your thyroid?";
    default:
      return "Weight is deeply personal, and I'll never judge - only support.\n\nHow long have you been on this journey?";
  }
}

String _baselinePrompt(String? condition) {
  switch (condition) {
    case 'diabetes':
      return 'To track your progress properly, do you know your last HbA1c reading?\n\nThe key number for diabetes - on any blood test.';
    case 'pcos':
      return 'To track your improvement, how long is your average menstrual cycle right now?';
    case 'thyroid':
      return 'Do you know your last TSH reading?\n\nFound on any thyroid blood test.';
    default:
      return "To build your personalised plan, what's your current weight approximately?";
  }
}

String _goalPrompt(String? condition, String name) {
  switch (condition) {
    case 'diabetes':
      return 'One last thing - what does success look like for you in 90 days, $name?';
    case 'pcos':
      return 'What does success look like for you in the next 4 months, $name?';
    case 'thyroid':
      return 'What would a win look like for you in the next 6 months, $name?';
    default:
      return 'What does success look like for you in 3 months, $name?';
  }
}

String _stageLabel(double progress) {
  final step = (progress * 8).ceil().clamp(1, 8);
  return 'Exchange $step of 8';
}
