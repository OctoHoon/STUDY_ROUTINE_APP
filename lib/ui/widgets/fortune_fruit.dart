import '../../l10n/tr.dart';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import '../keep_words.dart';

import '../sfx.dart';
import 'currency.dart';

/// 하루 마감 뒤: 가지에 열린 열매를 톡 누르면 흔들리다 쪼개지고, 따뜻한 한 줄이 펼쳐진다.
Future<void> showFortuneFruit(BuildContext context, String text) {
  return showGeneralDialog(
    context: context,
    barrierDismissible: false,
    barrierLabel: tr('열매'),
    barrierColor: const Color(0xD0000000),
    transitionDuration: const Duration(milliseconds: 200),
    pageBuilder: (ctx, _, _) => _FortuneFruit(text: text),
  );
}

class _FortuneFruit extends StatefulWidget {
  const _FortuneFruit({required this.text});
  final String text;

  @override
  State<_FortuneFruit> createState() => _FortuneFruitState();
}

class _FortuneFruitState extends State<_FortuneFruit> with TickerProviderStateMixin {
  // 가지에 달려 살랑살랑.
  late final AnimationController _sway = AnimationController(vsync: this, duration: const Duration(milliseconds: 1600))
    ..repeat(reverse: true);
  // 누른 뒤: 0~0.3 흔들림, 0.3~0.55 쪼개짐, 0.5~1 쪽지 펼침.
  late final AnimationController _open = AnimationController(vsync: this, duration: const Duration(milliseconds: 1500));
  bool _tapped = false;

  @override
  void dispose() {
    _sway.dispose();
    _open.dispose();
    super.dispose();
  }

  void _tap() {
    if (_tapped) return;
    _tapped = true;
    SfxPlayer.play(Sfx.poke);
    _open.forward();
    Future.delayed(const Duration(milliseconds: 470), () => SfxPlayer.play(Sfx.hatch));
  }

  @override
  Widget build(BuildContext context) {
    // 열매 말고 화면 아무 데나 눌러도 열린다(12-24 점검: 빈 곳을 누르면 아무 반응이 없어 갇힌 느낌).
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: _tapped ? null : _tap,
      child: Material(
      type: MaterialType.transparency,
      child: Center(
        child: AnimatedBuilder(
          animation: Listenable.merge([_sway, _open]),
          builder: (context, _) {
            final t = _open.value;
            final shake = t < 0.3 ? math.sin(t / 0.3 * math.pi * 6) * 0.18 * (1 - t / 0.3) : 0.0;
            final split = ((t - 0.3) / 0.25).clamp(0.0, 1.0);
            final paper = Curves.easeOutBack.transform(((t - 0.5) / 0.5).clamp(0.0, 1.0));
            final swing = (_sway.value - 0.5) * 0.12;
            // 글씨가 크면 쪽지가 길어지므로 쪽지 높이만큼 늘어나고, 화면보다 길면 밀어 본다(단추가 안 눌리던 것, 1-2 점검).
            return SingleChildScrollView(
              clipBehavior: Clip.none,
              child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 320),
              child: Stack(clipBehavior: Clip.none, alignment: Alignment.topCenter, children: [
                const SizedBox(width: 320, height: 460),
                // 가지.
                Positioned(top: 0, left: 40, right: 40, height: 60, child: CustomPaint(painter: _BranchPainter())),
                // 열매(쪼개지면 반쪽이 양옆으로 떨어진다).
                Positioned(
                  top: 40,
                  child: Transform.rotate(
                    angle: swing + shake,
                    alignment: Alignment.topCenter,
                    child: GestureDetector(
                      key: const Key('fortuneFruit'),
                      onTap: _tap,
                      child: SizedBox(
                        width: 150,
                        height: 170,
                        child: CustomPaint(painter: _FruitPainter(split)),
                      ),
                    ),
                  ),
                ),
                // 반짝이.
                if (split > 0 && split < 1)
                  for (var k = 0; k < 10; k++)
                    Positioned(
                      top: 130 + math.sin(k * 1.7) * 60 * split,
                      left: 160 + math.cos(k * 0.63 * math.pi) * 120 * split - 8,
                      child: Opacity(
                        opacity: 1 - split,
                        child: const Icon(Icons.auto_awesome, color: Color(0xFFFFD24A), size: 18),
                      ),
                    ),
                // 안내 또는 쪽지.
                if (!_tapped)
                  Positioned(
                    top: 230,
                    child: Column(children: [
                      Text(tr('오늘의 열매가 열렸어!'),
                          style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold)),
                      const SizedBox(height: 6),
                      Text(tr('톡 눌러 봐'), style: TextStyle(color: Colors.white.withValues(alpha: 0.8), fontSize: 14)),
                    ]),
                  ),
                if (paper > 0)
                  Padding(
                    padding: const EdgeInsets.only(top: 150, bottom: 12),
                    child: Transform.scale(
                      scale: 0.4 + 0.6 * paper,
                      child: Opacity(
                        opacity: paper.clamp(0.0, 1.0),
                        child: Container(
                          key: const Key('fortuneText'),
                          width: 280,
                          padding: const EdgeInsets.fromLTRB(20, 18, 20, 12),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFFFAEA),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: inkColor, width: 2.5),
                            boxShadow: const [BoxShadow(color: Color(0x55000000), offset: Offset(0, 4), blurRadius: 8)],
                          ),
                          child: Column(mainAxisSize: MainAxisSize.min, children: [
                            Text(tr('🌱 오늘의 한 줄'), style: TextStyle(fontSize: 12, color: Color(0xFF6F6152))),
                            const SizedBox(height: 10),
                            Text(niceLines(widget.text),
                                textAlign: TextAlign.center,
                                style: const TextStyle(fontSize: 17, height: 1.5, color: inkColor)),
                            const SizedBox(height: 14),
                            FilledButton(
                              key: const Key('fortuneKeep'),
                              onPressed: paper > 0.9
                                  ? () {
                                      SfxPlayer.play(Sfx.tap);
                                      Navigator.of(context).pop();
                                    }
                                  : null,
                              child: Text(tr('간직할게')),
                            ),
                          ]),
                        ),
                      ),
                    ),
                  ),
              ]),
            ));
          },
        ),
      ),
    ),
    );
  }
}

