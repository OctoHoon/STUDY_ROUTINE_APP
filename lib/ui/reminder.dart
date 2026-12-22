import '../l10n/tr.dart';
import 'keep_words.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

/// 저녁 하루 마감 알림. 휴대폰(아이폰·안드로이드)에서만 동작하고, 웹·시험에서는 아무것도 하지 않는다.
class Reminder {
  static const _id = 1;
  static final _plugin = FlutterLocalNotificationsPlugin();
  static bool _ready = false;

  static bool get supported =>
      !kIsWeb && (defaultTargetPlatform == TargetPlatform.iOS || defaultTargetPlatform == TargetPlatform.android);

  static Future<void> _init() async {
    if (_ready) return;
    tzdata.initializeTimeZones();
    try {
      final info = await FlutterTimezone.getLocalTimezone();
      tz.setLocalLocation(tz.getLocation(info.identifier));
    } catch (_) {
      tz.setLocalLocation(tz.getLocation('Asia/Seoul'));
    }
    await _plugin.initialize(
      settings: const InitializationSettings(
        // 권한은 알림을 켤 때 묻는다.
        iOS: DarwinInitializationSettings(
          requestAlertPermission: false,
          requestBadgePermission: false,
          requestSoundPermission: false,
        ),
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
      ),
    );
    _ready = true;
  }

  /// 설정에 맞춰 매일 알림을 다시 건다. [petName]이 알림 글에 들어간다.
  static Future<void> apply({required bool on, required int minutes, required String petName}) async {
    if (!supported) return;
    try {
      await _init();
      await _plugin.cancel(id: _id);
      if (!on) return;
      await _plugin
          .resolvePlatformSpecificImplementation<IOSFlutterLocalNotificationsPlugin>()
          ?.requestPermissions(alert: true, sound: true);
      await _plugin
          .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()
          ?.requestNotificationsPermission();
      final now = tz.TZDateTime.now(tz.local);
      var at = tz.TZDateTime(tz.local, now.year, now.month, now.day, minutes ~/ 60, minutes % 60);
      if (!at.isAfter(now)) at = at.add(const Duration(days: 1));
      await _plugin.zonedSchedule(
        id: _id,
        scheduledDate: at,
        title: tr('오늘 하루 어땠어?'),
        body: tr('{p0|이} 기다려요. 한 줄 남기고 도장 쾅 찍어요!', {'p0': petName}),
        notificationDetails: NotificationDetails(
          iOS: DarwinNotificationDetails(),
          android: AndroidNotificationDetails('day_close', tr('하루 마감 알림'), importance: Importance.defaultImportance),
        ),
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        matchDateTimeComponents: DateTimeComponents.time,
      );
    } catch (e) {
      debugPrint(tr('알림 설정 실패: {p0}', {'p0': e}));
    }
  }
}
