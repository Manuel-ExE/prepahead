import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

/// Local notifications that work fully offline and support Android 8.0+
/// (channel-based). Preferences are stored in AppSettings by the repository.
class NotificationService {
  NotificationService._();
  static final NotificationService instance = NotificationService._();

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  bool _initialized = false;

  Future<void> initialize() async {
    if (_initialized) return;
    const android = AndroidInitializationSettings('@mipmap/ic_launcher');
    await _plugin.initialize(const InitializationSettings(android: android));
    _initialized = true;
  }

  Future<bool> requestPermissions() async {
    await initialize();
    if (defaultTargetPlatform != TargetPlatform.android) return true;
    return await _plugin
            .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin
            >()
            ?.requestNotificationsPermission() ??
        false;
  }

  /// Schedules a repeating daily study reminder at [hour]:[minute].
  Future<void> scheduleDailyStudyReminder({
    required int hour,
    required int minute,
    String title = 'Time to study',
    String body = 'A short session today keeps your streak alive.',
  }) async {
    await initialize();
    const android = AndroidNotificationDetails(
      'study_reminders',
      'Study reminders',
      channelDescription: 'Daily study and revision reminders',
      importance: Importance.defaultImportance,
    );
    await _plugin.zonedSchedule(
      0,
      title,
      body,
      _nextInstance(hour, minute),
      NotificationDetails(android: android),
      androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
      matchDateTimeComponents: DateTimeComponents.time,
    );
  }

  Future<void> cancelAll() => _plugin.cancelAll();

  DateTime _nextInstance(int hour, int minute) {
    final now = DateTime.now();
    var next = DateTime(now.year, now.month, now.day, hour, minute);
    if (next.isBefore(now)) next = next.add(const Duration(days: 1));
    return next;
  }
}
