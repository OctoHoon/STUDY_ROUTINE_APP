import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:haru_sprout/data/app_controller.dart';
import 'package:haru_sprout/data/storage.dart';
import 'package:haru_sprout/domain/species.dart';
import 'package:haru_sprout/l10n/tr.dart';
import 'package:haru_sprout/ui/app.dart';
import 'package:haru_sprout/ui/keep_words.dart';
import 'package:haru_sprout/ui/plain_semantics.dart';
import 'package:intl/date_symbol_data_local.dart';

void main() {
  tearDown(() => setAppLang(AppLang.ko));

  test('낱말 붙이는 글자는 한글에만 넣고, 읽어 주기에선 뺀다', () {
    expect(keepWords('January 1, 9:30 PM'), 'January 1, 9:30 PM');
    expect(keepWords('부탁 해'), '부\u2060탁 해');
    expect(plainWords(keepWords('부탁해! 30분만')), '부탁해! 30분만');
  });

  test('기기로 보내는 읽기 글에는 보이지 않는 글자가 없다', () {
    final sent = _Spy();
    PlainSemanticsBuilder(sent).updateNode(
      id: 1,
      flags: ui.SemanticsFlags.none,
      actions: 0,
      maxValueLength: -1,
      currentValueLength: -1,
      textSelectionBase: -1,
      textSelectionExtent: -1,
      platformViewId: -1,
      scrollChildren: 0,
      scrollIndex: 0,
      traversalParent: -1,
      scrollPosition: 0,
      scrollExtentMax: 0,
      scrollExtentMin: 0,
      rect: Rect.zero,
      identifier: 'id',
      label: keepWords('부탁해'),
      labelAttributes: const [],
      value: keepWords('다음'),
      valueAttributes: const [],
      increasedValue: '',
      increasedValueAttributes: const [],
      decreasedValue: '',
      decreasedValueAttributes: const [],
      hint: '',
      hintAttributes: const [],
      tooltip: '',
      textDirection: TextDirection.ltr,
      transform: Float64List(16),
      hitTestTransform: Float64List(16),
      childrenInTraversalOrder: Int32List(0),
      childrenInHitTestOrder: Int32List(0),
      additionalActions: Int32List(0),
      controlsNodes: null,
      inputType: ui.SemanticsInputType.none,
      locale: null,
      minValue: '0',
      maxValue: '9',
    );
    expect(sent.got[#label], '부탁해');
    expect(sent.got[#value], '다음');
    expect(sent.got[#maxValue], '9');
  });

  for (final lang in ['ko', 'en']) {
    testWidgets('화면 읽어 주기: 홈의 누르는 것에는 모두 이름이 있다 ($lang)', (t) async {
      final handle = t.ensureSemantics();
      await initializeDateFormatting();
      final c = AppController(storage: MemoryStorage(), clock: () => DateTime(2026, 12, 7, 10));
      await c.load();
      await c.setLang(lang);
      await c.onboard(goal: 'Pass', species: Species.sprout, petName: 'Bean');
      await c.setTutorialDone(true);
      t.view.physicalSize = const Size(390, 844) * 3;
      t.view.devicePixelRatio = 3;
      addTearDown(t.view.reset);
      await t.pumpWidget(HaruApp(controller: c));
      await t.pump(const Duration(milliseconds: 500));
      await expectLater(t, meetsGuideline(labeledTapTargetGuideline));
      await t.tap(find.byKey(const Key('page-1')));
      await t.pump(const Duration(milliseconds: 600));
      await expectLater(t, meetsGuideline(labeledTapTargetGuideline));
      await t.pumpWidget(const SizedBox());
      handle.dispose();
    });
  }
}

class _Spy implements ui.SemanticsUpdateBuilder {
  Map<Symbol, dynamic> got = {};
  @override
  dynamic noSuchMethod(Invocation i) => got = i.namedArguments;
}
