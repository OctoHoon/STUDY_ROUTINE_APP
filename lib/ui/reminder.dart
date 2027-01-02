import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/timezone.dart' as tz;

import '../data/app_controller.dart';
import '../domain/notices.dart';
import '../l10n/tr.dart';

/// 휴대폰 알림: 저녁 하루 마감, 기록 중 목표 채움, 3시간 넘은 기록.
/// 아이폰·안드로이드에서만 동작하고, 웹·시험에서는 아무것도 하지 않는다.
///
/// 앱 상태가 바뀔 때마다 [planNotices]로 걸어 둘 것을 다시 셈해, 달라졌을 때만 모두 새로 건다(12-29).
/// 날마다 하나씩 따로 걸어야 이미 마감한 날을 뺄 수 있다(매일 반복 알림은 하루만 뺄 수 없다).
class Reminder with WidgetsBindingObserver {
  Reminder._(this._c);
  final AppController _c;
  static Reminder? _it;

  static final _plugin = FlutterLocalNotificationsPlugin();
  static bool _ready = false;
  static const _askedKey = 'notice.asked', _recKey = 'notice.recording';

  static bool get supported =>
      !kIsWeb && (defaultTargetPlatform == TargetPlatform.iOS || defaultTargetPlatform == TargetPlatform.android);

  /// 기록 중 알림을 받을지(이 기기에만 저장).
  static final recordingOn = ValueNotifier<bool>(true);

  /// 휴대폰 설정에서 알림이 허용돼 있는지. 아직 모르면 null.
  static final allowed = ValueNotifier<bool?>(null);

  /// 앱을 켤 때 한 번. 이때는 권한을 묻지 않는다.
  static Future<void> attach(AppController c) async {
    if (!supported || _it != null) return;
    final r = _it = Reminder._(c);
    try {
      recordingOn.value = (await SharedPreferences.getInstance()).getBool(_recKey) ?? true;
    } catch (_) {}
    c.addListener(r._changed);
    appLangNotifier.addListener(r._changed);
    WidgetsBinding.instance.addObserver(r);
    await refreshAllowed();
    r._changed();
  }

  static Future<void> setRecording(bool on) async {
    recordingOn.value = on;
    if (supported) {
      await (await SharedPreferences.getInstance()).setBool(_recKey, on);
      _it?._changed();
    }
  }

  Timer? _wait;
  String _last = '';
  bool _busy = false;

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      // 휴대폰 설정에서 알림을 켜고 돌아왔거나 시간대가 바뀌었을 수 있다.
      refreshAllowed();
      _changed();
    } else if (state == AppLifecycleState.paused && (_wait?.isActive ?? false)) {
      _wait!.cancel();
      _sync(); // 앱이 뒤로 가기 직전에 바뀐 것도 놓치지 않게
    }
  }

  void _changed() {
    _wait?.cancel();
    _wait = Timer(const Duration(milliseconds: 600), _sync);
  }

  Future<void> _sync() async {
    if (_busy) return _changed();
    final plan = planNotices(_c, recordingOn: recordingOn.value);
    final key = plan.map((n) => n.key).join('\n');
    if (key == _last) return;
    _busy = true;
    try {
      await _init();
      await _plugin.cancelAllPendingNotifications();
      for (final n in plan) {
        await _plugin.zonedSchedule(
          id: n.id,
          // 정해진 순간 하나라서 시간대 표 없이 UTC로 건다.
          scheduledDate: tz.TZDateTime.from(n.at, tz.UTC),
          title: n.title,
          body: n.body,
          notificationDetails: NotificationDetails(
            // 기록 중 알림은 앱을 보고 있을 때 겹쳐 뜨지 않게(앱 안에서 종이 울린다).
            iOS: DarwinNotificationDetails(
                presentBanner: !n.recording, presentList: !n.recording, presentSound: !n.recording),
            android: n.recording
                ? AndroidNotificationDetails('recording', tr('기록 중 알림'), importance: Importance.high, priority: Priority.high)
                : AndroidNotificationDetails('day_close', tr('하루 마감 알림'), importance: Importance.defaultImportance),
          ),
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        );
      }
      _last = key;
    } catch (e) {
      debugPrint('알림 예약 실패: $e');
    } finally {
      _busy = false;
    }
  }

  static Future<void> _init() async {
    if (_ready) return;
    await _plugin.initialize(
      settings: const InitializationSettings(
        // 권한은 여기서 묻지 않는다(askOnce·requestPermission).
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

  static IOSFlutterLocalNotificationsPlugin? get _ios =>
      _plugin.resolvePlatformSpecificImplementation<IOSFlutterLocalNotificationsPlugin>();
  static AndroidFlutterLocalNotificationsPlugin? get _android =>
      _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();

  static Future<void> refreshAllowed() async {
    if (!supported) return;
    try {
      await _init();
      allowed.value = _android != null
          ? await _android!.areNotificationsEnabled()
          : (await _ios?.checkPermissions())?.isEnabled;
    } catch (e) {
      debugPrint('알림 권한 확인 실패: $e');
    }
  }

  /// 첫 기록을 끝낸 뒤 한 번만 권한을 묻는다. 무엇에 쓰는지 알기 전에 물으면 대부분 거절해서.
  static Future<void> askOnce() async {
    if (!supported) return;
    try {
      if ((await SharedPreferences.getInstance()).getBool(_askedKey) ?? false) return;
      if (_it?._c.state.reminderOn == false && !recordingOn.value) return;
      await requestPermission();
    } catch (e) {
      debugPrint('알림 권한 요청 실패: $e');
    }
  }

  /// 권한을 묻는다(설정에서 알림을 켤 때도). 이미 거절했으면 묻는 창은 안 뜨고 false.
  static Future<bool> requestPermission() async {
    if (!supported) return false;
    try {
      await _init();
      await (await SharedPreferences.getInstance()).setBool(_askedKey, true);
      await _ios?.requestPermissions(alert: true, sound: true);
      await _android?.requestNotificationsPermission();
      await refreshAllowed();
    } catch (e) {
      debugPrint('알림 권한 요청 실패: $e');
      return false;
    }
    // 허용 전에 건 예약은 버려졌을 수 있으니 다시 건다.
    _it?._last = '';
    _it?._changed();
    return allowed.value ?? false;
  }

  static Future<void> openPhoneSettings() async {
    if (!supported) return;
    try {
      await _plugin.openAppNotificationSettings();
    } catch (e) {
      debugPrint('휴대폰 설정 열기 실패: $e');
    }
  }
}
