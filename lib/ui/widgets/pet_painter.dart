import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../domain/models.dart';
import '../../domain/mood.dart';
import '../../domain/species.dart';

/// 임시 캐릭터 그림. 화풍이 정해지면 실제 그림으로 바꾼다.
class PetPainter extends CustomPainter {
  PetPainter({
    required this.species,
    required this.stage,
    required this.mood,
    required this.activity,
    required this.t,
  });

  final Species species;
  final int stage;
  final Mood mood;
  final TaskCategory? activity;

  /// 0~1 반복 애니메이션 값.
  final double t;

  static const _colors = {
    Species.rabbit: Color(0xFFFFE3EC),
    Species.cat: Color(0xFFFFD8A8),
    Species.shihtzu: Color(0xFFF5E6D3),
    Species.octopus: Color(0xFFFFB3B3),
    Species.snowman: Color(0xFFF4F6FF),
    Species.frog: Color(0xFFBDE7A8),
    Species.tree: Color(0xFF9CD39A),
    Species.jelly: Color(0xFFE3D4F7),
    Species.reindeer: Color(0xFFE0B98F),
    Species.penguin: Color(0xFFCFD8E6),
    Species.bear: Color(0xFFE2B27F),
    Species.witch: Color(0xFFD9C6F0),
    Species.sprout: Color(0xFFB8DE8C),
    Species.turtle: Color(0xFF9CCB7A),
    Species.seasons: Color(0xFFC9A57A),
    Species.star: Color(0xFFFFE07A),
    Species.dragon: Color(0xFFA6DDF2),
    Species.tiger: Color(0xFFF5A04A),
  };

  @override
  void paint(Canvas canvas, Size size) {
    final cx = size.width / 2;
    final ground = size.height * 0.92;
    final sleepy = mood == Mood.resting;
    final bounce = sleepy ? 0.0 : math.sin(t * 2 * math.pi).abs() * size.height * 0.04;
    final breathe = 1 + math.sin(t * 2 * math.pi) * 0.02;

    // 그림자
    canvas.drawOval(
      Rect.fromCenter(center: Offset(cx, ground), width: size.width * 0.5, height: size.height * 0.07),
      Paint()..color = Colors.black.withValues(alpha: 0.12),
    );

    final base = _colors[species]!;
    final line = Paint()
      ..color = const Color(0xFF5A4A42)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5;
    final fill = Paint()..color = base;

    if (stage == 0) {
      _egg(canvas, size, cx, ground - bounce, fill, line);
      return;
    }

    // 단계가 오를수록 커진다.
    final scale = [0.0, 0.5, 0.65, 0.8, 0.95][stage.clamp(0, 4)];
    final r = size.width * 0.28 * scale;
    final cy = ground - r * breathe - bounce;

    canvas.save();
    if (species == Species.octopus) {
      _blob(canvas, cx, cy, r, fill, line);
    } else {
      _ears(canvas, cx, cy, r, fill, line);
      canvas.drawCircle(Offset(cx, cy), r, fill);
      canvas.drawCircle(Offset(cx, cy), r, line);
    }
    _face(canvas, cx, cy, r, line);
    if (stage == species.lastStage) _crown(canvas, cx, cy - r * (species == Species.octopus ? 0.9 : 1.05), r);
    _prop(canvas, cx, cy, r);
    canvas.restore();
  }

  void _egg(Canvas canvas, Size size, double cx, double bottom, Paint fill, Paint line) {
    final w = size.width * 0.32, h = size.width * 0.4;
    final rect = Rect.fromLTWH(cx - w / 2, bottom - h, w, h);
    final wobble = math.sin(t * 2 * math.pi) * 0.05;
    canvas.save();
    canvas.translate(cx, bottom);
    canvas.rotate(wobble);
    canvas.translate(-cx, -bottom);
    canvas.drawOval(rect, Paint()..color = const Color(0xFFFFF8E7));
    canvas.drawOval(rect, line);
    final spot = Paint()..color = _colors[species]!;
    canvas.drawCircle(Offset(cx - w * 0.15, bottom - h * 0.6), w * 0.1, spot);
    canvas.drawCircle(Offset(cx + w * 0.18, bottom - h * 0.4), w * 0.08, spot);
    canvas.drawCircle(Offset(cx - w * 0.05, bottom - h * 0.25), w * 0.06, spot);
    canvas.restore();
  }

  void _ears(Canvas canvas, double cx, double cy, double r, Paint fill, Paint line) {
    if (species == Species.rabbit) {
      for (final s in [-1, 1]) {
        final rect = Rect.fromCenter(
            center: Offset(cx + s * r * 0.4, cy - r * 1.15), width: r * 0.45, height: r * 1.2);
        canvas.drawOval(rect, fill);
        canvas.drawOval(rect, line);
        canvas.drawOval(rect.deflate(r * 0.1), Paint()..color = const Color(0xFFFFB8CB));
      }
    } else {
      for (final s in [-1, 1]) {
        final p = Path()
          ..moveTo(cx + s * r * 0.85, cy - r * 0.35)
          ..lineTo(cx + s * r * 0.65, cy - r * 1.25)
          ..lineTo(cx + s * r * 0.2, cy - r * 0.85)
          ..close();
        canvas.drawPath(p, fill);
        canvas.drawPath(p, line);
      }
    }
  }

