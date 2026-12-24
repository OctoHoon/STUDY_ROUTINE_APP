import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../domain/house.dart';
import '../../domain/house_shadows.dart';

/// 집 안 그림자 색. 벽 아래 그림자(shade_<k>.png)와 같은 갈색, 빛은 왼쪽 위에서 온다.
const houseShadowColor = Color(0xFF1E0A00);

/// 벽 장식이 벽에, 러그가 바닥에 드리우는 그림자가 밀리는 만큼.
const houseWallShadowOffset = Offset(3, 4);
const houseRugShadowOffset = Offset(1, 2);

/// 가구 한 점의 그림자 모양. [contact]는 바닥에 닿는 자리, [cast]는 오른쪽 아래로 드리우는 그림자.
class HouseShadow {
  const HouseShadow(this.contact, this.cast);
  final List<Offset> contact, cast;

  /// [base]는 그림 아래 가운데, [w]·[h]는 화면에 그리는 크기, [scale]은 그림 원본에서 줄이거나 키운 비율.
  factory HouseShadow.of(String artId, Offset base, double w, double h, {double scale = 1, bool flipped = false, int quarterTurns = 0}) {
    final raw = houseShadowShapes[quarterTurns == 0 ? artId : '$artId@$quarterTurns'] ?? houseShadowShapes[artId];
    final k = flipped ? -scale : scale;
    final foot = raw == null
        ? [Offset(-w * 0.4, -8), Offset(w * 0.4, -8), Offset(w * 0.4, 0), Offset(-w * 0.4, 0)]
        : [for (var i = 0; i < raw.length; i += 2) Offset(raw[i] * k, raw[i + 1] * scale)];
    final left = foot.map((p) => p.dx).reduce(math.min), right = foot.map((p) => p.dx).reduce(math.max);
    // 닿는 자리는 발끝보다 조금 넓게 깔아 다리 사이와 발밑이 어두워 보이게.
    final contact = [
      for (final p in foot) ...[base + p + const Offset(-1, 1), base + p + const Offset(2, 2)],
    ];
    // 키가 클수록 길게. 바닥에 누운 듯 보이게 옆으로 더 민다.
    final reach = (h * 0.16).clamp(5.0, 14.0);
    final cast = [
      ...contact,
      for (final p in foot) base + p + Offset(reach, 2 + reach * 0.3),
    ];
    // 받침보다 위가 넓은 가구(식탁·화분·스탠드)는 윗부분 그림자도 옅게.
    if (right - left < w * 0.7) {
      final cx = base.dx + (left + right) / 2 + reach * 0.5, cy = base.dy - 2;
      for (var i = 0; i < 16; i++) {
        final a = i * math.pi / 8;
        cast.add(Offset(cx + math.cos(a) * w * 0.4, cy + math.sin(a) * math.min(w * 0.11, 9)));
      }
    }
    return HouseShadow(convexHull(contact), convexHull(cast));
  }
}

/// 볼록 껍질.
List<Offset> convexHull(List<Offset> points) {
  final ps = [...points]..sort((a, b) => a.dx != b.dx ? a.dx.compareTo(b.dx) : a.dy.compareTo(b.dy));
  List<Offset> half(Iterable<Offset> src) {
    final h = <Offset>[];
    for (final p in src) {
      while (h.length >= 2) {
        final u = h.last - h[h.length - 2], v = p - h[h.length - 2];
        if (u.dx * v.dy - u.dy * v.dx > 0) break;
        h.removeLast();
      }
      h.add(p);
    }
    return h..removeLast();
  }

  return [...half(ps), ...half(ps.reversed)];
}

