import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:haru_sprout/domain/house.dart';
import 'package:haru_sprout/domain/species.dart';
import 'package:haru_sprout/ui/widgets/house_stage.dart';

void main() {
  testWidgets('방 끝 칸에 놓은 가구 그림이 옆벽을 넘지 않는다', (t) async {
    final room = houseRoomById(startRoomId);
    for (final id in houseFootprints.keys) {
      for (var r = 0; r < houseTurnCount(id); r++) {
        if (houseFrontBackOnly(id) && r.isOdd) continue;
        final w = HousePlacement(itemId: id, x: 0, y: 0, rot: r).w;
        for (final x in [room.x, room.x + room.w - w]) {
          final p = HousePlacement(itemId: id, x: x, y: room.floorTop + 2, rot: r);
          await t.pumpWidget(MaterialApp(
            home: HouseStage(species: Species.cat, stage: 4, showPet: false, rooms: const {startRoomId}, placements: [p]),
          ));
          final box = t.widget<Positioned>(find.byKey(ValueKey('hf-${p.key}')));
          final size = t.getSize(find.byKey(ValueKey('hf-${p.key}')));
          expect(box.left!, greaterThanOrEqualTo(room.rect.left), reason: '$id 방향 $r 왼쪽 끝');
          expect(box.left! + size.width, lessThanOrEqualTo(room.rect.right), reason: '$id 방향 $r 오른쪽 끝');
        }
      }
    }
  });
}
