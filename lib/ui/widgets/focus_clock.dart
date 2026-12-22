import '../../l10n/tr.dart';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../domain/species.dart';
import 'currency.dart';
import 'pet_sprite.dart';

/// 기록 중 타이머: 한 바퀴 = 이 활동의 오늘 목표 시간.
/// 12-15 사용자 제안: 채우는 대신 목표에서 줄어든다. 가운데 큰 숫자 = 목표까지 남은 시간,
/// 남은 만큼만 고리가 색칠돼 있다가 줄어들고, 목표를 넘기면 금색 고리와 '+시간'.
class FocusClock extends StatelessWidget {
  const FocusClock({
    super.key,
    required this.elapsed,
    required this.doneBefore,
    required this.targetMinutes,
    required this.color,
    required this.species,
    required this.stage,
    this.size = 260,
  });
  final Duration elapsed;
  final int doneBefore;
  final int targetMinutes;
  final Color color;
  final Species species;
  final int stage;
  final double size;

  @override
  Widget build(BuildContext context) {
    final target = math.max(1, targetMinutes);
    final secs = elapsed.inSeconds;
    final before = doneBefore / target;
    final now = before + secs / 60 / target;
    final reached = now >= 1;
    String two(int n) => n.toString().padLeft(2, '0');
    String fmt(Duration d) => d.inHours > 0
        ? '${d.inHours}:${two(d.inMinutes % 60)}:${two(d.inSeconds % 60)}'
        : '${two(d.inMinutes)}:${two(d.inSeconds % 60)}';
    final leftSecs = target * 60 - doneBefore * 60 - secs;
    final shown = Duration(seconds: leftSecs.abs());
    final h = shown.inHours;
    final big = leftSecs > 0 ? fmt(shown) : '+${fmt(shown)}';
    // 펫은 채워진 끝에 앉아 함께 돈다.
    final a = -math.pi / 2 + 2 * math.pi * (now % 1);
    final r = size / 2 - size * 0.075;
    final pet = size * 0.2;
    return SizedBox(
      width: size,
      height: size,
      child: Stack(clipBehavior: Clip.none, children: [
        Positioned.fill(
          child: CustomPaint(painter: _RingPainter(before: before, now: now, color: color, target: target)),
        ),
        Center(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text(
              big,
              key: const Key('clockLabel'),
              style: TextStyle(
                fontSize: size * (h > 0 ? 0.15 : 0.18),
                height: 1.05,
                fontWeight: FontWeight.bold,
                color: reached ? const Color(0xFFB07A00) : inkColor,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
            const SizedBox(height: 4),
            // 고리 안에 들어가게 두 줄로(한 줄이면 고리 위 펫과 겹침).
            Text(
              reached ? tr('목표 달성!\n더 하는 중') : tr('남은 시간\n이번 기록 {p0}', {'p0': fmt(elapsed)}),
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: (size * 0.055).clamp(11.0, 14.0),
                height: 1.3,
                color: reached ? const Color(0xFFB07A00) : const Color(0xFF8A7A6A),
                fontWeight: reached ? FontWeight.bold : null,
              ),
            ),
          ]),
        ),
        Positioned(
          left: size / 2 + r * math.cos(a) - pet / 2,
          top: size / 2 + r * math.sin(a) - pet * 0.8,
          child: PetSprite(species: species, stage: stage, size: pet),
        ),
      ]),
    );
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter({required this.before, required this.now, required this.color, required this.target});
  final double before, now;
  final Color color;
  final int target;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final w = size.width * 0.11;
    final r = size.width / 2 - size.width * 0.075;
    final rect = Rect.fromCircle(center: c, radius: r);
    // 바깥 테두리와 바탕
    canvas.drawCircle(c, size.width / 2 - 2, Paint()..color = const Color(0xFFFFFBF2));
    canvas.drawCircle(
        c,
        size.width / 2 - 2,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3
          ..color = inkColor);
    final track = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = w
      ..color = const Color(0xFFF1E9DA);
    canvas.drawCircle(c, r, track);
    // 눈금: 목표가 짧으면 5분, 길면 10·15분마다
    final step = target <= 60 ? 5 : target <= 150 ? 10 : 15;
    for (var m = 0; m < target; m += step) {
      final a = -math.pi / 2 + 2 * math.pi * m / target;
      final o = Offset(math.cos(a), math.sin(a));
      canvas.drawLine(c + o * (r - w * 0.5), c + o * (r - w * 0.5 + w * 0.3),
          Paint()
            ..strokeWidth = 2
            ..color = const Color(0x552B2233));
    }
    const start = -math.pi / 2;
    final arc = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = w
      ..strokeCap = StrokeCap.butt;
    // 남은 만큼만 색칠(줄어든다). 이번 기록으로 줄어든 부분은 옅게 남겨 보람이 보이게.
    final b = before.clamp(0.0, 1.0);
    final n = now.clamp(0.0, 1.0);
    if (n > b) canvas.drawArc(rect, start + 2 * math.pi * b, 2 * math.pi * (n - b), false, arc..color = color.withValues(alpha: 0.22));
    if (n < 1) canvas.drawArc(rect, start + 2 * math.pi * n, 2 * math.pi * (1 - n), false, arc..color = color);
    // 목표를 넘기면 금색으로 한 바퀴 더
    if (now > 1) {
      canvas.drawArc(rect.deflate(w * 0.25), start, 2 * math.pi * ((now - 1).clamp(0.0, 1.0)), false,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = w * 0.5
            ..color = const Color(0xFFFFC83A));
    }
    // 고리 안팎 선
    final edge = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..color = inkColor;
    canvas.drawCircle(c, r + w / 2, edge);
    canvas.drawCircle(c, r - w / 2, edge);
  }

  @override
  bool shouldRepaint(_RingPainter o) => o.before != before || o.now != now || o.color != color;
}
