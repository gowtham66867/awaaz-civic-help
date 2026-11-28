import 'package:flutter/material.dart';

class HealthPrivacyScreen extends StatelessWidget {
  const HealthPrivacyScreen({super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
      appBar: AppBar(title: const Text('Health Data Privacy')),
      body: ListView(padding: const EdgeInsets.all(24), children: const [
        Text('Steps stay on your device',
            style: TextStyle(fontSize: 22, fontWeight: FontWeight.w600)),
        SizedBox(height: 16),
        Text(
            'Holistic Wellness requests read-only access to steps when you select Sync Steps. It reads today\'s total from Health Connect or Apple Health and stores that daily count, source and sync time locally. It does not write to your health service or read sleep, heart rate, location or medical records through this integration.'),
        SizedBox(height: 16),
        Text(
            'Sync is user-initiated, not continuous or in the background. Imported totals replace the current daily count; they are not added to manual counts. No step data is automatically sent to Gemini, Sarvam, a payment provider or WhatsApp.'),
        SizedBox(height: 16),
        Text(
            'You can revoke step access in Health Connect or Apple Health settings. Manual tracking remains free without permission. Use Delete Step Record in Daily Foundations to remove this app\'s local daily copy; this does not delete the original health-service record.'),
      ]));
}
