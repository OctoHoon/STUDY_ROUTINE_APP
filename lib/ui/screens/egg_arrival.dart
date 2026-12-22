import '../../l10n/tr.dart';
import '../keep_words.dart';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../domain/rules.dart';
import '../../domain/species.dart';
import '../sfx.dart';
import '../widgets/currency.dart';
import '../widgets/pet_sprite.dart';

/// 알 데려오기 장면: 풍선 세 개에 매달린 알이 살랑살랑 내려와 방석에 톡 →
/// 풍선은 날아가고 알이 통통 흔들린 뒤, 이름을 지어 준다. 고른 이름을 돌려준다(건너뛰면 종 이름).
Future<String?> showEggArrival(BuildContext context, {required Species species, String? leaving}) {
  return Navigator.of(context).push<String>(PageRouteBuilder(
    opaque: false,
    barrierDismissible: false,
    transitionDuration: const Duration(milliseconds: 300),
    pageBuilder: (_, _, _) => EggArrivalScene(species: species, leaving: leaving),
    transitionsBuilder: (_, a, _, child) => FadeTransition(opacity: a, child: child),
  ));
}

class EggArrivalScene extends StatefulWidget {
  const EggArrivalScene({super.key, required this.species, this.leaving});
  final Species species;

  /// 쉬러 가는 지금 펫 이름(있으면 한 줄 인사).
  final String? leaving;

  @override
  State<EggArrivalScene> createState() => _EggArrivalSceneState();
}

class _EggArrivalSceneState extends State<EggArrivalScene> with SingleTickerProviderStateMixin {
  late final AnimationController _a = AnimationController(vsync: this, duration: const Duration(milliseconds: 3400))
    ..addListener(_tick)
    ..forward();
  final _name = TextEditingController();
  bool _landed = false, _ready = false;

  // 시간 구간(0~1)
  static const _fallEnd = 0.55, _popEnd = 0.75;

  void _tick() {
    final t = _a.value;
    if (!_landed && t >= _fallEnd) {
      _landed = true;
      SfxPlayer.play(Sfx.drop);
      HapticFeedback.lightImpact();
    }
    if (!_ready && t >= 0.92) {
      _ready = true;
      SfxPlayer.play(Sfx.cheer);
    }
    setState(() {});
  }

  @override
  void dispose() {
    _a.dispose();
    _name.dispose();
    super.dispose();
  }

  void _done() {
    final n = _name.text.trim();
    Navigator.of(context).pop(n.isEmpty ? widget.species.defaultPetName : n);
  }

