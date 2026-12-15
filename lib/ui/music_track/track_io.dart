import 'package:audioplayers/audioplayers.dart';

/// 휴대폰 앱: audioplayers로 반복 재생.
class MusicTrack {
  MusicTrack(this.asset);

  /// 예: music/day.m4a (assets/ 아래 경로)
  final String asset;
  AudioPlayer? _p;
  bool _started = false;
  bool _playing = false;

  AudioPlayer get _player => _p ??= AudioPlayer()..setReleaseMode(ReleaseMode.loop);

  /// 웹에서만 필요(사용자 동작 안에서 미리 깨우기).
  void prime() {}

  void play(double volume) {
    _playing = true;
    try {
      if (_started) {
        _player.setVolume(volume).then((_) => _player.resume()).catchError((_) {});
      } else {
        _started = true;
        _player.play(AssetSource(asset), volume: volume).catchError((_) {});
      }
    } catch (_) {}
  }

  void pause() {
    _playing = false;
    _p?.pause().catchError((_) {});
  }

  void setVolume(double v) => _p?.setVolume(v).catchError((_) {});

  bool get playing => _playing && _p?.state == PlayerState.playing;

  /// 앱(네이티브)은 볼륨 조절이 되고, 앞뒤 전환은 앱 생명주기로 받는다.
  static bool get volumeLocked => false;
  static void watchVisibility(void Function(bool hidden) onChange) {}
}
