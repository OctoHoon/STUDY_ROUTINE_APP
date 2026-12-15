import 'package:flutter_test/flutter_test.dart';
import 'package:haru_sprout/data/app_state.dart';
import 'package:haru_sprout/ui/music.dart';

void main() {
  test('기록 중엔 빗소리, 펫이 자면 자장가, 아니면 낮 곡', () {
    expect(pickBgm(recording: true, sleeping: true), Bgm.focus);
    expect(pickBgm(recording: false, sleeping: true), Bgm.night);
    expect(pickBgm(recording: false, sleeping: false), Bgm.day);
  });
  test('배경음 설정은 저장된다(기본 켜짐)', () {
    final s = AppState()..musicOn = false;
    final again = AppState.fromJsonString(s.toJsonString());
    expect(again.musicOn, isFalse);
    expect(again.focusMusicOn, isTrue);
    expect(AppState.fromJsonString(AppState().toJsonString()).musicOn, isTrue);
  });
}
