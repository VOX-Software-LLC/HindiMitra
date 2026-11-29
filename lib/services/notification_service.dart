import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;
import '../l10n.dart';

/// notificationService.ts — local scheduled notifications (no server).
/// Not available on web (same as the original: "Push notifications are available on mobile devices only").
final FlutterLocalNotificationsPlugin _plugin = FlutterLocalNotificationsPlugin();
bool _ready = false;

const _dailyId = 1001; // 'daily-hindi-reminder'
const _streakId = 1002; // 'streak-warning'

Future<void> _init() async {
  if (_ready || kIsWeb) return;
  tzdata.initializeTimeZones();
  await _plugin.initialize(const InitializationSettings(
    android: AndroidInitializationSettings('@mipmap/ic_launcher'),
    iOS: DarwinInitializationSettings(requestAlertPermission: false, requestBadgePermission: false, requestSoundPermission: false),
  ));
  _ready = true;
}

Future<bool> requestNotificationPermissions() async {
  if (kIsWeb) return false;
  await _init();
  bool? granted;
  final android = _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
  if (android != null) granted = await android.requestNotificationsPermission();
  final ios = _plugin.resolvePlatformSpecificImplementation<IOSFlutterLocalNotificationsPlugin>();
  if (ios != null) granted = await ios.requestPermissions(alert: true, badge: true, sound: true);
  return granted ?? true;
}

NotificationDetails _details(String channelId, String channelName) => NotificationDetails(
      android: AndroidNotificationDetails(channelId, channelName, importance: Importance.high, priority: Priority.high,
          vibrationPattern: Int64List.fromList([0, 250, 250, 250])),
      iOS: const DarwinNotificationDetails(),
    );

/// Next occurrence of local hour:minute, expressed as a UTC instant (repeats daily at that UTC time-of-day).
tz.TZDateTime _nextDaily(int hour, int minute) {
  final now = DateTime.now();
  var t = DateTime(now.year, now.month, now.day, hour, minute);
  if (!t.isAfter(now)) t = t.add(const Duration(days: 1));
  return tz.TZDateTime.from(t.toUtc(), tz.UTC);
}

Future<void> scheduleDailyReminder([int hour = 18, int minute = 0]) async {
  if (kIsWeb) return;
  await _init();
  await cancelDailyReminder();
  final messages = [
    (t('notificationService.hindiiSiikho'), t('notificationService.timeForYourDailyHindi')),
    (t('notificationService.abhyaasaKaaSamay'), t('notificationService.yourHindiLettersMissYou')),
    (t('notificationService.namaste'), t('notificationService.donTBreakYourStreak')),
    (t('notificationService.aajaKaaAbhyaasa'), t('notificationService.masterANewLetterToday')),
    (t('notificationService.hindiTime'), t('notificationService.justOneLessonKeepsYour')),
  ];
  final m = messages[Random().nextInt(messages.length)];
  await _plugin.zonedSchedule(_dailyId, m.$1, m.$2, _nextDaily(hour, minute), _details('daily-reminder', t('notificationService.dailyReminders')),
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      uiLocalNotificationDateInterpretation: UILocalNotificationDateInterpretation.absoluteTime,
      matchDateTimeComponents: DateTimeComponents.time, payload: 'daily-reminder');
}

Future<void> cancelDailyReminder() async { if (kIsWeb) return; await _init(); await _plugin.cancel(_dailyId); }

Future<void> scheduleStreakWarning() async {
  if (kIsWeb) return;
  await _init();
  await cancelStreakWarning();
  await _plugin.zonedSchedule(_streakId, t('notificationService.streakInDanger'),
      t('notificationService.youHavenTPracticedToday'), _nextDaily(20, 0), _details('streak-alert', t('notificationService.streakAlerts')),
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      uiLocalNotificationDateInterpretation: UILocalNotificationDateInterpretation.absoluteTime,
      matchDateTimeComponents: DateTimeComponents.time, payload: 'streak-warning');
}

Future<void> cancelStreakWarning() async { if (kIsWeb) return; await _init(); await _plugin.cancel(_streakId); }

Future<void> dismissTodayStreakWarning() async { await cancelStreakWarning(); await scheduleStreakWarning(); }

Future<void> sendMilestoneNotification(String milestone) async {
  if (kIsWeb) return;
  await _init();
  await _plugin.show(DateTime.now().millisecondsSinceEpoch % 100000, t('notificationService.achievementUnlocked'), milestone, _details('daily-reminder', t('notificationService.dailyReminders')));
}

Future<void> cancelAllNotifications() async { if (kIsWeb) return; await _init(); await _plugin.cancelAll(); }
