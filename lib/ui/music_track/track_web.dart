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
  bool _priming = false;

  web.HTMLAudioElement get _audio {
    final old = _el;
    if (old != null) return old;
    final a = web.HTMLAudioElement()
      ..src = 'assets/assets/$asset'
      ..loop = true
      ..preload = 'auto';
    // 우리가 틀지 않았는데 재생되면(아이폰이 앱으로 돌아올 때 되살리거나, 잠금 화면 재생 버튼 등)
    // 바로 멈춘다. 여러 곡이 겹쳐 나오던 문제(12-15 사용자) 방지.
    a.addEventListener(
        'play',
        ((web.Event _) {
          if (!_want && !_priming) a.pause();
        }).toJS);
    return _el = a;
  }

  void prime() {
    final a = _audio;
    if (_want) return;
    _priming = true;
    a.muted = true;
    a.play().toDart.then((_) {
      _priming = false;
      if (!_want) a.pause();
      a.muted = false;
    }, onError: (_) {
      _priming = false;
      a.muted = false;
    });
  }

  /// 아이폰·아이패드 웹은 볼륨을 바꿀 수 없다(서서히 바꾸면 두 곡이 같이 크게 들림).
  static bool get volumeLocked {
    final ua = web.window.navigator.userAgent;
    return ua.contains('iPhone') || ua.contains('iPad') || (ua.contains('Macintosh') && web.window.navigator.maxTouchPoints > 1);
  }

  /// 페이지가 숨겨지거나(앱 전환·홈 화면) 다시 보일 때 알린다.
  static void watchVisibility(void Function(bool hidden) onChange) {
    void fire() => onChange(web.document.visibilityState == 'hidden');
    web.document.addEventListener('visibilitychange', ((web.Event _) => fire()).toJS);
    web.window.addEventListener('pagehide', ((web.Event _) => onChange(true)).toJS);
    web.window.addEventListener('pageshow', ((web.Event _) => fire()).toJS);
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
