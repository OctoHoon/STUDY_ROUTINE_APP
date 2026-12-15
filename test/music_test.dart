import 'package:flutter_test/flutter_test.dart';
import 'package:haru_sprout/data/app_state.dart';
import 'package:haru_sprout/ui/music.dart';

void main() {
  test('기록 중엔 활동별 곡(운동=신나는 곡), 펫이 자면 밤 곡, 아니면 낮 곡', () {
    expect(pickBgm(recording: true, sleeping: true), Bgm.study);
    expect(pickBgm(recording: true, sleeping: false, recordingExercise: true), Bgm.workout);
    expect(pickBgm(recording: false, sleeping: true), Bgm.night);
    expect(pickBgm(recording: false, sleeping: false), Bgm.day);
  });
  test('배경음 설정은 저장된다(기본 켜짐)', () {
    final s = AppState()..musicOn = false;
    final again = AppState.fromJsonString(s.toJsonString());
    expect(again.musicOn, isFalse);
    expect(again.focusMusicOn, isFalse); // 기록 중 음악은 기본 꺼짐
    expect(AppState.fromJsonString(AppState().toJsonString()).musicOn, isTrue);
  });
}
