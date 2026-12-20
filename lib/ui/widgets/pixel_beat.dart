import 'dart:async';
import 'package:flutter/foundation.dart';

/// 도트 그림 움직임(펫 걸음·시계 위 펫)을 한 박자에 맞춰 넘긴다.
/// 화면마다 따로 타이머를 돌리면 서로 어긋나 초당 그리는 횟수가 늘어나서, 하나로 모았다(배터리).
class PixelBeat {
  PixelBeat._();
  static const period = Duration(milliseconds: 120);
  static final _subs = <VoidCallback>{};
  static Timer? _t;

  static void add(VoidCallback f) {
    _subs.add(f);
    _t ??= Timer.periodic(period, (_) {
      for (final s in List.of(_subs)) {
        if (_subs.contains(s)) s();
      }
    });
  }

  static void remove(VoidCallback f) {
    _subs.remove(f);
    if (_subs.isEmpty) {
      _t?.cancel();
      _t = null;
    }
  }
}
