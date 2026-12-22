import 'package:flutter_test/flutter_test.dart';
import 'package:haru_sprout/domain/species.dart';

void main() {
  test('새싹이는 씨앗→새싹→꽃 3단계로 빨리 자란다', () {
    const s = Species.sprout;
    expect(s.lastStage, 2);
    expect(s.names, ['1단계', '2단계', '3단계']);
    expect(s.stageFor(29), 0);
    expect(s.stageFor(30), 1);
    expect(s.stageFor(300), 2);
    expect(s.stageFor(99999), 2);
    expect(s.hoursToAdult, 5);
    expect(s.starter, isFalse);
  });

  test('다른 종은 그대로 5단계', () {
    expect(Species.cat.lastStage, 4);
    expect(Species.cat.names.length, 5);
  });
}
