import 'package:flutter_test/flutter_test.dart';
import 'package:haru_sprout/domain/species.dart';
import 'package:haru_sprout/ui/widgets/house_stage.dart';
import 'package:haru_sprout/ui/widgets/house_sizes.dart';
import 'package:haru_sprout/ui/widgets/pet_bounds.dart';
import 'package:haru_sprout/ui/widgets/pet_scale.dart';
import 'package:haru_sprout/ui/widgets/pet_sprite.dart';

void main() {
  test('책상에 앉은 펫은 어느 종·단계든 몸 절반 넘게 등받이 위로 보인다', () {
    final chair = houseFurnitureSizes['chair_back']!.$2;
    for (final s in Species.values) {
      for (var i = 0; i <= s.lastStage; i++) {
        final b = petClockBounds['${s.name}/s${i + 1}'];
        if (b == null || !hasRigFor(s, i)) continue;
        final body = (88 - b[1]) * petSizeScale(s, i);
        final seen = 12 + houseSeatLift(s, i) + body - chair;
        expect(seen / body, greaterThan(0.5), reason: '${s.name} ${i + 1}단계');
      }
    }
    expect(houseSeatLift(Species.sprout, 0), greaterThan(5));
  });
}
