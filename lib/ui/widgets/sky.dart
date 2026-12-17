import 'dart:math' as math;

import 'package:flutter/material.dart';

/// 시간대별 하늘 색과 밤 정도. 방 뒤 하늘과 창밖, 방 어둡게 하기에 함께 쓴다.
class SkyState {
  const SkyState({required this.top, required this.bottom, required this.night, required this.dusk, required this.day});
  final Color top, bottom;

  /// 0(낮)~1(한밤).
  final double night;

  /// 노을 정도 0~1.
  final double dusk;

  /// 해가 떠 있는 정도 0~1.
  final double day;

  static const _keys = <(double, Color, Color)>[
    (0, Color(0xFF151C40), Color(0xFF2E3264)),
    (4.5, Color(0xFF151C40), Color(0xFF2E3264)),
    (5.5, Color(0xFF3B3F78), Color(0xFF9C7BA8)),
    (6.5, Color(0xFF86AEDD), Color(0xFFF7CDAE)),
    (8, Color(0xFF96D3EF), Color(0xFFE2F4EE)),
    (16, Color(0xFF96D3EF), Color(0xFFE2F4EE)),
    (17.5, Color(0xFF7F9ED3), Color(0xFFF8BD8C)),
    (18.7, Color(0xFF4A4583), Color(0xFFD98E86)),
    (19.8, Color(0xFF1E2552), Color(0xFF433E78)),
    (21, Color(0xFF151C40), Color(0xFF2E3264)),
    (24, Color(0xFF151C40), Color(0xFF2E3264)),
  ];

  static double _ramp(double h, double a, double b) => ((h - a) / (b - a)).clamp(0.0, 1.0);

  factory SkyState.at(double h) {
    var i = 0;
    while (i < _keys.length - 2 && _keys[i + 1].$1 <= h) {
      i++;
    }
    final (h0, t0, b0) = _keys[i];
    final (h1, t1, b1) = _keys[i + 1];
    final f = h1 == h0 ? 0.0 : ((h - h0) / (h1 - h0)).clamp(0.0, 1.0);
    final night = h < 12 ? 1 - _ramp(h, 4.8, 6.5) : _ramp(h, 18.5, 20.5);
    final dusk = h < 12
        ? math.max(0.0, 1 - (h - 6).abs() / 1.2)
        : math.max(0.0, 1 - (h - 18).abs() / 1.3);
    final day = h < 12 ? _ramp(h, 5.8, 7) : 1 - _ramp(h, 17.5, 18.8);
    return SkyState(
      top: Color.lerp(t0, t1, f)!,
      bottom: Color.lerp(b0, b1, f)!,
      night: night.toDouble(),
      dusk: dusk.toDouble(),
      day: day.toDouble(),
    );
  }

  /// 방 위에 곱하기로 얹을 색(낮엔 흰색 = 그대로).
  Color get tint {
    var c = Color.lerp(Colors.white, const Color(0xFFFFD9BC), dusk * 0.8)!;
    c = Color.lerp(c, const Color(0xFF8187C4), night * 0.85)!;
    return c;
  }
}

double hourOf(DateTime t) => t.hour + t.minute / 60 + t.second / 3600;

/// 방 뒤 하늘: 색이 시간 따라 바뀌고, 낮엔 해와 구름, 밤엔 달과 반짝이는 별.
class SkyBackdrop extends StatefulWidget {
  const SkyBackdrop({super.key, this.clock});

  /// 없으면 늘 낮 12시.
  final DateTime Function()? clock;

  @override
  State<SkyBackdrop> createState() => _SkyBackdropState();
}

class _SkyBackdropState extends State<SkyBackdrop> with SingleTickerProviderStateMixin {
  late final AnimationController _a =
      AnimationController(vsync: this, duration: const Duration(seconds: 80))..repeat();

  @override
  void dispose() {
    _a.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => CustomPaint(
        painter: _SkyPainter(_a, widget.clock),
        size: Size.infinite,
      );
}

class _SkyPainter extends CustomPainter {
  _SkyPainter(this.anim, this.clock) : super(repaint: anim);
  final Animation<double> anim;
  final DateTime Function()? clock;

  static final _stars = List.generate(90, (i) {
    final r = math.Random(i * 7919 + 13);
    return (r.nextDouble(), r.nextDouble() * 0.62, r.nextDouble(), r.nextInt(3) == 0);
  });

  @override
  void paint(Canvas canvas, Size size) {
    final h = clock == null ? 12.0 : hourOf(clock!());
    final s = SkyState.at(h);
    final rect = Offset.zero & size;
    canvas.drawRect(
        rect,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [s.top, s.bottom],
          ).createShader(rect));
    final px = (size.width / 160).clamp(1.5, 4.0); // 도트 한 칸 크기
    final t = anim.value;

    // 별: 밤에만, 제각각 깜빡임.
    if (s.night > 0.05) {
      for (final (x, y, ph, big) in _stars) {
        final tw = 0.55 + 0.45 * math.sin((t * 12 + ph) * math.pi * 2);
        final a = (s.night * tw).clamp(0.0, 1.0);
        final p = Paint()..color = Color.fromRGBO(255, 248, 220, a);
        final o = Offset((x * size.width / px).floorToDouble() * px, (y * size.height / px).floorToDouble() * px);
        canvas.drawRect(o & Size(px, px), p);
        if (big && tw > 0.8) {
          canvas.drawRect((o - Offset(px, 0)) & Size(px * 3, px), p..color = p.color.withValues(alpha: a * 0.5));
          canvas.drawRect((o - Offset(0, px)) & Size(px, px * 3), p);
        }
      }
    }

