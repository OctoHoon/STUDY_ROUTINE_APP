import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../domain/models.dart';
import 'currency.dart';
import 'pet_sprite.dart';

/// 분류별 시계 색.
const categoryColors = {
  TaskCategory.study: Color(0xFF5B9EE8),
  TaskCategory.exercise: Color(0xFF7BC47F),
  TaskCategory.hobby: Color(0xFFC79BE0),
  TaskCategory.life: Color(0xFFF0A868),
};

/// 시계의 한 조각: 기록한 순서대로 이어 붙는다.
class ClockPart {
  const ClockPart(this.minutes, this.category, {this.running = false});
  final double minutes;
  final TaskCategory category;
  final bool running;
}

/// 하루 시계. 한 바퀴 = 오늘 목표 합계. 시침 끝 테두리에서 펫이 달린다.
class DayClock extends StatelessWidget {
  const DayClock({
    super.key,
    required this.parts,
    required this.goalMinutes,
    required this.label,
    required this.sublabel,
    required this.petAsset,
    this.size = 210,
  });

  final List<ClockPart> parts;
  final int goalMinutes;
  final String label;
  final String sublabel;
  final String petAsset;
  final double size;

  @override
  Widget build(BuildContext context) {
    final total = parts.fold<double>(0, (a, p) => a + p.minutes);
    final frac = goalMinutes <= 0 ? 0.0 : total / goalMinutes;
    final ang = 2 * math.pi * math.min(frac, 1.0);
    final c = size / 2;
    final r = size * 0.40;
    final petR = r + 14;
    final petSize = size * 0.26;
    final px = c + petR * math.sin(ang);
    final py = c - petR * math.cos(ang);
    final done = frac >= 1;
    return SizedBox(
      width: size,
      height: size + 10,
      child: Stack(clipBehavior: Clip.none, children: [
        Positioned.fill(
          child: CustomPaint(painter: _ClockPainter(parts, goalMinutes, done)),
        ),
        Positioned(
          left: c - r * 0.32,
          top: c - r * 0.30,
          width: r * 0.64,
          height: r * 0.60,
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            FittedBox(
              child: Text(label,
                  key: const Key('clockLabel'),
                  style: TextStyle(fontSize: size * 0.085, color: inkColor)),
            ),
            FittedBox(
              child: Text(done ? '목표 달성!' : sublabel,
                  style: TextStyle(
                      fontSize: size * 0.05, color: done ? const Color(0xFFC98A00) : const Color(0xFF8A7A6A))),
            ),
          ]),
        ),
        Positioned(
          left: px - petSize / 2,
          top: py - petSize * 0.8,
          child: PixelImage(petAsset, size: petSize),
        ),
      ]),
    );
  }
}

class _ClockPainter extends CustomPainter {
  _ClockPainter(this.parts, this.goal, this.done);
  final List<ClockPart> parts;
  final int goal;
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

    // 종 두 개와 손잡이, 발.
    for (final sx in [-1.0, 1.0]) {
      final b = at(r + 10, sx * 38 * math.pi / 180);
      canvas.drawCircle(b, s.width * 0.085, Paint()..color = const Color(0xFFFFD24A));
      canvas.drawCircle(b, s.width * 0.085, ink);
      canvas.drawCircle(b + const Offset(-3, -4), s.width * 0.022, Paint()..color = Colors.white70);
      final f = at(r + 4, math.pi + sx * 40 * math.pi / 180) + const Offset(0, 6);
      final foot = Rect.fromCenter(center: f, width: s.width * 0.12, height: s.width * 0.07);
      canvas.drawOval(foot, Paint()..color = const Color(0xFFE98A6A));
      canvas.drawOval(foot, ink);
    }
    canvas.drawRRect(
        RRect.fromRectAndRadius(Rect.fromCenter(center: c - Offset(0, r + 15), width: 12, height: 14),
            const Radius.circular(3)),
        Paint()..color = inkColor);

    // 몸통과 시계판.
    final rim = done ? const Color(0xFFFFC533) : const Color(0xFFFF9F8A);
    canvas.drawCircle(c, r + 12, Paint()..color = rim);
    canvas.drawCircle(c, r + 12, ink..strokeWidth = 4);
    canvas.drawCircle(c, r, Paint()..color = const Color(0xFFFFFAF0));
    canvas.drawCircle(c, r, ink..strokeWidth = 3);

    // 기록 조각.
    final rect = Rect.fromCircle(center: c, radius: r - 6);
    var a = -math.pi / 2;
    final g = goal <= 0 ? 1 : goal;
    for (final p in parts) {
      var sweep = 2 * math.pi * p.minutes / g;
      if (a + sweep > 3 * math.pi / 2) sweep = 3 * math.pi / 2 - a; // 한 바퀴를 넘으면 자른다.
      if (sweep <= 0) continue;
      final col = categoryColors[p.category]!;
      final fill = Paint()..color = p.running ? Color.lerp(col, Colors.white, 0.35)! : col;
      canvas.drawArc(rect, a, sweep, true, fill);
      canvas.drawArc(rect, a, sweep, true, Paint()
        ..color = inkColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = p.running ? 1.5 : 2);
      a += sweep;
    }

    // 5분 눈금.
    final n = math.max(1, g ~/ 5);
    for (var i = 0; i < n; i++) {
      final ang = 2 * math.pi * i / n;
      final big = i % 3 == 0;
      canvas.drawLine(at(r - 2, ang), at(r - (big ? 9 : 5), ang), Paint()
        ..color = inkColor
        ..strokeWidth = big ? 2.5 : 1.5);
    }

    // 시침.
    final end = a + math.pi / 2;
    final hand0 = at(r * 0.42, end), hand1 = at(r - 4, end);
    canvas.drawLine(hand0, hand1, Paint()
      ..color = inkColor
      ..strokeWidth = 5
      ..strokeCap = StrokeCap.round);
    canvas.drawLine(hand0, hand1, Paint()
      ..color = const Color(0xFFFFD24A)
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round);

    // 가운데 판.
    canvas.drawCircle(c, r * 0.42, Paint()..color = const Color(0xFFFFFAF0));
    canvas.drawCircle(c, r * 0.42, ink..strokeWidth = 3);
  }

  @override
  bool shouldRepaint(covariant _ClockPainter old) => true;
}