class _BranchPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size s) {
    final ink = Paint()
      ..color = inkColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round;
    final path = Path()
      ..moveTo(0, 18)
      ..quadraticBezierTo(s.width * 0.3, 4, s.width / 2, 26)
      ..quadraticBezierTo(s.width * 0.75, 8, s.width, 14);
    canvas.drawPath(path, Paint()
      ..color = const Color(0xFF8A5A36)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 9
      ..strokeCap = StrokeCap.round);
    canvas.drawPath(path, ink..strokeWidth = 2);
    for (final (x, y, a) in [(0.18, 10.0, -0.6), (0.78, 6.0, 0.5)]) {
      canvas.save();
      canvas.translate(s.width * x, y);
      canvas.rotate(a);
      final leaf = Rect.fromCenter(center: const Offset(0, -10), width: 16, height: 26);
      canvas.drawOval(leaf, Paint()..color = const Color(0xFF7BC67B));
      canvas.drawOval(leaf, ink..strokeWidth = 2);
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter old) => false;
}

/// 동글동글 황금 복숭아. [split] 0이면 온전, 1이면 반쪽이 양옆으로 떨어져 사라짐.
/// 글귀 열매 작은 그림(앨범에서 이모지 대신).
class FruitIcon extends StatelessWidget {
  const FruitIcon({super.key, required this.size});
  final double size;

  @override
  Widget build(BuildContext context) => SizedBox(
        width: size,
        height: size,
        child: FittedBox(child: SizedBox(width: 75, height: 85, child: CustomPaint(painter: _FruitPainter(0)))),
      );
}

class _FruitPainter extends CustomPainter {
  _FruitPainter(this.split);
  final double split;

  @override
  void paint(Canvas canvas, Size s) {
    final c = Offset(s.width / 2, s.height * 0.58);
    final r = s.width * 0.40;
    final ink = Paint()
      ..color = inkColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3;
    // 꼭지와 잎(쪼개지면 위에 남는다).
    // 어두운 바탕에서도 가지에 달린 게 보이게 가지와 같은 갈색으로.
    canvas.drawLine(Offset(c.dx, 0), Offset(c.dx, c.dy - r + 4), Paint()
      ..color = const Color(0xFF8A5A36)
      ..strokeWidth = 5);
    final leaf = Path()
      ..moveTo(c.dx, c.dy - r + 2)
      ..quadraticBezierTo(c.dx + 30, c.dy - r - 22, c.dx + 44, c.dy - r - 6)
      ..quadraticBezierTo(c.dx + 22, c.dy - r + 10, c.dx, c.dy - r + 2);
    canvas.drawPath(leaf, Paint()..color = const Color(0xFF6CBF6C));
    canvas.drawPath(leaf, ink..strokeWidth = 2.5);

    if (split >= 1) return;
    for (final side in [-1.0, 1.0]) {
      canvas.save();
      final dx = side * 60 * split;
      final dy = 70 * split * split;
      canvas.translate(dx, dy);
      canvas.translate(c.dx, c.dy);
      canvas.rotate(side * 0.9 * split);
      canvas.translate(-c.dx, -c.dy);
      final half = Rect.fromLTRB(side < 0 ? 0 : c.dx, 0, side < 0 ? c.dx : s.width, s.height);
      canvas.clipRect(split > 0 ? half : Offset.zero & s);
      final body = Rect.fromCircle(center: c, radius: r);
      final paint = Paint()
        ..shader = const RadialGradient(
          center: Alignment(-0.35, -0.4),
          colors: [Color(0xFFFFF3B0), Color(0xFFFFC94A), Color(0xFFFF9A5A)],
          stops: [0.0, 0.55, 1.0],
        ).createShader(body)
        ..color = Colors.white.withValues(alpha: 1 - split);
      canvas.saveLayer(body.inflate(6), Paint()..color = Colors.white.withValues(alpha: 1 - split * 0.8));
      canvas.drawCircle(c, r, paint);
      // 복숭아 골.
      canvas.drawArc(Rect.fromCircle(center: c + Offset(r * 0.15, 0), radius: r * 0.85), -1.9, 1.2, false,
          Paint()
            ..color = const Color(0x55D9662E)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 3);
      canvas.drawCircle(c + Offset(-r * 0.38, -r * 0.38), r * 0.16, Paint()..color = Colors.white.withValues(alpha: 0.75));
      if (split > 0) {
        // 갈라진 속살.
        canvas.drawLine(Offset(c.dx, c.dy - r), Offset(c.dx, c.dy + r), Paint()
          ..color = const Color(0xFFFFE9A8)
          ..strokeWidth = 8);
      }
      canvas.drawCircle(c, r, ink..strokeWidth = 3);
      canvas.restore();
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant _FruitPainter old) => old.split != split;
}