  void _blob(Canvas canvas, double cx, double cy, double r, Paint fill, Paint line) {
    final p = Path()
      ..moveTo(cx - r * 1.1, cy + r)
      ..quadraticBezierTo(cx - r * 1.2, cy - r * 0.2, cx - r * 0.5, cy - r * 0.8)
      ..quadraticBezierTo(cx, cy - r * 1.3, cx + r * 0.5, cy - r * 0.8)
      ..quadraticBezierTo(cx + r * 1.2, cy - r * 0.2, cx + r * 1.1, cy + r)
      ..close();
    canvas.drawPath(p, fill);
    canvas.drawPath(p, line);
    canvas.drawOval(
      Rect.fromCenter(center: Offset(cx - r * 0.45, cy - r * 0.45), width: r * 0.35, height: r * 0.2),
      Paint()..color = Colors.white.withValues(alpha: 0.7),
    );
  }

  void _face(Canvas canvas, double cx, double cy, double r, Paint line) {
    final eye = Paint()..color = const Color(0xFF3B2F2A);
    final ey = cy - r * 0.1;
    final closed = mood == Mood.resting || activity == TaskCategory.study && t > 0.85;
    for (final s in [-1, 1]) {
      final c = Offset(cx + s * r * 0.35, ey);
      if (closed) {
        canvas.drawArc(Rect.fromCenter(center: c, width: r * 0.22, height: r * 0.14), 0, math.pi, false, line);
      } else if (mood == Mood.happy) {
        canvas.drawArc(Rect.fromCenter(center: c, width: r * 0.22, height: r * 0.2), math.pi, math.pi, false, line);
      } else {
        canvas.drawCircle(c, r * 0.08, eye);
      }
    }
    // 볼
    final blush = Paint()..color = const Color(0xFFFF9FB2).withValues(alpha: 0.6);
    canvas.drawCircle(Offset(cx - r * 0.55, cy + r * 0.15), r * 0.1, blush);
    canvas.drawCircle(Offset(cx + r * 0.55, cy + r * 0.15), r * 0.1, blush);
    // 입
    final mouth = Rect.fromCenter(center: Offset(cx, cy + r * 0.2), width: r * 0.25, height: r * 0.18);
    if (mood == Mood.sulky || mood == Mood.missedYou) {
      canvas.drawArc(mouth.shift(Offset(0, r * 0.08)), math.pi, math.pi, false, line);
    } else {
      canvas.drawArc(mouth, 0, math.pi, false, line);
    }
    if (mood == Mood.sulky) {
      // 눈물 한 방울
      canvas.drawCircle(Offset(cx + r * 0.38, ey + r * 0.2), r * 0.05, Paint()..color = const Color(0xFF7EC8F2));
    }
  }

  void _crown(Canvas canvas, double cx, double y, double r) {
    final p = Path()
      ..moveTo(cx - r * 0.3, y)
      ..lineTo(cx - r * 0.3, y - r * 0.25)
      ..lineTo(cx - r * 0.15, y - r * 0.12)
      ..lineTo(cx, y - r * 0.3)
      ..lineTo(cx + r * 0.15, y - r * 0.12)
      ..lineTo(cx + r * 0.3, y - r * 0.25)
      ..lineTo(cx + r * 0.3, y)
      ..close();
    canvas.drawPath(p, Paint()..color = const Color(0xFFFFC94D));
  }

  void _prop(Canvas canvas, double cx, double cy, double r) {
    switch (activity) {
      case TaskCategory.study:
        final book = Rect.fromCenter(center: Offset(cx, cy + r * 0.75), width: r * 0.9, height: r * 0.35);
        canvas.drawRect(book, Paint()..color = const Color(0xFF6C9BD2));
        canvas.drawLine(book.topCenter, book.bottomCenter, Paint()..color = Colors.white..strokeWidth = 2);
      case TaskCategory.exercise:
        final band = Rect.fromCenter(center: Offset(cx, cy - r * 0.55), width: r * 1.5, height: r * 0.18);
        canvas.drawRRect(RRect.fromRectXY(band, 4, 4), Paint()..color = const Color(0xFFE85D75));
      case TaskCategory.hobby:
        canvas.drawCircle(Offset(cx + r * 0.95, cy + r * 0.3), r * 0.22, Paint()..color = const Color(0xFFFFB347));
      case TaskCategory.life:
        canvas.drawCircle(Offset(cx + r * 0.95, cy + r * 0.3), r * 0.2, Paint()..color = const Color(0xFF9ED2F6));
      case null:
        break;
    }
    if (mood == Mood.resting) {
      final tp = TextPainter(
        text: TextSpan(text: 'z z', style: TextStyle(fontSize: r * 0.4, color: const Color(0xFF7A6A62))),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, Offset(cx + r * 0.8, cy - r * 1.2 - t * r * 0.2));
    }
  }

  @override
  bool shouldRepaint(covariant PetPainter old) =>
      old.t != t || old.stage != stage || old.mood != mood || old.activity != activity || old.species != species;
}

/// 숨쉬고 통통 튀는 캐릭터.
class PetView extends StatefulWidget {
  const PetView({
    super.key,
    required this.species,
    required this.stage,
    required this.mood,
    this.activity,
    this.size = 180,
  });

  final Species species;
  final int stage;
  final Mood mood;
  final TaskCategory? activity;
  final double size;

  @override
  State<PetView> createState() => _PetViewState();
}

class _PetViewState extends State<PetView> with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 1600))..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox.square(
      dimension: widget.size,
      child: AnimatedBuilder(
        animation: _c,
        builder: (_, _) => CustomPaint(
          painter: PetPainter(
            species: widget.species,
            stage: widget.stage,
            mood: widget.mood,
            activity: widget.activity,
            t: _c.value,
          ),
        ),
      ),
    );
  }
}
