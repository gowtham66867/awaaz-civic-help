import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

const _joinUrl =
    'https://play.google.com/apps/testing/com.wellnessai.wellness_app';
const _playStoreUrl =
    'https://play.google.com/store/apps/details?id=com.wellnessai.wellness_app';

class TesterRecruitmentScreen extends StatelessWidget {
  const TesterRecruitmentScreen({super.key});

  Future<void> _open(BuildContext context, String url) async {
    final opened = await launchUrl(
      Uri.parse(url),
      mode: LaunchMode.externalApplication,
    );
    if (!opened && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not open Google Play.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Scaffold(
      backgroundColor: const Color(0xFFF4F7F5),
      body: SafeArea(
        child: SelectionArea(
          child: CustomScrollView(
            slivers: [
              SliverToBoxAdapter(
                child: _Hero(
                  onJoin: () => _open(context, _joinUrl),
                  onInstall: () => _open(context, _playStoreUrl),
                ),
              ),
              SliverToBoxAdapter(
                child: Container(
                  color: Colors.white,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 24,
                    vertical: 48,
                  ),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 960),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Your 14-day beta checklist',
                            style: Theme.of(context)
                                .textTheme
                                .headlineMedium
                                ?.copyWith(
                                  color: const Color(0xFF123C35),
                                  fontWeight: FontWeight.w800,
                                ),
                          ),
                          const SizedBox(height: 24),
                          const _Steps(),
                          const SizedBox(height: 36),
                          Container(
                            padding: const EdgeInsets.all(20),
                            decoration: BoxDecoration(
                              color: const Color(0xFFEAF5F1),
                              border: Border.all(
                                color: const Color(0xFFB9DACC),
                              ),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Icon(Icons.health_and_safety_outlined,
                                    color: colors.primary),
                                const SizedBox(width: 12),
                                const Expanded(
                                  child: Text(
                                    'Wellness provides educational wellness guidance and is not a substitute for professional medical advice, diagnosis, or treatment.',
                                    style: TextStyle(
                                      color: Color(0xFF31564F),
                                      height: 1.45,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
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

class _Hero extends StatelessWidget {
  const _Hero({required this.onJoin, required this.onInstall});

  final VoidCallback onJoin;
  final VoidCallback onInstall;

  @override
  Widget build(BuildContext context) {
    return Container(
      color: const Color(0xFF08251E),
      padding: const EdgeInsets.fromLTRB(24, 28, 24, 48),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 960),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: Image.asset(
                      'assets/images/app_icon.png',
                      width: 44,
                      height: 44,
                      errorBuilder: (_, __, ___) => const Icon(
                        Icons.favorite_rounded,
                        color: Color(0xFF65D6AA),
                        size: 40,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  const Text(
                    'Wellness Beta',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 54),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 720),
                child: const Text(
                  'Help shape a calmer, more personal wellness coach',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 42,
                    height: 1.12,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              const SizedBox(height: 18),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 680),
                child: const Text(
                  'Join our Android closed test, explore Aayu and the daily wellness tools, and share honest feedback over 14 days.',
                  style: TextStyle(
                    color: Color(0xFFC9DDD6),
                    fontSize: 18,
                    height: 1.5,
                  ),
                ),
              ),
              const SizedBox(height: 30),
              Wrap(
                spacing: 12,
                runSpacing: 12,
                children: [
                  FilledButton.icon(
                    onPressed: onJoin,
                    icon: const Icon(Icons.check_circle_outline),
                    label: const Text('Join the beta'),
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFF56C596),
                      foregroundColor: const Color(0xFF06231C),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 22,
                        vertical: 16,
                      ),
                    ),
                  ),
                  OutlinedButton.icon(
                    onPressed: onInstall,
                    icon: const Icon(Icons.shop_outlined),
                    label: const Text('Open Google Play'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.white,
                      side: const BorderSide(color: Color(0xFF8DB5A7)),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 22,
                        vertical: 16,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Steps extends StatelessWidget {
  const _Steps();

  static const _items = [
    (
      Icons.how_to_reg_outlined,
      'Join',
      'Open the beta link with the Google account used on your Android phone and choose Become a tester.'
    ),
    (
      Icons.download_outlined,
      'Install',
      'Install Wellness from Google Play. If the install button is not ready yet, check again after the release review completes.'
    ),
    (
      Icons.auto_awesome_outlined,
      'Explore',
      'Complete Aayu onboarding and try daily coaching, meals, movement, sleep, stress and readiness insights.'
    ),
    (
      Icons.calendar_month_outlined,
      'Stay enrolled',
      'Remain opted in for 14 continuous days and use the app naturally several times during the test.'
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth >= 760 ? 4 : 1;
        final width = columns == 1
            ? constraints.maxWidth
            : (constraints.maxWidth - 36) / columns;
        return Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            for (var index = 0; index < _items.length; index++)
              SizedBox(
                width: width,
                child: _Step(
                  number: index + 1,
                  icon: _items[index].$1,
                  title: _items[index].$2,
                  body: _items[index].$3,
                ),
              ),
          ],
        );
      },
    );
  }
}

class _Step extends StatelessWidget {
  const _Step({
    required this.number,
    required this.icon,
    required this.title,
    required this.body,
  });

  final int number;
  final IconData icon;
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(minHeight: 230),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: const Color(0xFFF7FAF8),
        border: Border.all(color: const Color(0xFFDCE8E3)),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: const Color(0xFF18735E)),
              const Spacer(),
              Text(
                number.toString().padLeft(2, '0'),
                style: const TextStyle(
                  color: Color(0xFF6C8A81),
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(height: 24),
          Text(
            title,
            style: const TextStyle(
              color: Color(0xFF123C35),
              fontSize: 20,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 10),
          Text(
            body,
            style: const TextStyle(
              color: Color(0xFF4A655E),
              height: 1.45,
            ),
          ),
        ],
      ),
    );
  }
}
