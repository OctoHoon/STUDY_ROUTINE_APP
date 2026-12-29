// 앱 글자 번역(12-22, 해외 출시 준비).
//
// 원문은 한국어 그대로 코드에 두고 tr('원문')으로 감싼다. 언어별 사전(en.dart 등)은 한국어 원문을
// 열쇠로 번역을 담는다. 사전에 없으면 한국어가 그대로 나온다(시험 test/l10n_test.dart가 빠진 번역을 잡는다).
//
// 자리 표시: '{이름}'. 한국어 조사는 자리 뒤에 붙여 쓴다.
//   {name|은} → 받침 따라 은/는, {name|이} → 이/가, {name|을} → 을/를, {name|로} → 으로/로, {name|과} → 과/와
//   영어 사전에서는 '{name}'만 쓰면 된다. 영어 복수는 '{n|s}'(n이 1이 아니면 s).

import 'package:flutter/foundation.dart';

import 'en.dart';

/// 앱 언어.
enum AppLang {
  ko('한국어'),
  en('English');

  const AppLang(this.label);
  final String label;

  static AppLang? fromCode(String? c) {
    for (final l in values) {
      if (l.name == c) return l;
    }
    return null;
  }
}

/// 지금 언어. 앱 시작 때와 설정에서 바꿀 때 정한다(바꿀 땐 [setAppLang]).
AppLang appLang = AppLang.ko;

/// 언어가 바뀌면 알린다(앱 전체 다시 그리기용).
final appLangNotifier = ValueNotifier<AppLang>(AppLang.ko);

void setAppLang(AppLang l) {
  appLang = l;
  appLangNotifier.value = l;
}

/// 언어별 사전(한국어 원문 → 번역).
final Map<AppLang, Map<String, String>> trDicts = {AppLang.en: enDict};

/// 기기 언어 코드로 앱 언어를 고른다(모르는 언어는 영어, 한국어 기기는 한국어).
AppLang langForDevice(String code) => code == 'ko' ? AppLang.ko : AppLang.en;

/// 번역. [args]로 자리를 채운다.
///
/// 같은 한국어가 뜻에 따라 다르게 번역돼야 하면 '맥락::원문'으로 쓴다(예: 'stage::알' = 단계 이름 Egg,
/// 그냥 '알' = 상점 Eggs). 한국어에서는 맥락을 떼고 원문만 보인다.
String tr(String ko, [Map<String, Object?> args = const {}]) {
  final cut = ko.indexOf('::');
  final plain = cut < 0 ? ko : ko.substring(cut + 2);
  final t = appLang == AppLang.ko ? plain : (trDicts[appLang]?[ko] ?? trDicts[appLang]?[plain] ?? plain);
  if (args.isEmpty && !t.contains('{')) return t;
  return t.replaceAllMapped(RegExp(r'\{(\w+)(?:\|(\S+?))?\}'), (m) {
    final key = m.group(1)!;
    if (!args.containsKey(key)) return m.group(0)!;
    final v = '${args[key]}';
    final mod = m.group(2);
    if (mod == null) return v;
    if (mod == 's') return (args[key] is num && args[key] == 1) ? '' : 's';
    return v + josa(v, mod);
  });
}

/// 받침에 맞는 조사. [kind]는 은·이·을·로·과 중 하나(어느 쪽을 줘도 된다).
String josa(String w, String kind) {
  final j = _jong(w);
  final has = (j ?? 0) != 0;
  switch (kind) {
    case '은' || '는':
      return has ? '은' : '는';
    case '이' || '가':
      return has ? '이' : '가';
    case '을' || '를':
      return has ? '을' : '를';
    case '과' || '와':
      return has ? '과' : '와';
    case '로' || '으로':
      return (j == null || j == 0 || j == 8) ? '로' : '으로';
    case '아' || '야':
      return has ? '아' : '야';
    case '이야':
      return has ? '이야' : '야';
  }
  return '';
}

int? _jong(String w) {
  if (w.isEmpty) return null;
  final c = w.codeUnitAt(w.length - 1);
  if (c < 0xAC00 || c > 0xD7A3) return null;
  return (c - 0xAC00) % 28;
}

/// 분을 '1시간 30분'·'1h 30m'처럼.
String fmtHm(int m) {
  if (appLang == AppLang.ko) {
    if (m < 60) return '$m분';
    return m % 60 == 0 ? '${m ~/ 60}시간' : '${m ~/ 60}시간 ${m % 60}분';
  }
  if (m < 60) return '$m min';
  return m % 60 == 0 ? '${m ~/ 60}h' : '${m ~/ 60}h ${m % 60}m';
}

/// 시각을 한국어는 '21:30', 영어는 '9:30 PM'으로(영어권은 24시간 표기가 낯설다).
String fmtClock(int hour, int minute) {
  final mm = minute.toString().padLeft(2, '0');
  if (appLang == AppLang.ko) return '${hour.toString().padLeft(2, '0')}:$mm';
  return '${hour % 12 == 0 ? 12 : hour % 12}:$mm ${hour < 12 ? 'AM' : 'PM'}';
}
