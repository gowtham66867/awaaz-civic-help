import 'package:flutter/material.dart';

import '../services/premium_api.dart';

class WorkspaceScreen extends StatefulWidget {
  const WorkspaceScreen({super.key, required this.api});
  final PremiumApi api;

  @override
  State<WorkspaceScreen> createState() => _WorkspaceScreenState();
}

class _WorkspaceScreenState extends State<WorkspaceScreen> {
  final sleep = TextEditingController();
  final movement = TextEditingController();
  final stress = TextEditingController();
  final clientId = TextEditingController();
  final coachId = TextEditingController();
  Map<String, dynamic>? identity;
  Map<String, dynamic>? selectedCheckin;
  Map<String, dynamic>? draft;
  String? selectedClient;
  List<String> clients = [];
  bool shared = false;
  bool busy = false;
  String? error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    for (final field in [sleep, movement, stress, clientId, coachId]) {
      field.dispose();
    }
    super.dispose();
  }

  Future<void> _run(Future<void> Function() action) async {
    if (busy) return;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await action();
    } catch (e) {
      if (mounted) {
        setState(() => error = e is StateError
            ? e.message.toString()
            : 'Unable to complete this action. Please try again.');
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> _load() => _run(() async {
        selectedCheckin = null;
        selectedClient = null;
        draft = null;
        identity = await widget.api.request('/workspace/me');
        final role = identity!['role'];
        if (role == 'client') {
          final result = await widget.api.request('/workspace/consent');
          shared = result['share_checkin'] == true;
        } else if (role == 'coach') {
          final result = await widget.api.request('/workspace/clients');
          clients = (result['clients'] as List).cast<String>();
        }
      });

  Future<void> _saveCheckin() => _run(() async {
        final sleepValue = sleep.text.trim().isEmpty
            ? null
            : double.tryParse(sleep.text.trim());
        final movementValue = movement.text.trim().isEmpty
            ? null
            : int.tryParse(movement.text.trim());
        final stressValue = stress.text.trim().isEmpty
            ? null
            : int.tryParse(stress.text.trim());
        if ((sleep.text.trim().isNotEmpty && sleepValue == null) ||
            (movement.text.trim().isNotEmpty && movementValue == null) ||
            (stress.text.trim().isNotEmpty && stressValue == null)) {
          throw StateError('Enter valid numbers for the check-in.');
        }
        await widget.api.request('/workspace/checkin',
            data: {
              if (sleepValue != null) 'sleep_hours': sleepValue,
              if (movementValue != null) 'movement_minutes': movementValue,
              if (stressValue != null) 'stress': stressValue,
            },
            put: true);
        if (mounted) {
          ScaffoldMessenger.of(context)
              .showSnackBar(const SnackBar(content: Text('Check-in saved.')));
        }
      });

  Future<void> _saveConsent(bool value) => _run(() async {
        final result = await widget.api.request('/workspace/consent',
            data: {'share_checkin': value}, put: true);
        shared = result['share_checkin'] == true;
      });

  Future<void> _deleteCheckin() => _run(() async {
        await widget.api.request('/workspace/checkin', delete: true);
        sleep.clear();
        movement.clear();
        stress.clear();
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Shared check-in deleted.')));
        }
      });

  Future<void> _assign() => _run(() async {
        await widget.api.request('/workspace/assignments',
            data: {
              'client_uid': clientId.text.trim(),
              'coach_uid': coachId.text.trim(),
            },
            put: true);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
              content:
                  Text('Coach assigned. Client consent is still required.')));
        }
      });

  Future<void> _viewClient(String uid) => _run(() async {
        final result =
            await widget.api.request('/workspace/clients/$uid/checkin');
        selectedCheckin = result['checkin'] as Map<String, dynamic>?;
        selectedClient = uid;
        draft = null;
      });

  Future<void> _prepareDraft() => _run(() async {
        draft = await widget.api
            .request('/workspace/clients/$selectedClient/draft', data: {});
      });

  @override
  Widget build(BuildContext context) {
    final role = identity?['role'] as String?;
    return Scaffold(
      appBar: AppBar(
          title: Text(role == 'coach'
              ? 'Coach Workspace'
              : role == 'admin'
                  ? 'Admin Workspace'
                  : 'Sharing & Check-ins'),
          actions: [
            IconButton(
              tooltip: 'Refresh',
              icon: const Icon(Icons.refresh),
              onPressed: busy ? null : _load,
            )
          ]),
      body: Center(
          child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 760),
        child: ListView(padding: const EdgeInsets.all(20), children: [
          if (error != null)
            Text(error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error)),
          if (busy) const LinearProgressIndicator(),
          if (role == 'client') ...[
            Text('Check-in', style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 8),
            const Text(
                'Only the check-in you submit here can be shared with an assigned coach. Your other records remain private.'),
            const SizedBox(height: 12),
            TextField(
                controller: sleep,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Sleep (hours)')),
            TextField(
                controller: movement,
                keyboardType: TextInputType.number,
                decoration:
                    const InputDecoration(labelText: 'Movement (minutes)')),
            TextField(
                controller: stress,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Stress (1-5)')),
            const SizedBox(height: 12),
            FilledButton.icon(
                onPressed: busy ? null : _saveCheckin,
                icon: const Icon(Icons.save_outlined),
                label: const Text('Save check-in')),
            TextButton.icon(
                onPressed: busy ? null : _deleteCheckin,
                icon: const Icon(Icons.delete_outline),
                label: const Text('Delete check-in')),
            SwitchListTile(
                title: const Text('Share check-in with assigned coach'),
                subtitle:
                    const Text('Turn off at any time to revoke coach access.'),
                value: shared,
                onChanged: busy ? null : _saveConsent),
          ],
          if (role == 'coach') ...[
            Text('Consenting clients',
                style: Theme.of(context).textTheme.titleLarge),
            if (clients.isEmpty)
              const Text('No assigned clients have opted in.'),
            for (final uid in clients)
              ListTile(
                  title: Text(uid),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: busy ? null : () => _viewClient(uid)),
            if (selectedCheckin != null) ...[
              const Divider(),
              Text('Latest shared check-in',
                  style: Theme.of(context).textTheme.titleMedium),
              Text(
                  'Sleep: ${selectedCheckin!['sleep_hours'] ?? 'Not logged'} hours'),
              Text(
                  'Movement: ${selectedCheckin!['movement_minutes'] ?? 'Not logged'} minutes'),
              Text('Stress: ${selectedCheckin!['stress'] ?? 'Not logged'} / 5'),
              if (identity?['coach_ai_drafts_enabled'] != true)
                const Text('AI drafts are not enabled yet.'),
              const SizedBox(height: 12),
              FilledButton.icon(
                onPressed: busy || identity?['coach_ai_drafts_enabled'] != true
                    ? null
                    : _prepareDraft,
                icon: const Icon(Icons.auto_awesome),
                label: const Text('Prepare AI draft'),
              ),
              if (draft != null) ...[
                Text('Draft for human review',
                    style: Theme.of(context).textTheme.titleMedium),
                Text((draft!['draft'] as Map<String, dynamic>)['summary']
                    as String),
                for (final item in ((draft!['draft']
                    as Map<String, dynamic>)['actions'] as List))
                  ListTile(
                      title: Text(item['action'] as String),
                      subtitle: Text(
                          '${item['reason']} · Sources: ${(item['source_ids'] as List).join(', ')}')),
                const Text('This draft is not sent to the client.'),
              ],
            ]
          ],
          if (role == 'admin') ...[
            Text('Coach assignment',
                style: Theme.of(context).textTheme.titleLarge),
            const Text(
                'Assigning a coach does not share data. The client must opt in separately.'),
            TextField(
                controller: clientId,
                decoration:
                    const InputDecoration(labelText: 'Client account ID')),
            TextField(
                controller: coachId,
                decoration: const InputDecoration(
                    labelText: 'Provisioned coach account ID')),
            const SizedBox(height: 12),
            FilledButton.icon(
                onPressed: busy ? null : _assign,
                icon: const Icon(Icons.person_add_alt_1),
                label: const Text('Assign coach')),
          ],
        ]),
      )),
    );
  }
}
