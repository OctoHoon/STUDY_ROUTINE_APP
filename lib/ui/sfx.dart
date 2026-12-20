import 'dart:io' show Platform;

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';

/// 짧은 도트 게임풍 효과음. assets/sfx/*.wav (직접 합성한 소리).
enum Sfx { tap, start, stop, seed, stamp, evolve, cheer, buy, poke, sulk, lift, drop, eat, goal, hatch, rise, bellStart, bellDone }

class SfxPlayer {
  SfxPlayer._();

  /// 설정에서 끌 수 있다. 테스트에서는 꺼 둔다.
  static bool enabled = true;
  static final bool _testing = !kIsWeb && Platform.environment.containsKey('FLUTTER_TEST');
  static final _players = <Sfx, AudioPlayer>{};

  static void play(Sfx s) {
    if (!enabled || _testing) return;
    try {
      // 긴 학교 종은 짧은 소리용 재생기(lowLatency)로는 잘릴 수 있어 일반 재생기로.
      final long = s == Sfx.bellStart || s == Sfx.bellDone;
      final p = _players.putIfAbsent(
          s,
          () => AudioPlayer()
            // 재생 위치는 안 쓴다. 기본값(FramePositionUpdater)은 소리가 나는 내내 화면을 매 프레임 다시 그려 배터리를 먹는다.
            ..positionUpdater = null
            ..setPlayerMode(long ? PlayerMode.mediaPlayer : PlayerMode.lowLatency));
      p.stop().then((_) => p.play(AssetSource('sfx/${s.name}.wav'), volume: 0.6)).catchError((_) {});
    } catch (_) {
      // 소리가 안 나도 앱은 그대로 쓴다.
    }
  }
}
