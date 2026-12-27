import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:haru_sprout/domain/species.dart';
import 'package:haru_sprout/ui/widgets/pet_sprite.dart';

void main() {
  test('잠 그림은 부르는 파일이 모두 있다', () {
    for (final s in Species.values) {
      for (var st = 0; st < 9; st++) {
        if (!hasAnim(s, st, 'sleep')) continue;
        for (var i = 0; i < 20; i++) {
          expect(File(petAnimFrame(s, st, 'sleep', i)).existsSync(), isTrue, reason: petAnimFrame(s, st, 'sleep', i));
        }
      }
    }
  });
}
