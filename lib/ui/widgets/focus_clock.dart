import '../../l10n/tr.dart';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../domain/species.dart';
import 'currency.dart';
import 'pet_bounds.dart';
import 'pet_sprite.dart';
import 'pixel_beat.dart';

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
    // 펫은 줄어드는 끝을 따라 고리 바깥에 붙어 걷는다(12-22 사용자: 기록 중에도 딱 붙어 돌게).
    // 홈 하루 시계처럼 그림의 보이는 테두리(pet_bounds)를 써서 위·옆·아래 어디서든 고리에 닿게 한다.
    final ang = 2 * math.pi * (now % 1); // 0 = 위, 시계 방향
    final sinA = math.sin(ang), cosA = math.cos(ang);
    final petSize = size * 0.26;
    final k = petSize / rigBox;
    final bb = petClockBounds['${species.name}/s${stage + 1}'] ?? const [24, 30, 72, 88];
    final bh = (bb[3] - bb[1]) * k;
    final flip = cosA < 0; // 아래 반쪽은 왼쪽으로 걷는다
    double extent() {
      if (bb.length < 40) return sinA.abs() * (bb[2] - bb[0]) * k / 2 + cosA.abs() * bh / 2;
      var deg = (ang * 180 / math.pi) % 360;
      if (flip) deg = (360 - deg) % 360;
      final i = deg ~/ 10, f = deg / 10 - i;
      return (bb[4 + i % 36] * (1 - f) + bb[4 + (i + 1) % 36] * f) * k;
    }
    // 고리 지름은 펫이 위나 아래로 튀어나온 만큼 줄여 전체 높이를 size에 맞춘다.
    final ext = extent();
    final over = math.max(0.0, (ext * 2 - 2) * cosA.abs() - 2);
    final d = size - over;
    final rr = d / 2 - 2; // 바깥 테두리 선
    final cx = size / 2;
    final cy = cosA >= 0 ? size - d / 2 : d / 2;
    final reach = rr + ext - 2;
    final vx = cx + reach * sinA, vy = cy - reach * cosA;
    final midX = ((bb[0] + bb[2]) / 2 - rigBox / 2) * k * (flip ? -1 : 1);
    final petLeft = vx - midX - petSize / 2;
    final petTop = vy - (bb[1] + bb[3]) / 2 * k;
    return SizedBox(
      width: size,
      height: size,
      child: Stack(clipBehavior: Clip.none, children: [
        Positioned(
          left: cx - d / 2,
          top: cy - d / 2,
          width: d,
          height: d,
          child: CustomPaint(painter: _RingPainter(before: before, now: now, color: color, target: target)),
        ),
        Positioned(
          left: cx - d / 2,
          top: cy - d / 2,
          width: d,
          height: d,
          // 글자를 키워도 고리 안쪽 원을 넘지 않게 여기만 조금만 키운다(숫자는 원래 크다).
          child: Center(
            child: MediaQuery.withClampedTextScaling(maxScaleFactor: 1.2, child: Column(mainAxisSize: MainAxisSize.min, children: [
              Text(
                big,
                key: const Key('clockLabel'),
                style: TextStyle(
                  fontSize: d * (h > 0 ? 0.15 : 0.18),
                  height: 1.05,
                  fontWeight: FontWeight.bold,
                  color: reached ? const Color(0xFFB07A00) : inkColor,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
              const SizedBox(height: 4),
              // 작은 폰·영어에서 'This session 06:0'처럼 잘리던 것(12-24 점검) → 안쪽 원 폭에 맞춰 줄인다.
              ConstrainedBox(
               constraints: BoxConstraints(maxWidth: d * 0.78),
               child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                reached ? tr('목표 달성!\n더 하는 중') : tr('남은 시간\n이번 기록 {p0}', {'p0': fmt(elapsed)}),
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: (d * 0.055).clamp(11.0, 14.0),
                  height: 1.3,
                  color: reached ? const Color(0xFFB07A00) : const Color(0xFF6F6152),
                  fontWeight: reached ? FontWeight.bold : null,
                ),
              ),
               ),
              ),
            ])),
          ),
        ),
        Positioned(
          left: petLeft,
          top: petTop,
          child: IgnorePointer(child: _WalkingPet(species: species, stage: stage, size: petSize, flip: flip)),
        ),
      ]),
    );
  }
}

/// 고리를 따라 걷는 펫(걷기 그림이 있으면 걷고, 알은 흔들).
class _WalkingPet extends StatefulWidget {
  const _WalkingPet({required this.species, required this.stage, required this.size, required this.flip});
  final Species species;
  final int stage;
  final double size;
  final bool flip;

  @override
  State<_WalkingPet> createState() => _WalkingPetState();
}

class _WalkingPetState extends State<_WalkingPet> {
  int _frame = 0;
  void _beat() {
    if (mounted) setState(() => _frame++);
  }

  @override
  void initState() {
    super.initState();
    PixelBeat.add(_beat);
  }

  @override
  void dispose() {
    PixelBeat.remove(_beat);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.species, st = widget.stage;
    final anim = st == 0 ? 'wobble' : 'walk_east';
    final asset = hasAnim(s, st, anim) ? petAnimFrame(s, st, anim, _frame) : petFacingAsset(s, st, 'east');
    final pet = PixelImage(asset, size: widget.size);
    return widget.flip ? Transform.flip(flipX: true, child: pet) : pet;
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
