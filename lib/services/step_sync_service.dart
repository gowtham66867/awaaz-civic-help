import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:health/health.dart';
import 'package:permission_handler/permission_handler.dart';

class StepSnapshot {
  const StepSnapshot(this.steps, this.source, this.observedAt);
  final int steps;
  final String source;
  final DateTime observedAt;
}

class StepSyncService {
  static const privacyChannel = MethodChannel('wellness/health_privacy');
  bool get supported =>
      !kIsWeb &&
      [TargetPlatform.android, TargetPlatform.iOS]
          .contains(defaultTargetPlatform);

  Future<StepSnapshot> readToday() async {
    if (!supported) {
      throw StateError(
          'Step sync is available on Android and iPhone, not in this browser or desktop build.');
    }
    final health = Health();
    await health.configure();
    if (defaultTargetPlatform == TargetPlatform.android) {
      if (!await health.isHealthConnectAvailable()) {
        throw StateError(
            'Enable or update Health Connect on your phone, then try again. Your manual count was kept.');
      }
      if (!await Permission.activityRecognition.request().isGranted) {
        throw StateError(
            'Activity permission was not granted. Manual step entry remains available.');
      }
    }
    final granted = await health.requestAuthorization([HealthDataType.STEPS],
        permissions: [HealthDataAccess.READ]);
    if (!granted) {
      throw StateError(
          'Read access to steps was not granted. Manual entry remains available.');
    }
    final now = DateTime.now();
    final total = await health.getTotalStepsInInterval(
        DateTime(now.year, now.month, now.day), now);
    if (total == null || total <= 0) {
      throw StateError(
          'No step total is available. Check Health Connect or Apple Health permissions and data sources. Your existing count was kept.');
    }
    return StepSnapshot(
        total,
        defaultTargetPlatform == TargetPlatform.android
            ? 'Health Connect'
            : 'Apple Health',
        now);
  }

  static Future<bool> launchedForPrivacy() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return false;
    try {
      return await privacyChannel.invokeMethod<bool>('isPrivacyLaunch') ??
          false;
    } on MissingPluginException {
      return false;
    }
  }
}
