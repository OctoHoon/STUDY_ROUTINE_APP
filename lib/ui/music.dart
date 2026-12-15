import 'dart:async';
import 'dart:io' show Platform;

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';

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
}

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

  static const volume = 0.32;
  static final bool _testing = !kIsWeb && Platform.environment.containsKey('FLUTTER_TEST');

  /// 곡마다 플레이어를 따로 둔다. 화면이 바뀌어 다른 곡으로 넘어갔다 돌아오면
  /// 멈췄던 자리부터 이어서 나오고, 바뀔 때는 서서히 줄었다 커진다.
  /// (웹·아이폰은 한 번 소리를 낸 재생기만 나중에 다시 틀 수 있어서, 첫 터치 때 모두 깨워 둔다.)
  static final _players = <Bgm, AudioPlayer>{};
  static final _started = <Bgm>{};
  static final _fades = <Bgm, Timer>{};
  static Bgm? _want;
  static Bgm? _playing;
  static bool _paused = false;
  static bool _ducked = false;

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

  static AudioPlayer _player(Bgm b) => _players.putIfAbsent(b, () => AudioPlayer()..setReleaseMode(ReleaseMode.loop));

  /// 첫 터치(사용자 동작) 안에서 모든 곡의 재생기를 소리 없이 한 번 틀었다 멈춰 둔다.
  static void unlock() {
    if (_unlocked) return;
    _unlocked = true;
    if (kIsWeb && !_testing) {
      for (final b in Bgm.values) {
        if (b == (enabled && !_paused ? _want : null)) continue;
        try {
          final p = _player(b);
          p.play(AssetSource('music/${b.name}.m4a'), volume: 0).then((_) {
            if (_playing != b) p.pause();
          }).catchError((_) {});
          _started.add(b);
        } catch (_) {}
      }
    }
    _apply();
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
    _apply(fast: true);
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
    if (!_unlocked) return; // 첫 터치 뒤 unlock()에서 다시 부른다
    if (b == _playing) return;
    final old = _playing;
    _playing = b;
    final out = fast ? const Duration(milliseconds: 120) : const Duration(milliseconds: 700);
    if (old != null) {
      _fade(old, 0, out, then: () {
        if (_playing != old) _players[old]?.pause().catchError((_) {});
      });
    }
    if (b != null) {
      try {
        final p = _player(b);
        if (_started.contains(b)) {
          p.setVolume(0).then((_) => p.resume()).catchError((_) {});
        } else {
          _started.add(b);
          p.play(AssetSource('music/${b.name}.m4a'), volume: 0).catchError((_) {});
        }
        _fade(b, _target, const Duration(milliseconds: 1200), from: 0);
      } catch (_) {}
    }
  }

  static final _vol = <Bgm, double>{};

  static void _fade(Bgm b, double to, Duration d, {double? from, VoidCallback? then}) {
    _fades[b]?.cancel();
    final p = _players[b];
    if (p == null) return;
    final start = from ?? _vol[b] ?? 0;
    const steps = 12;
    var i = 0;
    _fades[b] = Timer.periodic(Duration(milliseconds: d.inMilliseconds ~/ steps), (t) {
      i++;
      final v = start + (to - start) * (i / steps);
      _vol[b] = v;
      p.setVolume(v).catchError((_) {});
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
