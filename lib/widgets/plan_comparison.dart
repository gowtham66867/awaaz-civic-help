import 'package:flutter/material.dart';

class PlanComparison extends StatelessWidget {
  const PlanComparison(
      {super.key,
      required this.plans,
      required this.selected,
      required this.onSelected,
      required this.limitsApproved});
  final List<Map<String, dynamic>> plans;
  final String selected;
  final ValueChanged<String>? onSelected;
  final bool limitsApproved;

  @override
  Widget build(BuildContext context) {
    final free = plans.where((p) => p['id'] == 'free').firstOrNull;
    final paid = plans.where((p) => p['id'] != 'free').toList();
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text('Free Forever', style: Theme.of(context).textTheme.titleLarge),
      const SizedBox(height: 8),
      for (final feature in free?['features'] as List? ?? [])
        _Feature(icon: Icons.check_circle_outline, text: feature as String),
      const Divider(height: 32),
      Text('Paid AI & Voice', style: Theme.of(context).textTheme.titleLarge),
      const SizedBox(height: 8),
      const Text(
          'Each higher layer adds focused Gemini tools and larger proposed request allowances. Plus is not available until payments are enabled. Pro and Max are previews only; no human coach is currently staffed.'),
      const SizedBox(height: 12),
      LayoutBuilder(builder: (context, constraints) {
        final columns = constraints.maxWidth >= 740 ? 3 : 1;
        final width = (constraints.maxWidth - 12 * (columns - 1)) / columns;
        return Wrap(spacing: 12, runSpacing: 12, children: [
          for (final plan in paid)
            SizedBox(
                width: width,
                child: Card(
                  margin: EdgeInsets.zero,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                      side: BorderSide(
                          color: selected == plan['id']
                              ? Theme.of(context).colorScheme.primary
                              : Theme.of(context).dividerColor,
                          width: selected == plan['id'] ? 2 : 1)),
                  child: Padding(
                      padding: const EdgeInsets.fromLTRB(8, 8, 16, 16),
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            RadioListTile<String>(
                                contentPadding: EdgeInsets.zero,
                                value: plan['id'] as String,
                                groupValue: selected,
                                onChanged: onSelected == null
                                    ? null
                                    : (value) => onSelected!(value!),
                                title: Text(plan['name'] as String,
                                    style: Theme.of(context)
                                        .textTheme
                                        .titleMedium),
                                subtitle: Text(
                                    'INR ${(plan['amount_inr'] as String).split('.').first} / month')),
                            if (plan['comparison'] is Map<String, dynamic>) ...[
                              Padding(
                                padding:
                                    const EdgeInsets.only(left: 8, bottom: 8),
                                child: Text(
                                  (plan['comparison']
                                              as Map<String, dynamic>)['status']
                                          as String? ??
                                      '',
                                  style: Theme.of(context)
                                      .textTheme
                                      .bodySmall
                                      ?.copyWith(
                                        color: plan['available'] == true
                                            ? Theme.of(context)
                                                .colorScheme
                                                .primary
                                            : Theme.of(context)
                                                .colorScheme
                                                .error,
                                        fontWeight: FontWeight.w600,
                                      ),
                                ),
                              ),
                            ],
                            Padding(
                                padding: const EdgeInsets.only(left: 8),
                                child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      _Feature(
                                          icon: Icons.auto_awesome,
                                          text:
                                              '${plan['ai_limit']} AI requests / month'),
                                      _Feature(
                                          icon: Icons.mic_none,
                                          text:
                                              '${plan['voice_limit']} voice requests / month'),
                                      const _Feature(
                                          icon: Icons.check,
                                          text: 'All Free features included'),
                                      if (plan['comparison']
                                          is Map<String, dynamic>) ...[
                                        _Feature(
                                          icon: Icons.auto_awesome_outlined,
                                          text: (plan['comparison'] as Map<
                                                      String,
                                                      dynamic>)['what_you_get']
                                                  as String? ??
                                              '',
                                        ),
                                        for (final tool
                                            in plan['ai_tools'] as List? ?? [])
                                          _Feature(
                                            icon: plan['available'] == true
                                                ? Icons.auto_awesome
                                                : Icons.lock_outline,
                                            text:
                                                '${tool['title']}: ${tool['description']}',
                                          ),
                                        _Feature(
                                          icon: Icons.support_agent_outlined,
                                          text:
                                              'Human support: ${(plan['comparison'] as Map<String, dynamic>)['human'] as String? ?? 'None'}',
                                        ),
                                        _Feature(
                                          icon: Icons.event_note_outlined,
                                          text:
                                              'Review cadence: ${(plan['comparison'] as Map<String, dynamic>)['review_frequency'] as String? ?? 'None'}',
                                        ),
                                        _Feature(
                                          icon: Icons.privacy_tip_outlined,
                                          text:
                                              'Privacy: ${(plan['comparison'] as Map<String, dynamic>)['privacy'] as String? ?? 'See privacy settings'}',
                                        ),
                                      ],
                                    ])),
                          ])),
                )),
        ]);
      }),
      const SizedBox(height: 12),
      const Text(
          'One AI request is one coaching response attempt. One voice request is one transcription (up to 25 seconds) or one verified-reply playback attempt. Allowances reset each UTC calendar month; unused requests do not roll over. Provider failures also count.'),
      if (!limitsApproved)
        Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(
                'Usage limits are proposed, not approved. Checkout is disabled.',
                style: TextStyle(color: Theme.of(context).colorScheme.error))),
      const SizedBox(height: 8),
      const Text(
          'No paid plan includes diagnosis, medication advice, emergency care, a human coach or unlimited usage. Cancelling never locks your existing tracking records.'),
    ]);
  }
}

class _Feature extends StatelessWidget {
  const _Feature({required this.icon, required this.text});
  final IconData icon;
  final String text;
  @override
  Widget build(BuildContext context) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(icon, size: 18),
        const SizedBox(width: 8),
        Expanded(child: Text(text))
      ]));
}
