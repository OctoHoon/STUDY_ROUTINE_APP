import '../../l10n/tr.dart';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'pixel_beat.dart';

import '../../data/app_controller.dart';
import '../../domain/models.dart';
import '../../domain/species.dart';
import 'currency.dart';
import 'pet_bounds.dart';
import 'pet_sprite.dart';

/// 분류별 시계 색.
const categoryColors = {
  TaskCategory.study: Color(0xFF5B9EE8),
  TaskCategory.exercise: Color(0xFF7BC47F),
  TaskCategory.hobby: Color(0xFFF07FAE), // 밤 띠(연보라)와 겹치지 않게 분홍(12-21 사용자)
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
/// [nowHour]가 없으면(지난 날) 펫 없이 기록 띠만 보인다.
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
    this.progress,
    this.size = 210,
    this.tight = false,
  });

  /// true면 고리와 펫이 실제로 차지하는 높이만 쓴다(위·아래 빈 띠 없이). 펫이 고리 위에 올라서면
  /// 그만큼 위가 늘어나 위에 놓인 글(제목 줄)을 가리지 않는다(12-22 사용자: 펫이 '오늘 기록' 글을 가림).
  final bool tight;

  final List<ClockPart> parts;
  final String label;
  final String sublabel;
  final Species species;
  final int stage;
  final double? nowHour;
  final bool done;

  /// 오늘 목표 대비 비율(0~1 넘을 수 있음). 있으면 안쪽에 금색 고리로 보여 준다.
  final double? progress;
  final double size;

  @override
  State<DayClock> createState() => _DayClockState();
}

/// 지금 시각에 펫이 고리 아래로 얼마나 내려오나(0~1). 홈 카드가 아래 자리를 비울 때 쓴다.
double petDropAt(double hour) => (1 - math.cos(2 * math.pi * (hour + 12) / 24)) / 2;

/// 펫이 고리 위나 아래로 얼마나 삐져나오나(0~1, 낮 12시·자정에 1, 6시·18시에 0). 홈이 카드 높이를 고르게 맞출 때 쓴다.
double petOverhangAt(double hour) => math.cos(2 * math.pi * (hour + 12) / 24).abs();

class _DayClockState extends State<DayClock> {
  int _frame = 0;

  String get _anim => widget.stage == 0 ? 'wobble' : 'walk_east';

  @override
  void initState() {
    super.initState();
    PixelBeat.add(_beat);
  }

  void _beat() {
    if (mounted && widget.nowHour != null) setState(() => _frame++);
  }