  @override
  Widget build(BuildContext context) {
    final t = _a.value;
    final sz = MediaQuery.sizeOf(context);
    final egg = math.min(sz.width * 0.34, 150.0);
    final groundY = sz.height * 0.40;
    // 내려오기: 위에서 살랑살랑(좌우 흔들림은 내려올수록 작게)
    final f = Curves.easeOutCubic.transform((t / _fallEnd).clamp(0.0, 1.0));
    final sway = (1 - f) * math.sin(t * 18) * 18;
    var eggY = -egg * 1.6 + (groundY + egg * 1.6) * f;
    // 착지 뒤 통통 튀기·찌그러짐
    var squash = 1.0;
    if (t > _fallEnd) {
      final k = ((t - _fallEnd) / (1 - _fallEnd));
      final bounce = math.exp(-5 * k) * math.sin(k * math.pi * 5).abs();
      eggY -= bounce * 22;
      squash = 1 + math.exp(-6 * k) * math.sin(k * math.pi * 6) * 0.12;
    }
    // 풍선: 착지까지 알과 함께, 그 뒤엔 위로 날아감
    final pop = ((t - _fallEnd) / (_popEnd - _fallEnd)).clamp(0.0, 1.0);
    final balloonY = eggY - egg * 0.95 - pop * sz.height * 0.6;
    final wobble = t > 0.8 ? math.sin(t * 40) * 0.08 * (1 - ((t - 0.8) / 0.2).clamp(0.0, 1.0)) : 0.0;
    final cx = sz.width / 2 + sway;

    return Scaffold(
      backgroundColor: Colors.transparent,
      resizeToAvoidBottomInset: true,
      body: Stack(children: [
        // 밤하늘 같은 어둑한 배경
        Positioned.fill(
          child: Opacity(
            opacity: (t / 0.15).clamp(0.0, 1.0),
            child: const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0xEE2B2A4A), Color(0xEE4A3A5A)],
                ),
              ),
            ),
          ),
        ),
        // 방석
        Positioned(
          left: sz.width / 2 - egg * 0.75,
          top: groundY + egg * 0.86,
          child: _Cushion(width: egg * 1.5),
        ),
        // 풍선과 줄
        if (pop < 1)
          Positioned(
            left: cx - egg,
            top: balloonY - egg * 0.9 + egg * 0.18, // 알 그림 위 여백만큼 내려 줄이 알에 닿게
            child: Opacity(
              opacity: 1 - pop,
              child: SizedBox(
                width: egg * 2,
                height: egg * 1.9,
                child: CustomPaint(painter: _BalloonPainter(tied: pop == 0, eggTopOffset: egg * 0.9 + egg * 0.95)),
              ),
            ),
          ),
        // 알
        Positioned(
          left: cx - egg / 2,
          top: eggY,
          child: Transform(
            alignment: Alignment.bottomCenter,
            transform: Matrix4.identity()
              ..rotateZ(wobble)
              ..scaleByDouble(1 / squash, squash, 1, 1),
            child: PetSprite(species: widget.species, stage: 0, size: egg),
          ),
        ),
        // 반짝이
        if (t > _fallEnd)
          for (var i = 0; i < 8; i++)
            Positioned(
              left: sz.width / 2 + math.cos(i * math.pi / 4) * egg * (0.6 + 0.5 * pop) - 8,
              top: groundY + egg * 0.5 + math.sin(i * math.pi / 4) * egg * (0.5 + 0.4 * pop) - 8,
              child: Opacity(
                opacity: (1 - ((t - _fallEnd) / 0.4)).clamp(0.0, 1.0),
                child: const Icon(Icons.auto_awesome, size: 16, color: Color(0xFFFFE27A)),
              ),
            ),
        // 이름 짓기 카드
        if (_ready)
          Align(
            alignment: Alignment.bottomCenter,
            child: SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                child: _NameCard(
                  species: widget.species,
                  leaving: widget.leaving,
                  controller: _name,
                  onDone: _done,
                ),
              ),
            ),
          )
        else
          Positioned(
            top: MediaQuery.paddingOf(context).top + 24,
            left: 0,
            right: 0,
            child: Opacity(
              opacity: (t / 0.2).clamp(0.0, 1.0),
              child: Text(tr('어디선가 알이 날아와요…'),
                  textAlign: TextAlign.center, style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w700)),
            ),
          ),
      ]),
    );
  }
}

