import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:haru_sprout/data/app_controller.dart';
import 'package:haru_sprout/data/storage.dart';
import 'package:haru_sprout/domain/species.dart';
import 'package:haru_sprout/l10n/tr.dart';
import 'package:haru_sprout/ui/app.dart';
import 'package:haru_sprout/ui/screens/settings_sheet.dart';
import 'package:intl/date_symbol_data_local.dart';

void main() {
  tearDown(() => setAppLang(AppLang.ko));

  test('앱 정보의 버전은 pubspec.yaml과 같다', () {
    final v = RegExp(r'^version: ([\d.]+)', multiLine: true).firstMatch(File('pubspec.yaml').readAsStringSync())![1];
    expect(appVersion, v);
  });

  test('자동 백업 안내는 기기에 맞게', () {
    expect(autoBackupNote(web: false, platform: TargetPlatform.iOS), contains('iCloud'));
    expect(autoBackupNote(web: false, platform: TargetPlatform.android), contains('Google'));
    expect(autoBackupNote(web: true), contains('브라우저'));
  });

  test('시각 표기: 한국어 24시간, 영어 AM/PM', () {
    expect(fmtClock(21, 5), '21:05');
    setAppLang(AppLang.en);
    expect(fmtClock(21, 5), '9:05 PM');
    expect(fmtClock(0, 30), '12:30 AM');
    expect(fmtClock(12, 0), '12:00 PM');
  });

  testWidgets('첫 화면: 목표 예시를 누르면 채워지고, 언어를 바꾸고, 백업을 불러올 수 있다', (t) async {
    await initializeDateFormatting();
    final c = AppController(storage: MemoryStorage(), clock: () => DateTime(2026, 12, 7, 10));
    await c.load();
    t.view.physicalSize = const Size(390, 844) * 3;
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    await t.pumpWidget(HaruApp(controller: c));
    await t.pump(const Duration(milliseconds: 300));
    expect(t.widget<FilledButton>(find.byKey(const Key('startButton'))).onPressed, isNull);
    await t.tap(find.byKey(const Key('goalIdea-1')));
    await t.pump();
    expect(t.widget<FilledButton>(find.byKey(const Key('startButton'))).onPressed, isNotNull);
    expect(find.byKey(const Key('onboardRestore')).hitTestable(), findsOneWidget);
    await t.tap(find.byKey(const Key('onboardLang')));
    await t.pump(const Duration(milliseconds: 300));
    expect(find.text('What goal do you want to reach?'), findsOneWidget);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('영어 설정의 생일 창은 달 이름과 숫자로 나온다', (t) async {
    await initializeDateFormatting();
    final c = AppController(storage: MemoryStorage(), clock: () => DateTime(2026, 12, 7, 10));
    await c.load();
    await c.setLang('en');
    await c.onboard(goal: 'Pass', species: Species.sprout, petName: 'Bean');
    await t.pumpWidget(MaterialApp(home: Scaffold(body: Builder(builder: (x) => TextButton(onPressed: () => showSettingsSheet(x, c), child: const Text('open'))))));
    await t.tap(find.text('open'));
    await t.pumpAndSettle();
    await t.ensureVisible(find.byKey(const Key('setBirthday')));
    await t.tap(find.byKey(const Key('setBirthday')));
    await t.pumpAndSettle();
    expect(find.text('Jan'), findsWidgets);
    expect(find.text('1 day'), findsNothing);
    await t.tap(find.byKey(const Key('birthSave')));
    await t.pumpAndSettle();
    expect(find.text('January 1'), findsOneWidget);
  });
}
