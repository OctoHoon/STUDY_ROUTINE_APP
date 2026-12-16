import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../data/app_controller.dart';
import '../../domain/models.dart';
import '../../domain/species.dart';
import 'currency.dart';
import 'pet_sprite.dart';

/// 분류별 시계 색.
const categoryColors = {
  TaskCategory.study: Color(0xFF5B9EE8),
  TaskCategory.exercise: Color(0xFF7BC47F),
  TaskCategory.hobby: Color(0xFFC79BE0),
  TaskCategory.life: Color(0xFFF0A868),
};

/// 시계의 한 조각: 실제로 기록한 시간대(0~24시).
class ClockPart {
  const ClockPart(this.startHour, this.endHour, this.category, {this.running = false});
  final double startHour;
  final double endHour;
  final TaskCategory category;
  final bool running;

  static double hourOf(DateTime t, DateTime day0) => t.difference(day0).inSeconds / 3600.0;
}

/// 24시간 하루 시계. 0시가 위, 12시가 아래. 기록한 시간대만 활동 색으로 칠하고,
/// 지금 시각을 가리키는 바늘 끝 테두리에서 펫이 시계 방향으로 달린다.
/// [nowHour]가 없으면(지난 날) 바늘 없이 펫이 맨 위에 앉아 있다.
class DayClock extends StatefulWidget {
  const DayClock({
    super.key,
    required this.parts,
    required this.label,
    required this.sublabel,
    required this.species,
    required this.stage,
    this.nowHour,
    this.done = false,
    this.size = 210,
  });

  final List<ClockPart> parts;
  final String label;
  final String sublabel;
  final Species species;
  final int stage;
  final double? nowHour;
  final bool done;
  final double size;

  @override
  State<DayClock> createState() => _DayClockState();
}

class _DayClockState extends State<DayClock> {
  Timer? _timer;
  int _frame = 0;

  String get _anim => widget.stage == 0 ? 'wobble' : 'walk_east';

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(milliseconds: 130), (_) {
      if (mounted && widget.nowHour != null) setState(() => _frame++);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final size = widget.size;
    final c = size / 2;
    final r = size * 0.40;
    final h = widget.nowHour ?? 0;
    // 낮 12시가 위, 밤 0시가 아래(좌우가 6시·18시).
    final ang = 2 * math.pi * (h + 12) / 24;
    final petR = r + 13;
    final petSize = size * 0.32;
    final px = c + petR * math.sin(ang);
    final py = c - petR * math.cos(ang);
    // 시계 방향으로 돌 때 아래 반(밤, 18~6시)에서는 왼쪽으로 달린다.
    final facingLeft = h >= 18 || h < 6;
    final s = widget.species, st = widget.stage;
    final running = widget.nowHour != null && hasAnim(s, st, _anim);
    final asset = running
        ? petAnimFrame(s, st, _anim, _frame)
        : petFacingAsset(s, st, widget.nowHour == null ? 'south' : 'east');
    Widget pet = PixelImage(asset, size: petSize);
    if (facingLeft && widget.nowHour != null) {
      pet = Transform.flip(flipX: true, child: pet);
    }
    return SizedBox(
      width: size,
      height: size + 10,
      child: Stack(clipBehavior: Clip.none, children: [
        Positioned.fill(
          child: CustomPaint(painter: _ClockPainter(widget.parts, widget.nowHour, widget.done)),
        ),
        Positioned(
          left: c - r * 0.27,
          top: c - r * 0.26,
          width: r * 0.54,
          height: r * 0.52,
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            FittedBox(
              child: Text(widget.label,
                  key: const Key('clockLabel'), style: TextStyle(fontSize: size * 0.075, color: inkColor)),
            ),
            FittedBox(
              child: Text(widget.done ? '목표 달성!' : widget.sublabel,
                  style: TextStyle(
                      fontSize: size * 0.063,
                      color: widget.done ? const Color(0xFFC98A00) : const Color(0xFF8A7A6A))),
            ),
          ]),
        ),
        // 펫 그림은 96칸 상자에 발이 88칸쯤 오도록 들어 있다.
        Positioned(
          left: px - petSize / 2,
          top: py - petSize * 88 / 96,
          child: IgnorePointer(child: pet),
        ),
      ]),
    );
  }
}

class _ClockPainter extends CustomPainter {
  _ClockPainter(this.parts, this.nowHour, this.done);
  final List<ClockPart> parts;
  final double? nowHour;
  final bool done;

