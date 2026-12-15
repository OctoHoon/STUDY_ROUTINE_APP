import 'dart:io' show Platform;

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';

/// 배경음 곡. assets/music/*.m4a (tools/audio/make_audio.py 로 직접 합성, 12-15 v2).
enum Bgm {
  /// 집에서 평소에: 로파이풍 전자 피아노와 브러시 드럼.
  day,

  /// 밤·펫이 잘 때: 드럼 없는 느린 피아노.
  night,

  /// 공부·취미·생활 기록 중: 아주 잔잔한 피아노.
  study,

  /// 운동 기록 중: 신나는 도트풍 댄스.
  workout,
}

/// 배경음은 한 곡씩 반복한다. 다른 앱 음악(유튜브·멜론 등)을 끊지 않고 함께 나오며,
/// 무음 모드에서는 소리가 나지 않는다(iOS ambient).
class MusicPlayer {
  MusicPlayer._();

  static bool enabled = true;

  /// 기록 중에도 활동 음악을 틀지(기본 꺼짐: 활동할 땐 조용하게).
  static bool focusOn = false;

  static const volume = 0.32;
  static final bool _testing = !kIsWeb && Platform.environment.containsKey('FLUTTER_TEST');
  static AudioPlayer? _player;
  static Bgm? _want;
  static Bgm? _playing;
  static bool _paused = false;

  /// 웹은 사용자가 화면을 한 번 누르기 전에는 소리를 낼 수 없다.
  static bool _unlocked = !kIsWeb;

  /// 효과음·배경음이 다른 앱 소리와 섞이도록 한 번 설정한다.
  static Future<void> setUp() async {
    if (_testing) return;
    try {
      await AudioPlayer.global.setAudioContext(AudioContext(
        iOS: AudioContextIOS(category: AVAudioSessionCategory.ambient, options: const {AVAudioSessionOptions.mixWithOthers}),
        android: const AudioContextAndroid(
          usageType: AndroidUsageType.game,
          contentType: AndroidContentType.music,
          audioFocus: AndroidAudioFocus.none,
        ),
      ));
    } catch (_) {}
  }

  static void unlock() {
    if (_unlocked) return;
    _unlocked = true;
    _apply();
  }

  /// 지금 화면에 맞는 곡(null이면 끔).
  static void want(Bgm? b) {
    if (_want == b) return;
    _want = b;
    _apply();
  }

  static void setEnabled(bool on) {
    enabled = on;
    _apply();
  }

  /// 앱이 뒤로 가면 멈추고, 돌아오면 다시 튼다.
  static void pauseForBackground(bool paused) {
    _paused = paused;
    if (paused) {
      _player?.pause().catchError((_) {});
    } else {
      _playing = null;
      _apply();
    }
  }

  static Bgm? get playing => _playing;

  /// 진화 장면처럼 큰 연출 동안 배경음을 작게 줄인다.
  static void duck(bool on) {
    if (_testing) return;
    _player?.setVolume(on ? volume * 0.25 : volume).catchError((_) {});
  }

  static void _apply() {
    final b = enabled && !_paused ? _want : null;
    if ((b == Bgm.study || b == Bgm.workout) && !focusOn) return _stop();
    if (b == null) return _stop();
    if (_testing || !_unlocked) {
      _playing = b;
      return;
    }
    if (b == _playing && _player?.state == PlayerState.playing) return;
    _playing = b;
    try {
      final p = _player ??= AudioPlayer()..setReleaseMode(ReleaseMode.loop);
      p.stop().then((_) => p.play(AssetSource('music/${b.name}.m4a'), volume: volume)).catchError((_) {});
    } catch (_) {}
  }

  static void _stop() {
    _playing = null;
    _player?.stop().catchError((_) {});
  }
}

/// 지금 상태에 맞는 곡을 고른다. [recordingExercise]는 기록 중일 때만 의미가 있다.
Bgm pickBgm({required bool recording, required bool sleeping, bool recordingExercise = false}) =>
    recording ? (recordingExercise ? Bgm.workout : Bgm.study) : (sleeping ? Bgm.night : Bgm.day);
