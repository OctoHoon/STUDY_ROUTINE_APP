// 사용 기록과 오류 수집(12-22, 출시 뒤 무엇을 고칠지 보려고).
//
// 앱 안 어디서나 [Analytics.log]로 사건을 남긴다. 사건은 기기에 최근 것만 모아 두고(시험 탭에서 봄),
// 붙어 있는 [AnalyticsSink]로 보낸다. 지금은 보낼 곳이 없고, Firebase 프로젝트가 생기면
// FirebaseSink(Analytics·Crashlytics)를 [Analytics.sinks]에 더하면 된다. 화면·컨트롤러는 그대로.
//
// 지키는 것: 할 일 이름·일기·다짐·펫 이름 같은 사용자가 쓴 글은 절대 넣지 않는다(분류·숫자·id만).
import 'dart:async';
import 'dart:convert';
import 'dart:ui' show PlatformDispatcher;

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 사건 하나.
class AnalyticsEvent {
  AnalyticsEvent(this.name, this.params, this.at);
  final String name;
  final Map<String, Object> params;
  final DateTime at;

  Map<String, dynamic> toJson() => {'n': name, 'p': params, 't': at.millisecondsSinceEpoch};
  factory AnalyticsEvent.fromJson(Map<String, dynamic> j) => AnalyticsEvent(
        j['n'] as String,
        Map<String, Object>.from(j['p'] as Map),
        DateTime.fromMillisecondsSinceEpoch(j['t'] as int),
      );

  @override
  String toString() => '$name ${params.isEmpty ? '' : params}';
}

/// 사건을 받아 어딘가로 보내는 곳(Firebase 등). 실패해도 앱은 멈추지 않아야 한다.
abstract class AnalyticsSink {
  void send(AnalyticsEvent e);
  void sendError(Object error, StackTrace? stack, {required bool fatal}) {}
}

/// 사건 모음. 앱 전체에 하나.
class Analytics {
  Analytics._();

  /// 기기에 남기는 최근 사건 수.
  static const keep = 300;

  /// 기기에 남기는 최근 오류 수.
  static const keepErrors = 30;

  static const _evKey = 'analytics.events';
  static const _errKey = 'analytics.errors';

  /// 보낼 곳들(지금은 비어 있음).
  static final List<AnalyticsSink> sinks = [];

  /// 최근 사건(오래된 것부터).
  static final List<AnalyticsEvent> recent = [];

  /// 최근 오류(오래된 것부터). 한 줄 요약.
  static final List<String> errors = [];

  /// 시험에선 시계를 바꿔 끼운다.
  static DateTime Function() clock = DateTime.now;

  /// 기기에 저장할지. 앱(main)에서 켠다. 시험에선 꺼져 있다(타이머·저장소 없이).
  static bool persist = false;

  static Timer? _saveTimer;

  /// 앱 시작 때 한 번: 남긴 것 불러오기.
  static Future<void> load() async {
    if (!persist) return;
    try {
      final p = await SharedPreferences.getInstance();
      final ev = p.getString(_evKey);
      if (ev != null) {
        recent
          ..clear()
          ..addAll([for (final j in jsonDecode(ev) as List) AnalyticsEvent.fromJson(Map<String, dynamic>.from(j as Map))]);
      }
      errors
        ..clear()
        ..addAll(p.getStringList(_errKey) ?? const []);
    } catch (_) {
      // 깨진 기록은 버리고 새로 시작.
    }
  }

  /// 사건 남기기. [params] 값은 숫자·참거짓·짧은 id만.
  static void log(String name, [Map<String, Object?> params = const {}]) {
    final clean = <String, Object>{
      for (final e in params.entries)
        if (e.value != null) e.key: e.value is String && (e.value as String).length > 40 ? (e.value as String).substring(0, 40) : e.value!,
    };
    final ev = AnalyticsEvent(name, clean, clock());
    recent.add(ev);
    if (recent.length > keep) recent.removeRange(0, recent.length - keep);
    for (final s in sinks) {
      try {
        s.send(ev);
      } catch (_) {}
    }
    if (kDebugMode && !_inTest) debugPrint('[사건] $ev');
    _scheduleSave();
  }

  /// 오류 남기기. [fatal]은 앱이 못 버틴 오류.
  static void error(Object error, StackTrace? stack, {bool fatal = false, String? where}) {
    final first = stack?.toString().split('\n').firstWhere((l) => l.contains('haru_sprout'), orElse: () => '') ?? '';
    // 깨진 글을 읽다 난 오류는 그 글 일부(일기·할 일 이름일 수 있다)를 담고 있어 종류만 남긴다.
    if (error is FormatException) error = FormatException(error.message);
    final line = '${clock().toIso8601String().substring(5, 16)} ${fatal ? '!!' : '!'} ${where ?? ''} '
        '${error.toString().split('\n').first} ${first.trim()}';
    errors.add(line.length > 300 ? line.substring(0, 300) : line);
    if (errors.length > keepErrors) errors.removeRange(0, errors.length - keepErrors);
    for (final s in sinks) {
      try {
        s.sendError(error, stack, fatal: fatal);
      } catch (_) {}
    }
    log('app_error', {'fatal': fatal, 'where': where, 'type': error.runtimeType.toString()});
  }

  /// 앱의 처리 못 한 오류를 모두 [error]로 모은다. main에서 한 번.
  static void catchErrors() {
    final prev = FlutterError.onError;
    FlutterError.onError = (d) {
      error(d.exception, d.stack, where: d.library);
      prev?.call(d);
    };
    PlatformDispatcher.instance.onError = (e, st) {
      error(e, st, fatal: true, where: 'platform');
      return true;
    };
  }

  /// 시험·시험 탭: 다 지우기.
  static Future<void> clear() async {
    recent.clear();
    errors.clear();
    await _save();
  }

  static bool get _inTest => !persist;

  static void _scheduleSave() {
    if (!persist) return;
    _saveTimer?.cancel();
    _saveTimer = Timer(const Duration(seconds: 2), _save);
  }

  static Future<void> _save() async {
    if (!persist) return;
    try {
      final p = await SharedPreferences.getInstance();
      await p.setString(_evKey, jsonEncode([for (final e in recent) e.toJson()]));
      await p.setStringList(_errKey, errors);
    } catch (_) {}
  }

  /// 최근 사건 수를 이름별로(시험 탭 요약).
  static Map<String, int> counts() {
    final m = <String, int>{};
    for (final e in recent) {
      m[e.name] = (m[e.name] ?? 0) + 1;
    }
    return m;
  }
}
