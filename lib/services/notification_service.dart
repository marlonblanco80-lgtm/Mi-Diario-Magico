import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';

class NotificationService {
  static final _notifications = FlutterLocalNotificationsPlugin();
  static const _enabledKey = 'diary_reminder_enabled';
  static const _timeKey = 'diary_reminder_time';

  static Future<void> init() async {
    const android = AndroidInitializationSettings('@mipmap/ic_launcher');
    const ios = DarwinInitializationSettings(
      requestAlertPermission: true,
      requestBadgePermission: true,
      requestSoundPermission: true,
    );
    await _notifications.initialize(
      const InitializationSettings(android: android, iOS: ios),
    );
  }

  static Future<bool> isEnabled() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_enabledKey) ?? false;
  }

  static Future<TimeOfDay?> getTime() async {
    final prefs = await SharedPreferences.getInstance();
    final hour = prefs.getInt('${_timeKey}_hour');
    final minute = prefs.getInt('${_timeKey}_minute');
    if (hour == null || minute == null) return null;
    return TimeOfDay(hour: hour, minute: minute);
  }

  static Future<void> setEnabled(bool enabled, {TimeOfDay? time}) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_enabledKey, enabled);
    if (time != null) {
      await prefs.setInt('${_timeKey}_hour', time.hour);
      await prefs.setInt('${_timeKey}_minute', time.minute);
    }
    if (enabled && time != null) {
      await _scheduleDaily(time);
    } else {
      await _cancelAll();
    }
  }

  static Future<void> _scheduleDaily(TimeOfDay time) async {
    await _cancelAll();
    final now = DateTime.now();
    var scheduledDate = DateTime(now.year, now.month, now.day, time.hour, time.minute);
    if (scheduledDate.isBefore(now)) {
      scheduledDate = scheduledDate.add(const Duration(days: 1));
    }
    const androidDetails = AndroidNotificationDetails(
      'diary_reminder',
      'Recordatorio del diario',
      channelDescription: 'Recordatorio diario para escribir en tu diario',
      importance: Importance.high,
      priority: Priority.high,
    );
    const iosDetails = DarwinNotificationDetails();
    const details = NotificationDetails(android: androidDetails, iOS: iosDetails);

    await _notifications.periodicallyShow(
      0,
      'Mi Diario Mágico',
      '¡No olvides escribir hoy! 📔',
      RepeatInterval.daily,
      details,
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
    );
  }

  static Future<void> _cancelAll() async {
    await _notifications.cancelAll();
  }
}
