import 'dart:js_interop';

import 'package:web/web.dart' as web;

/// 웹: <audio> 요소를 곡마다 하나씩 두고 계속 다시 쓴다.
/// 아이폰 사파리는 사용자가 누르는 순간 한 번 재생한 요소만 나중에 다시 틀 수 있어서,
/// 첫 터치 때 [prime]으로 소리 없이 한 번 틀었다 멈춰 둔다. (아이폰은 볼륨 조절이 안 돼서
/// 곡 파일 자체를 작게 만들었다.)
class MusicTrack {
  MusicTrack(this.asset);

  final String asset;
  web.HTMLAudioElement? _el;
  bool _want = false;

  web.HTMLAudioElement get _audio => _el ??= (web.HTMLAudioElement()
    ..src = 'assets/assets/$asset'
    ..loop = true
    ..preload = 'auto');

  void prime() {
    final a = _audio;
    if (_want) return;
    a.muted = true;
    a.play().toDart.then((_) {
      if (!_want) a.pause();
      a.muted = false;
    }, onError: (_) {
      a.muted = false;
    });
  }

  void play(double volume) {
    _want = true;
    final a = _audio;
    a.muted = false;
    a.volume = volume;
    if (a.paused) a.play().toDart.then((_) {}, onError: (_) {});
  }

  void pause() {
    _want = false;
    _el?.pause();
  }

  void setVolume(double v) {
    final a = _el;
    if (a != null) a.volume = v.clamp(0.0, 1.0);
  }

  bool get playing => _want && _el != null && !_el!.paused;
}