  @override
  void paint(Canvas canvas, Size s) {
    final c = Offset(s.width / 2, s.width / 2);
    final r = s.width * 0.40;
    final ink = Paint()
      ..color = inkColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3;
    Offset at(double rad, double a) => c + Offset(rad * math.sin(a), -rad * math.cos(a));
    // 낮 12시가 위(밤은 아래 반).
    double angOf(double hour) => 2 * math.pi * (hour + 12) / 24;
    double spanOf(double hours) => 2 * math.pi * hours / 24;

    // 종 두 개(위가 둥글고 아래가 퍼진 진짜 종 모양)와 망치, 발.
    final gold = Paint()..color = const Color(0xFFFFC533);
    final goldDark = Paint()..color = const Color(0xFFE0A020);
    final bw = s.width * 0.19, bh = s.width * 0.16;
    for (final sx in [-1.0, 1.0]) {
      final f = at(r + 4, math.pi + sx * 40 * math.pi / 180) + const Offset(0, 6);
      final foot = Rect.fromCenter(center: f, width: s.width * 0.12, height: s.width * 0.07);
      canvas.drawOval(foot, Paint()..color = const Color(0xFFE98A6A));
      canvas.drawOval(foot, ink..strokeWidth = 2.5);

      final b = at(r + 24, sx * 42 * math.pi / 180);
      canvas.save();
      canvas.translate(b.dx, b.dy);
      canvas.rotate(sx * 42 * math.pi / 180);
      final bell = Path()
        ..moveTo(-bw * 0.5, bh * 0.30)
        ..quadraticBezierTo(-bw * 0.36, bh * 0.18, -bw * 0.34, -bh * 0.10)
        ..cubicTo(-bw * 0.32, -bh * 0.62, bw * 0.32, -bh * 0.62, bw * 0.34, -bh * 0.10)
        ..quadraticBezierTo(bw * 0.36, bh * 0.18, bw * 0.5, bh * 0.30)
        ..quadraticBezierTo(0, bh * 0.42, -bw * 0.5, bh * 0.30)
        ..close();
      // 꼭지
      canvas.drawCircle(Offset(0, -bh * 0.56), bw * 0.09, gold);
      canvas.drawCircle(Offset(0, -bh * 0.56), bw * 0.09, ink..strokeWidth = 2);
      canvas.drawPath(bell, gold);
      // 아랫단 그늘과 반짝임
      canvas.drawPath(
          Path()
            ..moveTo(-bw * 0.46, bh * 0.26)
            ..quadraticBezierTo(0, bh * 0.38, bw * 0.46, bh * 0.26)
            ..lineTo(bw * 0.40, bh * 0.14)
            ..quadraticBezierTo(0, bh * 0.24, -bw * 0.40, bh * 0.14)
            ..close(),
          goldDark);
      canvas.drawOval(Rect.fromCenter(center: Offset(-bw * 0.13, -bh * 0.22), width: bw * 0.12, height: bh * 0.26),
          Paint()..color = Colors.white.withValues(alpha: 0.75));
      canvas.drawPath(bell, ink..strokeWidth = 2.5);
      canvas.restore();
    }
    // 두 종 사이 망치 손잡이
    final top = c - Offset(0, r + 14);
    canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: top, width: 8, height: 14), const Radius.circular(3)),
        Paint()..color = inkColor);
    canvas.drawCircle(top - const Offset(0, 8), 5, Paint()..color = const Color(0xFFE98A6A));
    canvas.drawCircle(top - const Offset(0, 8), 5, ink..strokeWidth = 2);

    // 몸통과 시계판.
    final rim = done ? const Color(0xFFFFC533) : const Color(0xFFFF9F8A);
    canvas.drawCircle(c, r + 12, Paint()..color = rim);
    // 테두리 안쪽 밝은 띠(입체감)
    canvas.drawArc(Rect.fromCircle(center: c, radius: r + 7), math.pi * 1.05, math.pi * 0.55, false,
        Paint()
          ..color = Colors.white.withValues(alpha: 0.55)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3
          ..strokeCap = StrokeCap.round);
    canvas.drawCircle(c, r + 12, ink..strokeWidth = 4);
    canvas.drawCircle(c, r, Paint()..color = const Color(0xFFFFFAF0));

    // 밤 시간(18시~6시, 아래 반)은 연보라로 깔아 둔다.
    final rect = Rect.fromCircle(center: c, radius: r - 3);
    final night = Paint()..color = const Color(0xFFF0ECFA);
    canvas.drawArc(rect, angOf(18) - math.pi / 2, spanOf(12), true, night);

    // 기록한 시간대: 바깥 숫자 띠(r*0.80~r)는 비워 두고 안쪽 고리에만 칠한다.
    final band = r * 0.80;
    final rect2 = Rect.fromCircle(center: c, radius: band);
    canvas.drawCircle(c, band, Paint()
      ..color = const Color(0x55B9A88F)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1);
    for (final p in parts) {
      final sweep = spanOf(p.endHour - p.startHour);
      if (sweep <= 0) continue;
      final a0 = angOf(p.startHour) - math.pi / 2;
      final col = categoryColors[p.category]!;
      canvas.drawArc(rect2, a0, sweep, true, Paint()..color = p.running ? Color.lerp(col, Colors.white, 0.35)! : col);
      canvas.drawArc(
          rect2,
          a0,
          sweep,
          true,
          Paint()
            ..color = inkColor
            ..style = PaintingStyle.stroke
            ..strokeWidth = p.running ? 1.2 : 1.8);
    }
    canvas.drawCircle(c, r, ink..strokeWidth = 3);

    // 1시간 눈금, 3시간마다 숫자.
    for (var hh = 0; hh < 24; hh++) {
      final a = angOf(hh.toDouble());
      final big = hh % 3 == 0;
      // 숫자 자리에는 눈금 대신 숫자만 둔다(겹쳐 보이지 않게).
      if (!big) {
        canvas.drawLine(at(r - 2, a), at(r - 5, a), Paint()
          ..color = inkColor
          ..strokeWidth = 1.5);
      }
      // 펫이 서 있는 자리 근처 숫자는 가려지므로 그리지 않는다.
      final nearPet = nowHour != null && ((hh - nowHour! + 36) % 24 - 12).abs() < 1.6;
      if (big && !nearPet) {
        final tp = TextPainter(
          text: TextSpan(text: '$hh', style: TextStyle(fontSize: s.width * 0.056, color: inkColor, fontWeight: FontWeight.w600)),
          textDirection: TextDirection.ltr,
        )..layout();
        tp.paint(canvas, at(r * 0.89, a) - Offset(tp.width / 2, tp.height / 2));
      }
    }

    // 지금 시각 바늘.
    if (nowHour != null) {
      final a = angOf(nowHour!);
      final hand0 = at(r * 0.36, a), hand1 = at(r - 4, a);
      canvas.drawLine(hand0, hand1, Paint()
        ..color = inkColor
        ..strokeWidth = 5
        ..strokeCap = StrokeCap.round);
      canvas.drawLine(hand0, hand1, Paint()
        ..color = const Color(0xFFFFD24A)
        ..strokeWidth = 2
        ..strokeCap = StrokeCap.round);
    }

    // 위는 해, 아래는 달(작게).
    final sunC = at(r * 0.60, angOf(12));
    final sunR = s.width * 0.028;
    for (var k = 0; k < 8; k++) {
      final a = k * math.pi / 4;
      canvas.drawLine(sunC + Offset(math.cos(a), math.sin(a)) * sunR * 1.4, sunC + Offset(math.cos(a), math.sin(a)) * sunR * 2.0,
          Paint()
            ..color = const Color(0xFFF0A020)
            ..strokeWidth = 1.6
            ..strokeCap = StrokeCap.round);
    }
    canvas.drawCircle(sunC, sunR, Paint()..color = const Color(0xFFFFC533));
    final moonC = at(r * 0.60, angOf(0));
    final moonR = s.width * 0.034;
    canvas.saveLayer(Rect.fromCircle(center: moonC, radius: moonR * 2), Paint());
    canvas.drawCircle(moonC, moonR, Paint()..color = const Color(0xFF8C7BD0));
    canvas.drawCircle(moonC + Offset(moonR * 0.55, -moonR * 0.35), moonR * 0.85, Paint()..blendMode = BlendMode.clear);
    canvas.restore();

    // 가운데 판.
    canvas.drawCircle(c, r * 0.36, Paint()..color = const Color(0xFFFFFAF0));
    canvas.drawCircle(c, r * 0.36, ink..strokeWidth = 3);
  }

  @override
  bool shouldRepaint(covariant _ClockPainter old) => true;
}

/// 그날의 기록 시간대를 시계 조각으로 바꾼다.
List<ClockPart> clockPartsOn(AppController c, String day, {bool withActive = false}) {
  // 하루는 새벽 4시~다음 날 새벽 4시. 자정을 넘긴 부분은 시계의 0~4시 자리에 그린다.
  final d0 = DateTime.parse(day);
  final out = <ClockPart>[];
  for (final (s, e, cat, running) in c.timeBlocksOn(day, withActive: withActive)) {
    final a = ClockPart.hourOf(s, d0), b = ClockPart.hourOf(e, d0);
    if (b <= 24) {
      out.add(ClockPart(a, b, cat, running: running));
    } else if (a >= 24) {
      out.add(ClockPart(a - 24, b - 24, cat, running: running));
    } else {
      out.add(ClockPart(a, 24, cat, running: running));
      out.add(ClockPart(0, b - 24, cat, running: running));
    }
  }
  return out;
}

/// 지금 시각(0~24시).
double hourNowOf(DateTime t) => t.hour + t.minute / 60 + t.second / 3600;