class _NameCard extends StatelessWidget {
  const _NameCard({required this.species, required this.leaving, required this.controller, required this.onDone});
  final Species species;
  final String? leaving;
  final TextEditingController controller;
  final VoidCallback onDone;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 320),
      curve: Curves.easeOutBack,
      builder: (_, v, child) => Transform.translate(offset: Offset(0, (1 - v) * 60), child: Opacity(opacity: v.clamp(0, 1), child: child)),
      child: Container(
        padding: const EdgeInsets.fromLTRB(18, 16, 18, 14),
        decoration: BoxDecoration(
          color: const Color(0xFFFFFAF2),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: inkColor, width: 2),
          boxShadow: const [BoxShadow(offset: Offset(0, 4), color: inkColor)],
        ),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(tr('{p0} 알이 도착했어요!', {'p0': species.label}),
              textAlign: TextAlign.center, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800, color: inkColor)),
          const SizedBox(height: 4),
          Text(
            leaving == null ? tr('이 알에게 이름을 지어 주세요.') : tr('이 알에게 이름을 지어 주세요.\n{p0|은} 쉬러 가요. 상점 알 칸에서 언제든 다시 데려올 수 있어요.', {'p0': leaving!}),
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 13, color: Color(0xFF8A7A6A), height: 1.4),
          ),
          const SizedBox(height: 12),
          TextField(
            key: const Key('eggName'),
            controller: controller,
            autofocus: true,
            maxLength: Rules.maxPetNameChars,
            textAlign: TextAlign.center,
            textInputAction: TextInputAction.done,
            onSubmitted: (_) => onDone(),
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
            decoration: InputDecoration(
              hintText: species.defaultPetName,
              helperText: tr('나중에 홈에서 이름을 눌러 바꿀 수 있어요'),
              filled: true,
              fillColor: Colors.white,
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
            ),
          ),
          const SizedBox(height: 8),
          FilledButton(
            key: const Key('eggNameDone'),
            style: FilledButton.styleFrom(
              padding: const EdgeInsets.symmetric(vertical: 14),
              backgroundColor: const Color(0xFFFFD24A),
              foregroundColor: inkColor,
              side: const BorderSide(color: inkColor, width: 2),
            ),
            onPressed: onDone,
            child: Text(tr('집으로 데려가기'), style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
          ),
        ]),
      ),
    );
  }
}

class _Cushion extends StatelessWidget {
  const _Cushion({required this.width});
  final double width;
  @override
  Widget build(BuildContext context) => Container(
        width: width,
        height: width * 0.28,
        decoration: BoxDecoration(
          color: const Color(0xFFFF9FB2),
          borderRadius: BorderRadius.all(Radius.elliptical(width / 2, width * 0.14)),
          border: Border.all(color: inkColor, width: 2.5),
          boxShadow: const [BoxShadow(offset: Offset(0, 4), color: Color(0x55000000))],
        ),
      );
}

/// 풍선 세 개(빨강·노랑·파랑)와 알 꼭대기로 이어진 줄.
class _BalloonPainter extends CustomPainter {
  _BalloonPainter({required this.tied, required this.eggTopOffset});
  final bool tied;
  final double eggTopOffset;

  @override
  void paint(Canvas canvas, Size s) {
    final ink = Paint()
      ..color = inkColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    final knot = Offset(s.width / 2, s.height * 0.98);
    const cols = [Color(0xFFFF6F6F), Color(0xFFFFD24A), Color(0xFF6FB7FF)];
    final r = s.width * 0.16;
    final cs = [
      Offset(s.width * 0.28, s.height * 0.30),
      Offset(s.width * 0.50, s.height * 0.18),
      Offset(s.width * 0.72, s.height * 0.30),
    ];
    for (var i = 0; i < 3; i++) {
      final c = cs[i];
      final bottom = c + Offset(0, r * 1.15);
      if (tied) {
        canvas.drawPath(
            Path()
              ..moveTo(bottom.dx, bottom.dy)
              ..quadraticBezierTo((bottom.dx + knot.dx) / 2 + (i - 1) * 6, (bottom.dy + knot.dy) / 2, knot.dx, knot.dy),
            ink..strokeWidth = 1.5);
      }
      final oval = Rect.fromCenter(center: c, width: r * 2, height: r * 2.3);
      canvas.drawOval(oval, Paint()..color = cols[i]);
      canvas.drawOval(oval, ink..strokeWidth = 2.5);
      canvas.drawOval(Rect.fromCenter(center: c + Offset(-r * 0.35, -r * 0.45), width: r * 0.4, height: r * 0.6),
          Paint()..color = Colors.white.withValues(alpha: 0.7));
      // 매듭
      canvas.drawPath(
          Path()
            ..moveTo(bottom.dx - 4, bottom.dy + 4)
            ..lineTo(bottom.dx + 4, bottom.dy + 4)
            ..lineTo(bottom.dx, bottom.dy - 1)
            ..close(),
          Paint()..color = cols[i]);
    }
  }

  @override
  bool shouldRepaint(covariant _BalloonPainter old) => true;
}
