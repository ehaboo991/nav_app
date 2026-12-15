import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import 'app_navigator.dart'; // 👈 جديد
import 'schedule_data.dart';

class NotificationService {
  NotificationService._();

  static final _plugin = FlutterLocalNotificationsPlugin();
  static bool _ready = false;

  static const String _enabledKey = 'notifications_enabled';

  /// مفتاح تشغيل/إيقاف التنبيهات (بتسمع عليه شاشة حسابي)
  static final ValueNotifier<bool> enabledNotifier = ValueNotifier<bool>(true);

  /// 👈 جديد: id المحاضرة إذا التطبيق انفتح من إشعار وهو مسكّر
  static String? _launchPayload;

  /// بيرجع id المحاضرة مرة وحدة بس ثم بيمسحه
  static String? takeLaunchPayload() {
    final p = _launchPayload;
    _launchPayload = null;
    return p;
  }

  /// بيشغّل/بيطفي التنبيهات وبيحفظ الاختيار
  static Future<void> setEnabled(bool value) async {
    enabledNotifier.value = value;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_enabledKey, value);
    } catch (_) {}
    if (value) {
      await rescheduleAll(ScheduleStore.lectures.value);
    } else if (_ready) {
      try {
        await _plugin.cancelAll();
      } catch (e) {
        debugPrint('Notification cancel failed: $e');
      }
    }
  }

  /// هامش أمان بالدقائق فوق وقت المشي (تأخير بالدرج، زحمة، إلخ)
  static const int leaveBuffer = 5;

  static const _details = NotificationDetails(
    android: AndroidNotificationDetails(
      'lectures_channel',
      'تنبيهات المحاضرات',
      channelDescription: 'تذكير قبل المحاضرة وعند بدايتها',
      importance: Importance.max,
      priority: Priority.high,
    ),
    iOS: DarwinNotificationDetails(),
  );

  static Future<void> init() async {
    if (_ready) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      enabledNotifier.value = prefs.getBool(_enabledKey) ?? true;
    } catch (_) {}
    try {
      tzdata.initializeTimeZones();
      tz.setLocalLocation(tz.getLocation('Asia/Amman'));

      await _plugin.initialize(
        const InitializationSettings(
          android: AndroidInitializationSettings('@mipmap/ic_launcher'),
          iOS: DarwinInitializationSettings(),
        ),
        // 👈 جديد: لما الطالب يكبس على الإشعار والتطبيق شغّال
        onDidReceiveNotificationResponse: (r) {
          final id = r.payload;
          if (id != null) openLectureById(id);
        },
      );

      // 👈 جديد: إذا التطبيق انفتح من إشعار وهو مسكّر
      final launch = await _plugin.getNotificationAppLaunchDetails();
      if (launch?.didNotificationLaunchApp ?? false) {
        _launchPayload = launch!.notificationResponse?.payload;
      }

      final android = _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      await android?.requestNotificationsPermission(); // Android 13+
      await android?.requestExactAlarmsPermission(); // عشان توصل بالوقت بالضبط

      await _plugin
          .resolvePlatformSpecificImplementation<
              IOSFlutterLocalNotificationsPlugin>()
          ?.requestPermissions(alert: true, badge: true, sound: true);

      _ready = true;
    } catch (e) {
      debugPrint('Notification init failed: $e');
    }
  }

  /// أقرب وقت جاي (بعد الآن) لهذا اليوم والدقيقة
  static tz.TZDateTime _next(int weekday, int minuteOfDay) {
    final now = tz.TZDateTime.now(tz.local);
    var d = tz.TZDateTime(
      tz.local,
      now.year,
      now.month,
      now.day,
      minuteOfDay ~/ 60,
      minuteOfDay % 60,
    );
    while (d.weekday != weekday || !d.isAfter(now)) {
      d = d.add(const Duration(days: 1));
    }
    return d;
  }

  /// بيلغي كل الإشعارات القديمة وبيجدول من جديد حسب الجدول الحالي
  static Future<void> rescheduleAll(List<Lecture> lectures) async {
    if (!_ready) return;
    try {
      await _plugin.cancelAll();
      if (!enabledNotifier.value) return;

      // نرتب محاضرات كل يوم عشان نعرف المحاضرة السابقة (من وين الطالب جاي)
      final byDay = <int, List<Lecture>>{};
      for (final l in lectures) {
        byDay.putIfAbsent(l.weekday, () => []).add(l);
      }
      for (final d in byDay.values) {
        d.sort((a, b) => a.startMin.compareTo(b.startMin));
      }

      var id = 0;
      for (final day in byDay.values) {
        for (var i = 0; i < day.length; i++) {
          final l = day[i];
          final prev = i > 0 ? day[i - 1] : null;
          final place = l.place;

          // إذا الطالب طفّى تنبيهات هالمحاضرة منتخطاها
          // (بنضل نحسب وقت المشي من المحاضرة السابقة حتى لو هي مطفية)
          if (!l.notify) continue;

          // وقت المشي الحقيقي: من مبنى المحاضرة السابقة، أو تقدير عام
          final walk = (prev != null ? Walk.betweenLectures(prev, l) : null) ??
              Walk.defaultMinutes;
          final lead = walk + leaveBuffer;

          var leaveAt = l.startMin - lead;
          var tight = false;
          // ما بنحكي "اطلع" والطالب لسا بمحاضرته السابقة
          if (prev != null && leaveAt < prev.endMin) {
            leaveAt = prev.endMin;
            tight = true;
          }

          if (leaveAt >= 0 && leaveAt < l.startMin) {
            final left = l.startMin - leaveAt;
            await _schedule(
              id: id++,
              title: tight ? 'خلصت؟ اطلع على طول 🏃' : 'اطلع هلأ 🚶',
              body: '${l.course} بعد $left دقيقة • '
                  'المشي حوالي $walk د • $place',
              when: _next(l.weekday, leaveAt),
              payload: l.id, // 👈 جديد
            );
          }

          // عند بداية المحاضرة
          await _schedule(
            id: id++,
            title: 'المحاضرة بلشت 📚',
            body: '${l.course} • $place',
            when: _next(l.weekday, l.startMin),
            payload: l.id, // 👈 جديد
          );
        }
      }
    } catch (e) {
      debugPrint('Notification scheduling failed: $e');
    }
  }

  static Future<void> _schedule({
    required int id,
    required String title,
    required String body,
    required tz.TZDateTime when,
    required String payload, // 👈 جديد
  }) {
    return _plugin.zonedSchedule(
      id,
      title,
      body,
      when,
      _details,
      payload: payload,
      androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
      // بيتكرر كل أسبوع بنفس اليوم والوقت
      matchDateTimeComponents: DateTimeComponents.dayOfWeekAndTime,
    );
  }
}