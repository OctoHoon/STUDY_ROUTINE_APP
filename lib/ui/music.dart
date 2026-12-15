import 'dart:async';
import 'dart:io' show Platform;

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';

import 'music_track/track.dart';

/// 배경음 곡. assets/music/*.m4a (tools/audio/make_audio.py 로 직접 합성, 12-15 v2).
enum Bgm {
  /// 집에서 평소에: 포근한 도트풍(처음 만든 곡, 사용자 선택).
  day,

  /// 밤·펫이 잘 때: 드럼 없는 느린 피아노.
  night,

  /// 공부 기록 중: 아주 잔잔한 피아노.
  study,

  /// 운동 기록 중: 신나는 도트풍 댄스.
  workout,

  /// 취미 기록 중: 통통 튀는 우쿨렐레풍.
  hobby,

  /// 생활(청소·정리 등) 기록 중: 경쾌한 행진풍.
  life,

  /// 12-15 기록 중 백색소음(활동과 상관없이 골라 씀).
  rain,
  fire,
  birds,
  waves,
}

/// 기록 중에 고를 수 있는 소리. music = 활동별 음악.
const focusSounds = <String, String>{
  'music': '활동 음악',
  'fire': '장작 타는 소리',
  'rain': '빗소리',
  'birds': '새소리',
  'waves': '파도 소리',
};

/// 배경음은 한 곡씩 반복한다. 다른 앱 음악(유튜브·멜론 등)을 끊지 않고 함께 나오며,
/// 무음 모드에서는 소리가 나지 않는다(iOS ambient).
class MusicPlayer {
  MusicPlayer._();

  static bool enabled = true;

  /// 기록 중 활동 음악을 틀지(기본 켜짐, 기록 화면 버튼·설정에서 끔).
  static bool _focusOn = true;
  static bool get focusOn => _focusOn;
  static set focusOn(bool on) {
    if (_focusOn == on) return;
    _focusOn = on;
    _apply();
  }

  /// 곡 파일은 작게 만들어 두었다(아이폰 웹은 볼륨 조절이 안 됨).
  static const volume = 0.8;
  static final bool _testing = !kIsWeb && Platform.environment.containsKey('FLUTTER_TEST');

  /// 곡마다 재생기를 따로 둔다. 다른 곡으로 넘어갔다 돌아오면 멈췄던 자리부터 이어서 나오고,
  /// 바뀔 때는 서서히 줄었다 커진다(볼륨 조절이 되는 기기에서).
  static final _tracks = <Bgm, MusicTrack>{};
  static final _fades = <Bgm, Timer>{};
  static final _vol = <Bgm, double>{};
  static Bgm? _want;
  static Bgm? _playing;
  static bool _paused = false;
  static bool _ducked = false;

  /// 웹은 사용자가 화면을 한 번 누르기 전에는 소리를 낼 수 없다.
  static bool _unlocked = !kIsWeb;

