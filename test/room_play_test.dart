import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:haru_sprout/domain/species.dart';
import 'package:haru_sprout/ui/widgets/room_stage.dart';

void main() {
  testWidgets('자꾸 찌르면 삐져서 "흥!"이 뜨고, 잠시 뒤 풀린다', (t) async {
    await t.pumpWidget(MaterialApp(
      home: Scaffold(
        body: SizedBox(
          width: 393,
          child: RoomStage(species: Species.cat, stage: 3, placements: const [], interactive: true),
        ),
      ),
    ));
    await t.pump(const Duration(milliseconds: 300));
    for (var i = 0; i < 4; i++) {
      await t.tap(find.byKey(const Key('petHit')));
      await t.pump(const Duration(milliseconds: 130));
    }
    expect(find.byKey(const Key('sulkBubble')), findsNothing);
    await t.tap(find.byKey(const Key('petHit')));
    await t.pump(const Duration(milliseconds: 130));
    expect(find.byKey(const Key('sulkBubble')), findsOneWidget);
    await t.pump(const Duration(seconds: 6));
    expect(find.byKey(const Key('sulkBubble')), findsNothing);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('말풍선이 있으면 쓰다듬을 때·삐질 때 말이 바뀐다', (t) async {
    await t.pumpWidget(MaterialApp(
      home: Scaffold(
        body: SizedBox(
          width: 393,
          child: RoomStage(species: Species.cat, stage: 3, placements: const [], interactive: true, bubble: '안녕'),
        ),
      ),
    ));
    await t.pump(const Duration(milliseconds: 300));
    await t.tap(find.byKey(const Key('petHit')));
    await t.pump(const Duration(milliseconds: 130));
    expect(find.text('헤헤, 좋아!'), findsOneWidget);
    for (var i = 0; i < 4; i++) {
      await t.tap(find.byKey(const Key('petHit')));
      await t.pump(const Duration(milliseconds: 130));
    }
    expect(find.text('흥! 그만 찔러…'), findsOneWidget);
    await t.pump(const Duration(seconds: 6));
    expect(find.text('안녕'), findsOneWidget);
    await t.pumpWidget(const SizedBox());
  });
}