/// 볼록 다각형을 도트처럼 한 줄씩 네모로 채운다(가구 그림이 도트라 매끈한 테두리는 겉돈다).
void addPixelRows(Path path, List<Offset> poly) {
  final top = poly.map((p) => p.dy).reduce(math.min).floor(), bottom = poly.map((p) => p.dy).reduce(math.max).ceil();
  for (var y = top; y < bottom; y++) {
    final my = y + 0.5;
    var x0 = double.infinity, x1 = double.negativeInfinity;
    for (var i = 0; i < poly.length; i++) {
      final a = poly[i], b = poly[(i + 1) % poly.length];
      if ((a.dy <= my) == (b.dy <= my)) continue;
      final x = a.dx + (b.dx - a.dx) * (my - a.dy) / (b.dy - a.dy);
      x0 = math.min(x0, x);
      x1 = math.max(x1, x);
    }
    if (x1 - x0 >= 1) path.addRect(Rect.fromLTRB(x0.roundToDouble(), y.toDouble(), x1.roundToDouble(), y + 1.0));
  }
}

/// 가구 그림자를 한꺼번에 그린다. 겹치는 곳이 두 번 어두워지지 않게 한 겹으로 합친다.
class HouseShadowPainter extends CustomPainter {
  HouseShadowPainter(this.shadows, this.floors, this.stamp);
  final List<HouseShadow> shadows;

  /// 그림자가 지는 바닥(방마다). 벽·방 밖으로는 나가지 않는다.
  final List<Rect> floors;

  /// 배치가 바뀌었는지 보는 표시.
  final String stamp;

  @override
  void paint(Canvas canvas, Size size) {
    final cast = Path(), contact = Path(), clip = Path();
    for (final s in shadows) {
      addPixelRows(cast, s.cast);
      addPixelRows(contact, s.contact);
    }
    for (final r in floors) {
      clip.addRect(r);
    }
    canvas.clipPath(clip, doAntiAlias: false);
    canvas.drawPath(cast, Paint()..isAntiAlias = false..color = houseShadowColor.withValues(alpha: 0.26));
    canvas.drawPath(contact, Paint()..isAntiAlias = false..color = houseShadowColor.withValues(alpha: 0.28));
  }

  @override
  bool shouldRepaint(HouseShadowPainter old) => old.stamp != stamp;
}

/// 펫 발밑 타원 그림자(도트).
class PetShadowPainter extends CustomPainter {
  const PetShadowPainter();

  @override
  void paint(Canvas canvas, Size size) {
    void oval(Rect r, double alpha) {
      final path = Path();
      addPixelRows(path, [
        for (var i = 0; i < 24; i++)
          r.center + Offset(math.cos(i * math.pi / 12) * r.width / 2, math.sin(i * math.pi / 12) * r.height / 2),
      ]);
      canvas.drawPath(path, Paint()..isAntiAlias = false..color = houseShadowColor.withValues(alpha: alpha));
    }

    oval(Offset.zero & size, 0.22);
    oval(Rect.fromLTWH(size.width * 0.12, size.height * 0.18, size.width * 0.66, size.height * 0.64), 0.28);
  }

  @override
  bool shouldRepaint(PetShadowPainter old) => false;
}

/// 그림 모양 그대로의 그림자(러그·벽 장식·벽에 붙은 가구).
class ArtShadow extends StatelessWidget {
  const ArtShadow({super.key, required this.asset, this.width, this.height, this.fit = BoxFit.fill, this.alpha = 0.3});
  final String asset;
  final double? width, height;
  final BoxFit fit;
  final double alpha;

  @override
  Widget build(BuildContext context) => Image.asset(
        asset,
        width: width,
        height: height,
        fit: fit,
        filterQuality: FilterQuality.none,
        color: houseShadowColor.withValues(alpha: alpha),
        colorBlendMode: BlendMode.srcIn,
        excludeFromSemantics: true,
      );
}

/// 방 바닥(벽지 띠 아래).
List<Rect> houseFloorRects(Set<int> open) => [
      for (final r in houseRooms)
        if (open.contains(r.id)) Rect.fromLTRB(r.rect.left, r.floorTop * houseTile, r.rect.right, r.rect.bottom),
    ];
