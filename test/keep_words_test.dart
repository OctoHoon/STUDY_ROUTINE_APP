import 'package:flutter_test/flutter_test.dart';
import 'package:haru_sprout/ui/keep_words.dart';

String _plain(String s) => s.replaceAll('\u2060', '');

void main() {
  test('말풍선 줄바꿈: 쉼표 뒤에서 나눈다', () {
    expect(_plain(bubbleLines('물 주는 마음, 다 느껴져. 고마워!')), '물 주는 마음,\n다 느껴져. 고마워!');
  });

  test('말풍선 줄바꿈: 물결표 뒤에서 나눈다', () {
    expect(_plain(bubbleLines('흥얼흥얼~ 이 시간이 좋아!')), '흥얼흥얼~\n이 시간이 좋아!');
  });

  test('말풍선 줄바꿈: 짧은 말은 한 줄, 영어는 더 길게 한 줄', () {
    expect(_plain(bubbleLines('헤헤, 좋아!')), '헤헤, 좋아!');
    expect(_plain(bubbleLines('Rest well to run well.')), 'Rest well to run well.');
  });
}
