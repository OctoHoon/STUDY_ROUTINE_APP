import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:haru_sprout/domain/species.dart';
import 'package:haru_sprout/ui/screens/evolve_scene.dart';

void main() {
  testWidgets('진화 장면: 예고 → 번쩍 → 새 모습 공개, 누르면 건너뛰고 좋아요로 닫힌다', (t) async {
    await t.pumpWidget(MaterialApp(
      home: Builder(
        builder: (ctx) => TextButton(
          onPressed: () => showEvolveScene(ctx, species: Species.cat, from: 2, to: 3, name: '구름이'),
          child: const Text('go'),
        ),
      ),
    ));
    await t.tap(find.text('go'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 500));
    expect(find.textContaining('모습이'), findsOneWidget);
    await t.pump(const Duration(seconds: 2));
    expect(find.text('빛이 나고 있어요…!'), findsOneWidget);
    await t.tap(find.byKey(const Key('evolveTitle'))); // 건너뛰기
    await t.pump(const Duration(milliseconds: 100));
    expect(find.text('구름이가 청소년으로 자랐어요!'), findsOneWidget);
    await t.pump(const Duration(seconds: 1));
    await t.tap(find.byKey(const Key('evolveOk')));
    await t.pump();
    await t.pump(const Duration(milliseconds: 500));
    expect(find.byKey(const Key('evolveOk')), findsNothing);
  });
  test('조사', () {
    expect(iGa('구름이'), '구름이가');
    expect(iGa('콩'), '콩이');
    expect(euro('어른'), '어른으로');
    expect(euro('아기'), '아기로');
    expect(euro('꽃'), '꽃으로');
  });
}
