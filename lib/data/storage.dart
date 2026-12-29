import 'dart:async';

import 'package:shared_preferences/shared_preferences.dart';

import 'analytics.dart';
import 'app_state.dart';

/// 상태를 불러온 결과. 저장 파일이 깨져 있었으면 어떻게 살렸는지 화면에 한 번 알린다.
enum LoadOutcome {
  /// 이상 없음(처음 쓰는 기기 포함).
  ok,

  /// 읽을 수 없는 기록 몇 줄만 뺐다.
  trimmed,

  /// 저장 파일이 깨져 자동 사본으로 되돌렸다.
  fromCopy,

  /// 저장 파일도 사본도 읽을 수 없어 새로 시작한다(깨진 원본은 남겨 둔다).
  lost,
}

/// 상태 저장소. 기기 안에 저장한다.
abstract class Storage {
  Future<AppState> load();
  Future<void> save(AppState state);

  /// 마지막 [load]의 결과.
  LoadOutcome get outcome => LoadOutcome.ok;
}

/// 기기 저장소(SharedPreferences). 본 저장본 말고 하루 한 번 자동 사본을 둘 남긴다:
/// 저장본이 깨지면(쓰는 중 꺼짐, 저장 공간 부족, 프로그램 오류) 사본에서 되살린다.
class PrefsStorage extends Storage {
  PrefsStorage({DateTime Function()? clock}) : _clock = clock ?? DateTime.now;
  final DateTime Function() _clock;

  static const _key = 'app_state_v1';
  static const _copyKeys = ['app_state_copy1', 'app_state_copy2'];
  static const _copyDayKey = 'app_state_copy_day';
  static const _brokenKey = 'app_state_broken';

  LoadOutcome _outcome = LoadOutcome.ok;
  @override
  LoadOutcome get outcome => _outcome;

  /// 저장소 자체를 못 열면 오류를 그대로 던진다. 빈 상태로 시작해 멀쩡한 기록을 덮어쓰면 안 된다.
  @override
  Future<AppState> load() async {
    final prefs = await SharedPreferences.getInstance();
    _outcome = LoadOutcome.ok;
    final raw = prefs.getString(_key);
    final main = _read(raw);
    if (main != null) {
      if (main.dropped > 0) {
        _outcome = LoadOutcome.trimmed;
        await _quietly(() => prefs.setString(_brokenKey, raw!));
      }
      await _keepCopy(prefs, raw!, main);
      return main;
    }
    final copies = [for (final k in _copyKeys) prefs.getString(k)];
    if (raw == null && copies.every((c) => c == null)) return AppState();
    if (raw != null) await _quietly(() => prefs.setString(_brokenKey, raw));
    for (final c in copies) {
      final s = _read(c);
      if (s == null || !s.onboarded) continue;
      _outcome = LoadOutcome.fromCopy;
      return s;
    }
    _outcome = LoadOutcome.lost;
    return AppState();
  }

  static AppState? _read(String? raw) {
    if (raw == null) return null;
    try {
      return AppState.fromJsonString(raw);
    } catch (e, st) {
      Analytics.error(e, st, where: 'load');
      return null;
    }
  }

  /// 하루에 한 번, 잘 읽힌 저장본을 사본으로 남긴다(어제 것은 두 번째 칸으로).
  Future<void> _keepCopy(SharedPreferences prefs, String raw, AppState s) async {
    if (!s.onboarded || s.dropped > 0) return;
    final n = _clock();
    final day = '${n.year}-${n.month}-${n.day}';
    if (prefs.getString(_copyDayKey) == day) return;
    await _quietly(() async {
      final prev = prefs.getString(_copyKeys[0]);
      if (prev != null) await prefs.setString(_copyKeys[1], prev);
      await prefs.setString(_copyKeys[0], raw);
      await prefs.setString(_copyDayKey, day);
    });
  }

  static Future<void> _quietly(Future<void> Function() f) async {
    try {
      await f();
    } catch (e, st) {
      Analytics.error(e, st, where: 'copy');
    }
  }

  Future<void>? _writing;
  Completer<void>? _next;
  AppState? _latest;

  /// 저장이 겹치면 마지막 상태만 한 번 더 쓴다(빠르게 여러 번 눌러도 밀리지 않게).
  @override
  Future<void> save(AppState state) {
    _latest = state;
    if (_writing != null) return (_next ??= Completer<void>()).future;
    return _writing = _drain();
  }

  Future<void> _drain() async {
    try {
      await _write(_latest!);
    } finally {
      final again = _next;
      _next = null;
      _writing = null;
      if (again != null) again.complete(save(_latest!));
    }
  }

  Future<void> _write(AppState state) async {
    final prefs = await SharedPreferences.getInstance();
    final s = state.toJsonString();
    if (await _set(prefs, s)) return;
    // 자리가 모자라면 사본을 지워 자리를 만들고 다시 쓴다. 지금 기록이 먼저다.
    for (final k in [_brokenKey, ..._copyKeys.reversed]) {
      await _quietly(() => prefs.remove(k));
    }
    await _quietly(() => prefs.remove(_copyDayKey));
    if (!await _set(prefs, s)) throw StateError('저장 실패');
  }

  static Future<bool> _set(SharedPreferences prefs, String s) async {
    try {
      return await prefs.setString(_key, s);
    } catch (_) {
      return false;
    }
  }
}

class MemoryStorage extends Storage {
  AppState? saved;
  @override
  Future<AppState> load() async => saved ?? AppState();
  @override
  Future<void> save(AppState state) async => saved = state;
}
