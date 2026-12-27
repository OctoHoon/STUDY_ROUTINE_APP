import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:haru_sprout/domain/house.dart';
import 'package:haru_sprout/domain/house_shadows.dart';
import 'package:haru_sprout/ui/widgets/house_shadow.dart';

void main() {
  test('바닥에 놓는 가구는 모든 방향의 그림자 모양이 있다', () {
    for (final id in houseFootprints.keys) {
      if (id.startsWith('rug_')) continue; // 러그는 그림 모양 그대로 그림자를 깐다.
      for (var r = 0; r < houseTurnCount(id); r++) {
        if (houseFrontBackOnly(id) && r.isOdd) continue; // 옆으로는 안 돌리는 가구.
        final p = HousePlacement(itemId: id, x: 0, y: 0, rot: r);
        final key = p.quarterTurns == 0 ? p.artId : '${p.artId}@${p.quarterTurns}';
        expect(houseShadowShapes.containsKey(key), isTrue, reason: '$key: tools/house/shadow_shapes.py 를 다시 돌리세요');
      }
    }
  });

  test('그림자는 가구 폭만큼 깔리고, 좌우를 뒤집어도 오른쪽 아래로 진다', () {
    for (final flipped in [false, true]) {
      final s = HouseShadow.of('desk_wood', const Offset(200, 100), 91, 69, flipped: flipped);
      double min(List<Offset> l) => l.map((p) => p.dx).reduce((a, b) => a < b ? a : b);
      double max(List<Offset> l) => l.map((p) => p.dx).reduce((a, b) => a > b ? a : b);
      expect(max(s.contact) - min(s.contact), greaterThan(80));
      expect(max(s.cast), greaterThan(max(s.contact) + 5));
      expect(min(s.cast), closeTo(min(s.contact), 0.01));
    }
  });
}
