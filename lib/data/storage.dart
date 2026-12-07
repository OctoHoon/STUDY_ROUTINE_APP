import 'package:shared_preferences/shared_preferences.dart';

import 'app_state.dart';

/// 상태 저장소. 시제품은 기기 내 저장만 한다.
abstract class Storage {
  Future<AppState> load();
  Future<void> save(AppState state);
}

class PrefsStorage implements Storage {
  static const _key = 'app_state_v1';

  @override
  Future<AppState> load() async {
    final prefs = await SharedPreferences.getInstance();
    final s = prefs.getString(_key);
    return s == null ? AppState() : AppState.fromJsonString(s);
  }

  @override
  Future<void> save(AppState state) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key, state.toJsonString());
  }
}

class MemoryStorage implements Storage {
  AppState? saved;
  @override
  Future<AppState> load() async => saved ?? AppState();
  @override
  Future<void> save(AppState state) async => saved = state;
}
