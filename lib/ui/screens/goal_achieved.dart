import '../../l10n/tr.dart';
import '../keep_words.dart';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../domain/events.dart';
import '../../domain/species.dart';
import '../sfx.dart';
import '../widgets/currency.dart';
import '../widgets/pet_sprite.dart';


/// 목표를 이뤘을 때: 팻말에 "이룸" 도장이 쾅 찍히고 꽃가루가 날린다.
Future<void> showGoalAchieved(BuildContext context, String goal) {
  return showGeneralDialog(
    context: context,
    barrierDismissible: false,
    barrierLabel: tr('이룸'),
    barrierColor: const Color(0xD0000000),
    transitionDuration: const Duration(milliseconds: 200),
    pageBuilder: (ctx, _, _) => _Celebrate(
      builder: (t) {
        final stamp = Curves.easeOutBack.transform(((t - 0.25) / 0.25).clamp(0.0, 1.0));
        return Column(mainAxisSize: MainAxisSize.min, children: [
          Text(tr('다짐을 이뤘어요!'), style: TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.bold)),
          const SizedBox(height: 16),
          Stack(clipBehavior: Clip.none, alignment: Alignment.center, children: [
            Container(
              width: 260,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 22),
              decoration: BoxDecoration(
                color: const Color(0xFFE9C08A),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: const Color(0xFF5B3524), width: 3),
              ),
              child: Text(goal,
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 18, color: Color(0xFF3B2418), fontWeight: FontWeight.bold)),
            ),
            if (stamp > 0)
              Positioned(
                right: -14,
                bottom: -22,
                child: Transform.rotate(
                  angle: -0.25,
                  child: Transform.scale(
                    scale: 2.4 - 1.4 * stamp,
                    child: Opacity(
                      opacity: stamp.clamp(0.0, 1.0),
                      child: Container(
                        key: const Key('goalStamp'),
                        width: 72,
                        height: 72,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(color: const Color(0xFFD94A3A), width: 4),
                          color: const Color(0x22D94A3A),
                        ),
                        child: Text(tr('이룸'),
                            style: TextStyle(fontSize: 20, color: Color(0xFFD94A3A), fontWeight: FontWeight.w900)),
                      ),
                    ),
                  ),
                ),
              ),
          ]),
          const SizedBox(height: 34),
          Text(keepWords(tr('정말 대단해요. 그동안 쌓은 하루하루가 해냈어요!\n앨범의 명예의 전당에 남았어요.')),
              textAlign: TextAlign.center, style: TextStyle(color: Colors.white.withValues(alpha: 0.9), fontSize: 14)),
        ]);
      },
      onStamp: () => SfxPlayer.play(Sfx.stamp),
      stampAt: 0.3,
      okKey: const Key('goalOk'),
    ),
  );
}

/// 다 자랐을 때(마지막 단계): 학사모 쓴 펫, 꽃가루, 졸업 축하.
Future<void> showGraduation(BuildContext context, {required Species species, required int stage, required String name}) {
  return showGeneralDialog(
    context: context,
    barrierDismissible: false,
    barrierLabel: tr('졸업'),
    barrierColor: const Color(0xD0000000),
    transitionDuration: const Duration(milliseconds: 200),
    pageBuilder: (ctx, _, _) => _Celebrate(
      builder: (t) {
        final hop = (math.sin(t * math.pi * 6) * 6).abs();
        return Column(mainAxisSize: MainAxisSize.min, children: [
          Text(tr('{p0|이} 졸업했어요!', {'p0': name}),
              key: const Key('graduationTitle'),
              style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          Transform.translate(
            offset: Offset(0, -hop),
            child: SizedBox(
              width: 170,
              height: 170,
              child: Stack(clipBehavior: Clip.none, children: [
                Positioned.fill(child: PixelImage(petStageAsset(species, stage), size: 170)),
                const Positioned(top: 4, left: 50, width: 70, height: 46, child: CustomPaint(painter: _CapPainter())),
              ]),
            ),
          ),
          const SizedBox(height: 10),
          Container(
            width: 290,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: const Color(0xFFFFFAEA),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: inkColor, width: 2.5),
            ),
            child: Text(
              tr('도감에 졸업 사진이 남았어요.\n상점 "알"에서 새 친구를 데려와요.'),
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 14, height: 1.5, color: inkColor),
            ),
          ),
        ]);
      },
      onStamp: () => SfxPlayer.play(Sfx.cheer),
      stampAt: 0.05,
      okKey: const Key('graduationOk'),
    ),
  );
}

/// 특별한 날(생일·기념일·명절) 선물.
Future<void> showEventGift(BuildContext context, DayEvent e, int seeds, Species species, int stage) {
  return showGeneralDialog(
    context: context,
    barrierDismissible: false,
    barrierLabel: e.title,
    barrierColor: const Color(0xD0000000),
    transitionDuration: const Duration(milliseconds: 200),
    pageBuilder: (ctx, _, _) => _Celebrate(
      builder: (t) {
        final pop = Curves.elasticOut.transform((t / 0.35).clamp(0.0, 1.0));
        return Column(mainAxisSize: MainAxisSize.min, children: [
          Transform.scale(scale: 0.3 + 0.7 * pop, child: Text(e.emoji, style: const TextStyle(fontSize: 64))),
          const SizedBox(height: 4),
          Text(e.title,
              key: const Key('eventTitle'),
              style: const TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.bold)),
          const SizedBox(height: 26), // 폴짝 뛸 때 글을 가리지 않게
          PetMotion(species: species, stage: stage, size: 120, loops: 5),
          const SizedBox(height: 8),
          Container(
            width: 290,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: const Color(0xFFFFFAEA),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: inkColor, width: 2.5),
            ),
            child: Column(children: [
              Text(e.line, textAlign: TextAlign.center, style: const TextStyle(fontSize: 15, height: 1.5, color: inkColor)),
              if (seeds > 0) ...[
                const SizedBox(height: 8),
                Text(tr('선물 씨앗 +{p0}', {'p0': commas(seeds)}), style: const TextStyle(fontSize: 15, color: Color(0xFF2F7A38), fontWeight: FontWeight.bold)),
              ],
            ]),
          ),
        ]);
      },
      onStamp: () => SfxPlayer.play(Sfx.goal),
      stampAt: 0.05,
      okKey: const Key('eventOk'),
    ),
  );
}

