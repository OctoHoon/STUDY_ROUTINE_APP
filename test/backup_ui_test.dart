import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:haru_sprout/data/app_controller.dart';
import 'package:haru_sprout/data/storage.dart';
import 'package:haru_sprout/domain/species.dart';
import 'package:haru_sprout/ui/screens/settings_sheet.dart';
import 'package:intl/date_symbol_data_local.dart';

void main() {
  setUpAll(initializeDateFormatting);
  testWidgets('백업 불러오기: 요약을 보여 주고, 되돌리기를 누르면 바뀐다', (t) async {
    var now = DateTime(2026, 12, 7, 9);
    final a = AppController(storage: MemoryStorage(), clock: () => now);
    await a.load();
    await a.onboard(goal: '합격하기', species: Species.cat, petName: '나비');
    await a.start(a.state.tasks.first.id);
    now = now.add(const Duration(minutes: 75));
    await a.stop();
    final text = a.exportBackup();

    final b = AppController(storage: MemoryStorage(), clock: () => now);
    await b.load();
    await t.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Builder(
          builder: (ctx) => Column(children: [
            TextButton(onPressed: () => pickAndRestoreBackup(ctx, b, pick: () async => text), child: const Text('load')),
            TextButton(onPressed: () => pickAndRestoreBackup(ctx, b, pick: () async => '{}'), child: const Text('bad')),
          ]),
        ),
      ),
    ));
    await t.tap(find.text('bad'));
    await t.pumpAndSettle();
    expect(find.text('하루새싹 백업 파일이 아니에요.'), findsOneWidget);

    await t.tap(find.text('load'));
    await t.pumpAndSettle();
    expect(_plain('나비'), findsOneWidget);
    expect(_plain('1시간 15분'), findsOneWidget);
    await t.tap(find.byKey(const Key('backupConfirm')));
    await t.pumpAndSettle();
    expect(b.state.petName, '나비');
    expect(find.text('백업을 불러왔어요!'), findsOneWidget);
  });
}

/// 낱말 붙임 기호(U+2060)를 빼고 글자를 찾는다.
Finder _plain(String t) => find.byWidgetPredicate((w) => w is Text && (w.data ?? '').replaceAll('\u2060', '').contains(t));