  @override
  void dispose() {
    PixelBeat.remove(_beat);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final size = widget.size;
    final c = size / 2;
    final r = size * 0.40;
    final h = widget.nowHour ?? 12;
    // 낮 12시가 위, 밤 0시가 아래(좌우가 6시·18시).
    final ang = 2 * math.pi * (h + 12) / 24;
    final petSize = size * 0.32;
    // 펫 그림의 보이는 테두리가 고리 바깥 원에 닿게 둔다(어느 시각이든 고리에 붙어 돈다, 12-22 사용자:
    // 고리와 떨어져 도는 게 거슬림). 위에선 발이 고리에, 옆에선 몸 옆이, 맨 아래(자정)에선 머리가 고리에 닿는다.
    final k = petSize / rigBox;
    final bb = petClockBounds['${widget.species.name}/s${widget.stage + 1}'] ?? const [24, 30, 72, 88];
    final bw = (bb[2] - bb[0]) * k, bh = (bb[3] - bb[1]) * k;
    final sinA = math.sin(ang), cosA = math.cos(ang);
    final drop = (1 - cosA) / 2;
    // 위에선 발이 테두리 선에 살짝 묻히고, 아래로 갈수록 머리가 띠에 조금 걸친다.
    final sink = 2 + drop * r * 0.06;
    // 그림 모양대로 잰 '고리 쪽으로 뻗은 거리'(10도 간격 표)를 써서, 대각선에서도 그림 끝이 고리에 닿게 한다.
    final flipNow = (h >= 18 || h < 6) && widget.nowHour != null;
    double extent() {
      if (bb.length < 40) return sinA.abs() * bw / 2 + cosA.abs() * bh / 2;
      var deg = (ang * 180 / math.pi) % 360;
      if (flipNow) deg = (360 - deg) % 360; // 좌우 뒤집힌 그림은 반대 방향 값
      final i = deg ~/ 10, f = deg / 10 - i;
      return (bb[4 + i % 36] * (1 - f) + bb[4 + (i + 1) % 36] * f) * k;
    }
    final reach = r + extent() - sink;
    final vx = c + reach * sinA, vy = c - reach * cosA; // 보이는 몸 가운데
    final facingLeft = h >= 18 || h < 6;
    final s = widget.species, st = widget.stage;
    final running = widget.nowHour != null && hasAnim(s, st, _anim);
    final asset = running
        ? petAnimFrame(s, st, _anim, _frame)
        : petFacingAsset(s, st, widget.nowHour == null ? 'south' : 'east');
    Widget pet = PixelImage(asset, size: petSize);
    final flip = facingLeft && widget.nowHour != null;
    if (flip) {
      pet = Transform.flip(flipX: true, child: pet);
    }
    // 그림 상자 위치: 보이는 몸 가운데가 (vx, vy)에 오게.
    final midX = ((bb[0] + bb[2]) / 2 - rigBox / 2) * k * (flip ? -1 : 1);
    final boxLeft = vx - midX - petSize / 2;
    final boxTop = vy - (bb[1] + bb[3]) / 2 * k;
    final hasPet = widget.nowHour != null;
    // 그릴 범위: tight면 고리(그림자 포함)와 펫이 닿는 곳만.
    final top = widget.tight ? math.min(c - r - 3, hasPet ? vy - bh / 2 - 2 : c - r - 3) : 0.0;
    final bottom = widget.tight
        ? math.max(c + r + 8, hasPet ? vy + bh / 2 + 4 : 0)
        : (hasPet ? math.max(size + 10, vy + bh / 2 + 6) : size + 10);
    final dy = -top;
    // 글자 크기는 시계 크기에 맞춰 정하므로 기기 글자 크기 설정은 따르지 않는다.
    return MediaQuery.withNoTextScaling(child: SizedBox(
      width: size,
      height: bottom - top,
      child: Stack(clipBehavior: Clip.none, children: [
        Positioned(
          left: 0,
          top: dy,
          width: size,
          height: size,
          child: CustomPaint(painter: _ClockPainter(widget.parts, widget.nowHour, widget.done, widget.progress)),
        ),
        Positioned(
          // 6은 띠로 옮겼으니 금색 목표 고리 안쪽(반지름 약 0.5r)을 다 쓴다.
          left: c - r * 0.45,
          top: dy + c - r * 0.34,
          width: r * 0.90,
          height: r * 0.68,
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(widget.label,
                  key: const Key('clockLabel'),
                  style: TextStyle(fontSize: size * 0.11, color: inkColor, fontWeight: FontWeight.w800, height: 1.1, shadows: _halo)),
            ),
            FittedBox(
              child: Text(widget.done ? tr('목표 달성!') : widget.sublabel,
                  style: TextStyle(
                      fontSize: size * 0.062,
                      fontWeight: FontWeight.w600,
                      shadows: _halo,
                      color: widget.done ? const Color(0xFFC98A00) : const Color(0xFF8A7A6A))),
            ),
          ]),
        ),
        // 펫 그림은 96칸 상자에 발이 88칸쯤 오도록 들어 있다. 지난 날 시계엔 펫을 두지 않는다(글자와 겹쳐서).
        if (widget.nowHour != null)
        Positioned(
          left: boxLeft,
          top: dy + boxTop,
          child: IgnorePointer(child: pet),
        ),
      ]),
    ));
  }
}

/// 시침 위에 얹힌 가운데 글자가 잘 읽히게 두르는 흰 테두리.
const _halo = [Shadow(color: Colors.white, blurRadius: 3), Shadow(color: Colors.white, blurRadius: 6), Shadow(color: Colors.white, blurRadius: 10)];

class _ClockPainter extends CustomPainter {
  _ClockPainter(this.parts, this.nowHour, this.done, this.progress);
  final List<ClockPart> parts;
  final double? nowHour;
  final bool done;
  final double? progress;