class _Celebrate extends StatefulWidget {
  const _Celebrate({required this.builder, required this.onStamp, required this.stampAt, required this.okKey});
  final Widget Function(double t) builder;
  final VoidCallback onStamp;
  final double stampAt;
  final Key okKey;

  @override
  State<_Celebrate> createState() => _CelebrateState();
}

class _CelebrateState extends State<_Celebrate> with SingleTickerProviderStateMixin {
  late final AnimationController _a = AnimationController(vsync: this, duration: const Duration(milliseconds: 4000))
    ..forward();
  bool _played = false;

  @override
  void dispose() {
    _a.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Material(
      type: MaterialType.transparency,
      child: AnimatedBuilder(
        animation: _a,
        builder: (context, _) {
          final t = _a.value;
          if (!_played && t >= widget.stampAt) {
            _played = true;
            widget.onStamp();
          }
          return Stack(children: [
            Positioned.fill(child: IgnorePointer(child: CustomPaint(painter: _ConfettiPainter(t)))),
            // 작은 폰·큰 글씨에서 화면보다 길면 밀어서 단추까지 내려간다.
            Center(
              child: SafeArea(child: SingleChildScrollView(clipBehavior: Clip.none, padding: const EdgeInsets.symmetric(vertical: 12), child: Column(mainAxisSize: MainAxisSize.min, children: [
                widget.builder(t),
                const SizedBox(height: 18),
                FilledButton(
                  key: widget.okKey,
                  onPressed: t > 0.15 ? () => Navigator.of(context).pop() : null,
                  child: Padding(
                      padding: EdgeInsets.symmetric(horizontal: 20, vertical: 4),
                      child: Text(tr('고마워!'), style: TextStyle(fontSize: 16))),
                ),
              ]))),
            ),
          ]);
        },
      ),
    );
  }
}

/// 위에서 떨어지는 꽃가루(같은 자리·속도로 매번 같게).
class _ConfettiPainter extends CustomPainter {
  _ConfettiPainter(this.t);
  final double t;
  static const _colors = [
    Color(0xFFFF6F91),
    Color(0xFFFFD24A),
    Color(0xFF7BC67B),
    Color(0xFF5B9EE8),
    Color(0xFFB98CF0),
    Color(0xFFFF9A5A),
  ];

  @override
  void paint(Canvas canvas, Size s) {
    final r = math.Random(7);
    for (var i = 0; i < 70; i++) {
      final x0 = r.nextDouble() * s.width;
      final speed = 0.5 + r.nextDouble() * 0.8;
      final delay = r.nextDouble() * 0.5;
      final p = ((t - delay) * speed * 1.6).clamp(-1.0, 2.0);
      if (p <= 0) continue;
      final y = -20 + p * (s.height + 40);
      if (y > s.height + 20) continue;
      final x = x0 + math.sin(p * 8 + i) * 18;
      canvas.save();
      canvas.translate(x, y);
      canvas.rotate(p * 10 + i);
      canvas.drawRect(const Rect.fromLTWH(-4, -2.5, 8, 5), Paint()..color = _colors[i % _colors.length]);
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant _ConfettiPainter old) => old.t != t;
}

/// 학사모.
class _CapPainter extends CustomPainter {
  const _CapPainter();

  @override
  void paint(Canvas canvas, Size s) {
    final ink = Paint()
      ..color = inkColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5
      ..strokeJoin = StrokeJoin.round;
    final top = Path()
      ..moveTo(s.width * 0.5, 0)
      ..lineTo(s.width, s.height * 0.28)
      ..lineTo(s.width * 0.5, s.height * 0.56)
      ..lineTo(0, s.height * 0.28)
      ..close();
    final band = Rect.fromLTWH(s.width * 0.22, s.height * 0.38, s.width * 0.56, s.height * 0.42);
    canvas.drawRect(band, Paint()..color = const Color(0xFF2F2A3A));
    canvas.drawRect(band, ink);
    canvas.drawPath(top, Paint()..color = const Color(0xFF3A3448));
    canvas.drawPath(top, ink);
    // 술.
    canvas.drawLine(Offset(s.width * 0.5, s.height * 0.28), Offset(s.width * 0.88, s.height * 0.42),
        Paint()
          ..color = const Color(0xFFFFD24A)
          ..strokeWidth = 2.5);
    canvas.drawLine(Offset(s.width * 0.88, s.height * 0.42), Offset(s.width * 0.88, s.height * 0.86),
        Paint()
          ..color = const Color(0xFFFFD24A)
          ..strokeWidth = 3);
    canvas.drawCircle(Offset(s.width * 0.5, s.height * 0.28), 3, Paint()..color = const Color(0xFFFFD24A));
  }

  @override
  bool shouldRepaint(covariant CustomPainter old) => false;
}