  /// 효과음·배경음이 다른 앱 소리와 섞이도록 한 번 설정한다.
  static Future<void> setUp() async {
    if (_testing) return;
    MusicTrack.watchVisibility(pauseForBackground);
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

  static MusicTrack _track(Bgm b) => _tracks.putIfAbsent(b, () => MusicTrack('music/${b.name}.m4a'));

  /// 화면을 누를 때마다 부른다(사용자 동작 안). 처음에는 모든 곡을 깨워 두고,
  /// 그 뒤에는 나와야 할 곡이 멈춰 있으면(앱을 껐다 켰을 때 등) 다시 튼다.
  static void onUserGesture() {
    if (_testing) return;
    if (!_unlocked) {
      _unlocked = true;
      // 웹은 소리통이 하나라 한 번만 깨우면 된다.
      final t = _targetTrack();
      if (t == null) _track(Bgm.day).prime();
      _apply();
      return;
    }
    _enforce();
    final b = _playing;
    if (b != null && !_track(b).playing) {
      _vol[b] = _target;
      _track(b).play(_target);
    }
  }

  /// 지금 화면에 맞는 곡(null이면 끔).
  static void want(Bgm? b) {
    if (_want == b) return;
    _want = b;
    _apply();
  }

  static void setEnabled(bool on) {
    if (enabled == on) return;
    enabled = on;
    _apply();
  }

  /// 앱이 뒤로 가면 멈추고, 돌아오면 다시 튼다.
  static void pauseForBackground(bool paused) {
    if (_paused == paused) return;
    _paused = paused;
    if (paused && !_testing) {
      // 숨겨질 때는 페이드 중인 곡까지 모두 바로 멈춘다(아이폰은 뒤에서 타이머가 멈춰 페이드가 안 끝남).
      for (final f in _fades.values) {
        f.cancel();
      }
      _fades.clear();
      for (final t in _tracks.values) {
        t.pause();
      }
    }
    _apply(fast: true);
  }

  /// 지금 나와야 할 곡 말고는 모두 멈춘다(페이드 중인 곡은 둔다).
  static void _enforce() {
    for (final e in _tracks.entries) {
      if (e.key != _playing && !_fades.containsKey(e.key) && e.value.playing) e.value.pause();
    }
  }

  static Bgm? get playing => _playing;

  static double get _target => _ducked ? volume * 0.25 : volume;

  /// 진화 장면처럼 큰 연출 동안 배경음을 작게 줄인다.
  static void duck(bool on) {
    _ducked = on;
    final b = _playing;
    if (b != null && !_testing) _fade(b, _target, const Duration(milliseconds: 400));
  }

  static Bgm? _targetTrack() {
    final b = enabled && !_paused ? _want : null;
    if (b != null && b != Bgm.day && b != Bgm.night && !_focusOn) return null;
    return b;
  }

  static void _apply({bool fast = false}) {
    final b = _targetTrack();
    if (_testing) {
      _playing = b;
      return;
    }
    if (!_unlocked) return; // 첫 터치 때 onUserGesture()에서 다시 부른다
    if (b == _playing) return;
    final old = _playing;
    _playing = b;
    // 볼륨을 못 바꾸는 기기(아이폰 웹)는 서서히 바꾸지 않고 바로 바꾼다.
    if (MusicTrack.volumeLocked) fast = true;
    if (old != null) {
      if (fast) {
        _fades[old]?.cancel();
        _track(old).pause();
      } else {
        _fade(old, 0, const Duration(milliseconds: 700), then: () {
          if (_playing != old) _track(old).pause();
        });
      }
    }
    if (b != null) {
      _fades[b]?.cancel();
      _fades.remove(b);
      if (fast) {
        _vol[b] = _target;
        _track(b).play(_target);
      } else {
        _vol[b] = 0;
        _track(b).play(0);
        _fade(b, _target, const Duration(milliseconds: 1200), from: 0);
      }
    }
    _enforce();
  }

  static void _fade(Bgm b, double to, Duration d, {double? from, VoidCallback? then}) {
    _fades[b]?.cancel();
    final tr = _track(b);
    final start = from ?? _vol[b] ?? to;
    const steps = 12;
    var i = 0;
    _fades[b] = Timer.periodic(Duration(milliseconds: d.inMilliseconds ~/ steps), (t) {
      i++;
      final v = start + (to - start) * (i / steps);
      _vol[b] = v;
      tr.setVolume(v);
      if (i >= steps) {
        t.cancel();
        _fades.remove(b);
        then?.call();
      }
    });
  }
}

/// 지금 상태에 맞는 곡을 고른다. 기록 중이면 [activity] 곡(없으면 공부 곡).
Bgm pickBgm({required bool recording, required bool sleeping, Bgm? activity}) =>
    recording ? (activity ?? Bgm.study) : (sleeping ? Bgm.night : Bgm.day);
