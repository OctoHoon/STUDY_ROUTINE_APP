import 'dart:js_interop';

import 'package:web/web.dart' as web;

/// 웹: <audio> 요소를 곡마다 하나씩 두고 계속 다시 쓴다.
/// 아이폰 사파리는 사용자가 누르는 순간 한 번 재생한 요소만 나중에 다시 틀 수 있어서,
/// 첫 터치 때 [prime]으로 소리 없이 한 번 틀었다 멈춰 둔다. (아이폰은 볼륨 조절이 안 돼서
/// 곡 파일 자체를 작게 만들었다.)
class MusicTrack {
  MusicTrack(this.asset);

  final String asset;

  /// 웹에서는 <audio> 하나만 쓴다. 곡을 바꿀 때 주소만 바꾸므로 두 곡이 절대 겹치지 않는다
  /// (12-15 사용자: 여러 곡·백색소음이 한꺼번에 들림). 아이폰은 첫 터치 때 이 하나만 깨우면 된다.
  static web.HTMLAudioElement? _shared;
  static MusicTrack? _owner;
  static bool _priming = false;

  double _pos = 0;
  bool _want = false;

  /// 잠깐 소리만 죽인다(재생은 계속). 기록 시작 종이 울리는 동안 쓴다.
  /// 아이폰은 터치 없이 나중에 play()를 부르면 막히니, 곡은 터치 때 틀어 두고 소리만 나중에 켠다.
  static bool hushed = false;
  static void setHushed(bool h) {
    hushed = h;
    _shared?.muted = h;
  }

  static web.HTMLAudioElement get _audio {
    final old = _shared;
    if (old != null) return old;
    final a = web.HTMLAudioElement()
      ..loop = true
      ..preload = 'auto';
    // 우리가 틀지 않았는데 재생되면(아이폰이 앱으로 돌아올 때 되살리기 등) 바로 멈춘다.
    a.addEventListener(
        'play',
        ((web.Event _) {
          if (!(_owner?._want ?? false) && !_priming) a.pause();
        }).toJS);
    return _shared = a;
  }

  /// 첫 터치 때 소리 없이 한 번 틀었다 멈춰 둔다(아이폰 잠금 풀기).
  void prime() {
    final a = _audio;
    if (_owner?._want ?? false) return;
    if (_priming) return;
    _priming = true;
    if (a.src.isEmpty) a.src = 'assets/assets/$asset';
    a.muted = true;
    a.play().toDart.then((_) {
      _priming = false;
      if (!(_owner?._want ?? false)) a.pause();
      a.muted = hushed;
    }, onError: (_) {
      _priming = false;
      a.muted = hushed;
    });
  }

  /// 웹은 곡을 서서히 바꾸지 않는다(하나의 소리통이라 겹칠 수 없음).
  static bool get volumeLocked => true;

  /// 페이지가 숨겨지거나(앱 전환·홈 화면) 다시 보일 때 알린다.
  static void watchVisibility(void Function(bool hidden) onChange) {
    void fire() => onChange(web.document.visibilityState == 'hidden');
    web.document.addEventListener('visibilitychange', ((web.Event _) => fire()).toJS);
    web.window.addEventListener('pagehide', ((web.Event _) => onChange(true)).toJS);
    web.window.addEventListener('pageshow', ((web.Event _) => fire()).toJS);
  }

  void play(double volume) {
    final a = _audio;
    final prev = _owner;
    if (prev != this) {
      if (prev != null) {
        prev._pos = a.currentTime.toDouble();
        prev._want = false;
      }
      _owner = this;
      a.pause();
      a.src = 'assets/assets/$asset';
      final at = _pos;
      if (at > 0) {
        a.addEventListener(
            'loadedmetadata',
            ((web.Event _) {
              if (_owner == this) a.currentTime = at;
            }).toJS);
      }
    }
    _want = true;
    a.muted = hushed;
    a.volume = volume.clamp(0.0, 1.0);
    if (a.paused) a.play().toDart.then((_) {}, onError: (_) {});
  }

  void pause() {
    _want = false;
    if (_owner == this) {
      final a = _shared;
      if (a != null) {
        _pos = a.currentTime.toDouble();
        a.pause();
      }
    }
  }

  void setVolume(double v) {
    if (_owner == this) _shared?.volume = v.clamp(0.0, 1.0);
  }

  bool get playing => _want && _owner == this && _shared != null && !_shared!.paused;
}
