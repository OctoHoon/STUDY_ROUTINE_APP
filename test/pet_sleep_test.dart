import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:haru_sprout/domain/species.dart';
import 'package:haru_sprout/ui/widgets/pet_rigs.dart';
import 'package:haru_sprout/ui/widgets/pet_sprite.dart';

void main() {
  test('잠 그림(가로 sleep, 세로 sleepv)은 부르는 파일이 모두 있다', () {
    for (final s in Species.values) {
      for (var st = 0; st < 9; st++) {
        for (final a in ['sleep', 'sleepv']) {
          if (!hasAnim(s, st, a)) continue;
          for (var i = 0; i < 20; i++) {
            expect(File(petAnimFrame(s, st, a, i)).existsSync(), isTrue, reason: petAnimFrame(s, st, a, i));
          }
        }
      }
    }
  });

  test('세로 침대에서 새 그림을 쓰기로 고른 펫에는 sleepv가 없다', () {
    for (final k in ['shihtzu2', 'jelly5', 'sprout2', 'cat2', 'tiger2', 'octopus4', 'tree4', 'frog3', 'frog4', 'jelly2', 'witch3']) {
      expect(petRigs[k]!.containsKey('sleepv'), isFalse, reason: k);
    }
    expect(petRigs.values.where((r) => r.containsKey('sleepv')).length, 43);
  });
}