  /// 단순한 24시간 고리: 바깥 띠에 기록한 시간대를 칠하고, 안쪽엔 오늘 목표 고리와 시간.
  @override
  void paint(Canvas canvas, Size s) {
    final c = Offset(s.width / 2, s.width / 2);
    final r = s.width * 0.40;
    final inner = r * 0.70; // 띠 안쪽 반지름
    final mid = (r + inner) / 2, bandW = r - inner;
    Offset at(double rad, double a) => c + Offset(rad * math.sin(a), -rad * math.cos(a));
    // 낮 12시가 위(밤은 아래 반).
    double angOf(double hour) => 2 * math.pi * (hour + 12) / 24;
    double spanOf(double hours) => 2 * math.pi * hours / 24;
    Paint stroke(Color col, double w) => Paint()
      ..color = col
      ..style = PaintingStyle.stroke
      ..strokeWidth = w;

    // 그림자 + 바깥 띠 바탕(낮은 크림, 밤은 연보라).
    canvas.drawCircle(c + const Offset(0, 4), r + 2, Paint()..color = inkColor);
    canvas.drawCircle(c, r, Paint()..color = const Color(0xFFFFF6DA));
    final bandRect = Rect.fromCircle(center: c, radius: mid);
    // 낮(6~18시, 위 반)은 노랑, 밤(아래 반)은 보라로 또렷하게.
    canvas.drawArc(bandRect, angOf(6) - math.pi / 2, spanOf(12), false, stroke(const Color(0xFFFFE49A), bandW));
    canvas.drawArc(bandRect, angOf(18) - math.pi / 2, spanOf(12), false, stroke(const Color(0xFFD5C8F4), bandW));

    // 기록한 시간대(띠 위에 둥근 끝 막대).
    for (final p in parts) {
      final h = p.endHour - p.startHour;
      if (h <= 0) continue;
      final col = categoryColors[p.category]!;
      // 흰 테두리로 띠 바탕과 갈라 보이게.
      canvas.drawArc(bandRect, angOf(p.startHour) - math.pi / 2, math.max(spanOf(h), 0.02), false,
          stroke(Colors.white, bandW - 2)..strokeCap = StrokeCap.butt);
      final paint = stroke(p.running ? Color.lerp(col, Colors.white, 0.35)! : col, bandW - 6)..strokeCap = StrokeCap.butt;
      canvas.drawArc(bandRect, angOf(p.startHour) - math.pi / 2, math.max(spanOf(h), 0.02), false, paint);
    }

    // 시계 눈금: 바깥 테두리에서 안으로 짧은 눈금(1시간), 3시간마다 길게, 6시간마다 가장 굵고 길게.
    for (var hh = 0; hh < 24; hh++) {
      final a = angOf(hh.toDouble());
      final major = hh % 6 == 0, mid3 = hh % 3 == 0;
      // 6시·18시는 띠 안쪽에 '6' 글자가 있어 눈금을 짧게.
      final len = bandW * (hh % 12 == 6 ? 0.3 : (major ? 0.55 : (mid3 ? 0.38 : 0.24)));
      canvas.drawLine(at(r - 1, a), at(r - len, a), Paint()
        ..color = inkColor.withValues(alpha: major ? 0.9 : (mid3 ? 0.7 : 0.45))
        ..strokeWidth = major ? 3 : (mid3 ? 2 : 1.4)
        ..strokeCap = StrokeCap.round);
    }

    // 안쪽 판.
    canvas.drawCircle(c, inner, Paint()..color = Colors.white);
    canvas.drawCircle(c, inner, stroke(inkColor, 2.5));
    canvas.drawCircle(c, r, stroke(inkColor, 3));

    // 오늘 목표 고리(안쪽 판 가장자리, 12시부터 시계 방향).
    if (progress != null) {
      final gr = inner - bandW * 0.32;
      final gRect = Rect.fromCircle(center: c, radius: gr);
      canvas.drawCircle(c, gr, stroke(const Color(0xFFF3EBD8), bandW * 0.26));
      final f = progress!.clamp(0.0, 1.0);
      if (f > 0) {
        canvas.drawArc(gRect, -math.pi / 2, 2 * math.pi * f, false,
            stroke(done ? const Color(0xFFFFC533) : const Color(0xFFFFD24A), bandW * 0.26)..strokeCap = StrokeCap.round);
      }
    }

    // 주요 시각: 위 해(낮 12시), 아래 달(밤 12시), 좌우 6(오전·오후 6시).
    for (final hh in [0, 6, 12, 18]) {
      final tp = TextPainter(
        text: TextSpan(
            text: hh == 12 ? '☀' : (hh == 0 ? '☾' : '6'),
            style: TextStyle(
                fontSize: s.width * (hh % 12 == 0 ? 0.065 : 0.055),
                color: hh == 12 ? const Color(0xFFF0A020) : (hh == 0 ? const Color(0xFF7A68C4) : const Color(0xFF8A7A6A)),
                fontWeight: FontWeight.w800,
                // 띠 위에 얹히는 6은 기록 색 위에서도 읽히게 흰 테두리.
                shadows: hh % 12 == 0 ? null : const [Shadow(color: Colors.white, blurRadius: 2), Shadow(color: Colors.white, blurRadius: 4)])),
        textDirection: TextDirection.ltr,
      )..layout();
      // 좌우 6은 바깥 띠(낮·밤 경계) 가운데에 둔다: 가운데 글(시간·목표 %)이 6을 가리지 않게(12-22 사용자).
      final rr = hh % 12 != 0 ? inner + bandW * 0.36 : (progress != null ? inner - bandW * 0.85 : inner - bandW * 0.45);
      tp.paint(canvas, at(rr, angOf(hh.toDouble())) - Offset(tp.width / 2, tp.height / 2));
    }

    // 지금 시각: 펫 발밑 고리에 진한 눈금 하나(펫이 시각을 가리킨다).
    if (nowHour != null) {
      final a = angOf(nowHour!);
      canvas.drawLine(at(r + 1, a), at(inner + bandW * 0.15, a), Paint()
        ..color = const Color(0xFFE0533D)
        ..strokeWidth = 4
        ..strokeCap = StrokeCap.round);
    }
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
