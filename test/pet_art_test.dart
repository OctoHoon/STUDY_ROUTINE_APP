import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:haru_sprout/domain/chatter.dart';
import 'package:haru_sprout/domain/species.dart';
import 'package:haru_sprout/ui/widgets/pet_rigs.dart';
import 'package:haru_sprout/ui/widgets/pet_sprite.dart';

void main() {
  test('동작 표의 프레임이 모두 파일로 있고, 남는 프레임도 없다', () {
    petRigs.forEach((k, anims) {
      final dir = 'assets/pets/${k.substring(0, k.length - 1)}/s${k[k.length - 1]}';
      anims.forEach((a, n) {
        for (var i = 0; i < n; i++) {
          expect(File('$dir/${a}_${'$i'.padLeft(3, '0')}.png').existsSync(), isTrue, reason: '$dir $a $i');
        }
        expect(File('$dir/${a}_${'$n'.padLeft(3, '0')}.png').existsSync(), isFalse, reason: '$dir $a 남는 프레임');
      });
    });
  });

  test('알을 뺀 모든 단계에 뒷모습 걷기와 기본 반응이 있다', () {
    petRigs.forEach((k, anims) {
      if (k.endsWith('1')) return;
      for (final a in ['walk_south', 'walk_east', 'walk_north', 'eat', 'cheer', 'sulk', 'hobby', 'sleep']) {
        expect(anims.containsKey(a), isTrue, reason: '$k $a');
      }
    });
  });

  test('종마다 고유한 말이 있고 기록 중 말은 시간에 따라 바뀐다', () {
    final all = [for (final s in Species.values) ...speciesLines(s)];
    expect(all.toSet().length, all.length);
    expect(activityLine('study', 0), '집중 중… 방해 금지!');
    expect({for (var m = 0; m < 16; m += 4) activityLine('life', m)}.length, 4);
    expect(activityLine('hobby', 61), '벌써 1시간째야! 대단해!');
  });

  testWidgets('PetMotion은 몇 번 움직이고 멈춘다', (t) async {
    await t.pumpWidget(const MaterialApp(home: Center(child: PetMotion(species: Species.reindeer, stage: 3, size: 120))));
    String asset() => (t.widget<PixelImage>(find.byType(PixelImage))).asset;
    final first = asset();
    expect(first, contains('cheer'));
    await t.pump(const Duration(milliseconds: 250));
    expect(asset(), isNot(first));
    await t.pump(const Duration(seconds: 5));
    final end = asset();
    await t.pump(const Duration(seconds: 1));
    expect(asset(), end);
  });
}
