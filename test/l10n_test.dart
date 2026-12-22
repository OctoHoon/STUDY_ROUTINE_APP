import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:haru_sprout/l10n/en.dart';
import 'package:haru_sprout/l10n/tr.dart';

String _unescape(String s) => s
    .replaceAllMapped(RegExp(r'\\u([0-9A-Fa-f]{4})'), (m) => String.fromCharCode(int.parse(m[1]!, radix: 16)))
    .replaceAllMapped(RegExp(r'\\(.)'), (m) => m[1] == 'n' ? '\n' : m[1]!);

void main() {
  tearDown(() => appLang = AppLang.ko);

  test('tr: 한국어는 원문 그대로, 조사는 받침 따라', () {
    appLang = AppLang.ko;
    expect(tr('{p0|이} 왔어요', {'p0': '콩'}), '콩이 왔어요');
    expect(tr('{p0|이} 왔어요', {'p0': '토리'}), '토리가 왔어요');
    expect(tr('{p0|을} 샀어요', {'p0': '책상'}), '책상을 샀어요');
    expect(tr('{p0|로} 자랐어요', {'p0': '어른'}), '어른으로 자랐어요');
    expect(tr('{p0|로} 자랐어요', {'p0': '아기 용'}), '아기 용으로 자랐어요');
    expect(tr('{p0|로} 자랐어요', {'p0': '서당 아이'}), '서당 아이로 자랐어요');
  });

  test('tr: 영어는 사전에서, 복수 s', () {
    appLang = AppLang.en;
    expect(tr('설정'), 'Settings');
    expect(tr('씨앗 {p0}개', {'p0': 1}), '1 seed');
    expect(tr('씨앗 {p0}개', {'p0': 3}), '3 seeds');
    expect(tr('{p0|이} 졸업했어요!', {'p0': 'Kongi'}), 'Kongi graduated!');
    expect(fmtHm(90), '1h 30m');
  });

  test('코드의 모든 tr 원문에 영어가 있고, 자리 표시가 맞다', () {
    final missing = <String>[];
    final badSlots = <String>[];
    final re = RegExp(r"\btr\(\s*'((?:[^'\\\n]|\\.)*)'");
    final slot = RegExp(r'\{(\w+)(?:\|[^}]*)?\}');
    for (final f in Directory('lib').listSync(recursive: true).whereType<File>()) {
      if (!f.path.endsWith('.dart') || f.path.contains('l10n')) continue;
      for (final m in re.allMatches(f.readAsStringSync())) {
        final k = _unescape(m[1]!);
        if (k.contains(r'$')) continue; // 'stage::$n'처럼 만든 열쇠는 아래 시험에서 따로 본다.
        final en = enDict[k];
        if (en == null) {
          missing.add('${f.path}: $k');
          continue;
        }
        final a = slot.allMatches(k).map((x) => x[1]).toSet();
        final b = slot.allMatches(en).map((x) => x[1]).toSet();
        if (!a.containsAll(b)) badSlots.add('$k → $en');
      }
    }
    expect(missing, isEmpty, reason: 'tools/l10n/extract.py --missing 으로 확인 후 en.json에 넣고 gen_dart.py');
    expect(badSlots, isEmpty);
  });

  test('영어 번역에 한글이 남지 않았다', () {
    final left = enDict.entries.where((e) => RegExp('[가-힣]').hasMatch(e.value)).map((e) => e.key).toList();
    expect(left, isEmpty);
  });

  test('맥락 붙은 열쇠: 단계 이름·분류', () {
    appLang = AppLang.ko;
    expect(tr('stage::알'), '알');
    appLang = AppLang.en;
    expect(tr('stage::알'), 'Egg');
    expect(tr('알'), 'Eggs');
    for (final n in ['알', '아기', '어린이', '청소년', '어른', '씨앗']) {
      expect(enDict.containsKey('stage::$n'), isTrue, reason: n);
    }
    for (final n in ['학습', '운동', '취미', '생활']) {
      expect(enDict.containsKey('cat::$n'), isTrue, reason: n);
    }
  });
}