    // 해와 달: 왼쪽 위 하늘에서 천천히 뜨고 진다.
    if (s.day > 0.01) {
      final f = ((h - 6) / 12).clamp(0.0, 1.0);
      final c = Offset(size.width * (0.06 + 0.12 * f), size.height * (0.30 - 0.18 * math.sin(f * math.pi)));
      final r = px * 6;
      canvas.drawCircle(c, r * 1.9, Paint()..color = const Color(0xFFFFF3B0).withValues(alpha: 0.35 * s.day));
      _pixelDisc(canvas, c, r, px, Color.lerp(const Color(0xFFFFE15A), const Color(0xFFFF9A5A), s.dusk)!.withValues(alpha: s.day));
    }
    if (s.night > 0.05) {
      final c = Offset(size.width * 0.12, size.height * 0.16);
      final r = px * 5;
      canvas.drawCircle(c, r * 2.2, Paint()..color = const Color(0xFFFFF6D0).withValues(alpha: 0.18 * s.night));
      canvas.saveLayer(c - Offset(r * 2, r * 2) & Size(r * 4, r * 4), Paint());
      _pixelDisc(canvas, c, r, px, const Color(0xFFFFF2C2).withValues(alpha: s.night));
      _pixelDisc(canvas, c + Offset(r * 0.55, -r * 0.35), r * 0.85, px, Colors.black, mode: BlendMode.dstOut);
      canvas.restore();
    }

    // 구름: 낮에 오른쪽으로 흘러간다. 노을이면 분홍빛.
    final cloudA = (0.95 * s.day + 0.25 * s.night).clamp(0.0, 1.0);
    if (cloudA > 0.02) {
      final col = Color.lerp(Color.lerp(Colors.white, const Color(0xFFFFD0C0), s.dusk)!, const Color(0xFF59608F), s.night)!
          .withValues(alpha: cloudA * 0.95);
      const clouds = [(0.0, 0.10, 1.0), (0.37, 0.30, 0.75), (0.68, 0.06, 0.9), (0.85, 0.40, 0.6)];
      for (final (x0, y, sc) in clouds) {
        final x = ((x0 + t * (0.6 + sc * 0.5)) % 1.3 - 0.15) * size.width;
        _cloud(canvas, Offset(x, y * size.height), px * 2 * sc, col);
      }
    }
  }

  void _pixelDisc(Canvas canvas, Offset c, double r, double px, Color col, {BlendMode mode = BlendMode.srcOver}) {
    final p = Paint()
      ..color = col
      ..isAntiAlias = false
      ..blendMode = mode;
    final n = (r / px).ceil();
    for (var j = -n; j <= n; j++) {
      final yy = j * px;
      final half = math.sqrt(math.max(0, r * r - yy * yy));
      final w = (half / px).round() * px;
      if (w <= 0) continue;
      canvas.drawRect(Rect.fromLTWH(c.dx - w, c.dy + yy - px / 2, w * 2, px + 0.5), p);
    }
  }

  void _cloud(Canvas canvas, Offset o, double u, Color col) {
    final p = Paint()..color = col;
    for (final (x, y, w, h) in const [(0, 2, 14, 3), (2, 1, 10, 1), (3, 0, 5, 1), (9, 0, 3, 1)]) {
      canvas.drawRect(Rect.fromLTWH(o.dx + x * u, o.dy + y * u, w * u, h * u), p);
    }
  }

  @override
  bool shouldRepaint(_SkyPainter old) => true;
}

/// 방을 시간대에 맞춰 물들이는 덮개(밤엔 푸르게 어둡게, 노을엔 주황빛).
class RoomTint extends StatelessWidget {
  const RoomTint({super.key, required this.clock, this.lightsOn = false});
  final DateTime Function() clock;

  /// 깨어 있거나 활동 중이면 집에 불이 켜져 있다: 밤 어둠을 훨씬 옅게, 등불 빛은 넓고 밝게.
  final bool lightsOn;

  @override
  Widget build(BuildContext context) {
    final s = SkyState.at(hourOf(clock()));
    if (s.night < 0.02 && s.dusk < 0.02) return const SizedBox.shrink();
    return IgnorePointer(
      child: Stack(fit: StackFit.expand, children: [
        DecoratedBox(
          decoration: BoxDecoration(
            color: lightsOn ? Color.lerp(s.tint, const Color(0xFFFFFFFF), 0.7 * s.night)! : s.tint,
            backgroundBlendMode: BlendMode.multiply,
          ),
        ),
        // 밤엔 방 가운데에 따뜻한 등불 빛을 살짝.
        if (s.night > 0.05)
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: RadialGradient(
                center: const Alignment(0, 0.15),
                radius: lightsOn ? 1.1 : 0.75,
                colors: [const Color(0xFFFFC874).withValues(alpha: (lightsOn ? 0.16 : 0.22) * s.night), const Color(0x00FFC874)],
              ),
            ),
          ),
      ]),
    );
  }
}
