import 'package:audioplayers/audioplayers.dart';

/// 휴대폰 앱: audioplayers로 반복 재생.
class MusicTrack {
  MusicTrack(this.asset);

  /// 예: music/day.m4a (assets/ 아래 경로)
  final String asset;
  AudioPlayer? _p;
  bool _started = false;
  bool _playing = false;

  double _vol = 1;
  static final _all = <MusicTrack>[];

  /// 잠깐 소리만 죽인다(재생은 계속).
  static bool hushed = false;
  static void setHushed(bool h) {
    hushed = h;
    for (final t in _all) {
      t._p?.setVolume(h ? 0 : t._vol).catchError((_) {});
    }
  }

  // 재생 위치는 안 쓴다. 기본값(FramePositionUpdater)은 음악이 나오는 내내 화면을 매 프레임 다시 그려 배터리를 먹는다.
  AudioPlayer get _player => _p ??= AudioPlayer()
    ..positionUpdater = null
    ..setReleaseMode(ReleaseMode.loop);

  /// 웹에서만 필요(사용자 동작 안에서 미리 깨우기).
  void prime() {}

  void play(double volume) {
    _playing = true;
    _vol = volume;
    if (!_all.contains(this)) _all.add(this);
    if (hushed) volume = 0;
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

  void setVolume(double v) {
    _vol = v;
    _p?.setVolume(hushed ? 0 : v).catchError((_) {});
  }

  bool get playing => _playing && _p?.state == PlayerState.playing;

  /// 앱(네이티브)은 볼륨 조절이 되고, 앞뒤 전환은 앱 생명주기로 받는다.
  static bool get volumeLocked => false;
  static void watchVisibility(void Function(bool hidden) onChange) {}
}
