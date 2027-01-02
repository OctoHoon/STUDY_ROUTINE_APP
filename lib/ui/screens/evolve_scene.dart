import '../../l10n/tr.dart';
import '../keep_words.dart';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../domain/species.dart';
import '../music.dart';
import '../sfx.dart';
import '../steady.dart';
import '../widgets/pet_sprite.dart';
import 'goal_achieved.dart';

/// 진화 장면: 어두워지고 → 펫이 빛나며 옛 모습과 새 모습이 점점 빠르게 번갈아 깜빡이고
/// → 하얗게 번쩍 → 새 모습이 빛살과 반짝이 속에 나타난다. 알이면 흔들리다 깨어난다.
Future<void> showEvolveScene(
  BuildContext context, {
  required Species species,
  required int from,
  required int to,
  required String name,
  String? note,
}) async {
  context = steadyContext(context);
  await Navigator.of(context).push(PageRouteBuilder(
    opaque: false,
    barrierDismissible: false,
    transitionDuration: const Duration(milliseconds: 350),
    pageBuilder: (_, _, _) => EvolveScene(species: species, from: from, to: to, name: name, note: note),
    transitionsBuilder: (_, a, _, child) => FadeTransition(opacity: a, child: child),
  ));
  // 마지막 단계까지 자라면 졸업식.
  if (to >= species.lastStage && context.mounted) {
    await showGraduation(context, species: species, stage: to, name: name);
  }
}

class EvolveScene extends StatefulWidget {
  const EvolveScene({
    super.key,
    required this.species,
    required this.from,
    required this.to,
    required this.name,
    this.note,
  });
  final Species species;
  final int from, to;
  final String name;
  final String? note;

  @override
  State<EvolveScene> createState() => _EvolveSceneState();
}

class _EvolveSceneState extends State<EvolveScene> with TickerProviderStateMixin {
  // 0~1.2초 예고, 1.2~4.8초 깜빡임, 4.8~5.3초 번쩍, 그 뒤 공개.
  static const _total = 5300;
  static const _tWarn = 1200, _tFlash = 4800;
  late final AnimationController _main =
      AnimationController(vsync: this, duration: const Duration(milliseconds: _total));
  late final AnimationController _loop =
      AnimationController(vsync: this, duration: const Duration(seconds: 6))..repeat();
  bool _rose = false, _revealed = false;

  bool get _hatch => widget.from == 0;
  // 새싹이는 알이 아니라 씨앗에서 싹이 튼다.
  bool get _seed => widget.species == Species.sprout;

  @override
  void initState() {
    super.initState();
    MusicPlayer.duck(true);
    _main.addListener(() {
      final ms = _main.value * _total;
      if (!_rose && ms >= _tWarn) {
        _rose = true;
        SfxPlayer.play(Sfx.rise);
      }
      if (!_revealed && ms >= _tFlash + 250) {
        _revealed = true;
        SfxPlayer.play(_hatch ? Sfx.hatch : Sfx.evolve);
      }
      setState(() {});
    });
    _main.forward();
  }

  @override
  void dispose() {
    MusicPlayer.duck(false);
    _main.dispose();
    _loop.dispose();
    super.dispose();
  }

  void _skip() {
    // value만 바꾸면 그 자리에서 멈춰 하얀 화면이 남는다(1-2 점검). 그 지점부터 이어서 재생한다.
    if (!_revealed) _main.forward(from: (_tFlash + 250) / _total);
  }

  @override
  Widget build(BuildContext context) {
    final ms = _main.value * _total;
    final s = widget.species;
    final size = MediaQuery.of(context).size;
    final petSize = math.min(size.width * 0.55, 240.0);
    final oldAsset = petStageAsset(s, widget.from), newAsset = petStageAsset(s, widget.to);

    // 깜빡임: 간격이 0.45초에서 0.05초까지 줄어든다.
    var showNew = false;
    double glow = 0; // 0이면 원래 색, 1이면 하얀 실루엣
    double shake = 0;
    // 새 모습은 공개 전까지 색으로는 절대 보이지 않는다: 옛 모습이 먼저 하얗게 다 변한 뒤에야
    // 하얀 실루엣끼리만 번갈아 깜빡인다.
    const glowMs = 700;
    if (ms >= _tWarn && ms < _tFlash) {
      glow = ((ms - _tWarn) / glowMs).clamp(0.0, 1.0);
      final flickStart = _tWarn + glowMs;
      final p = ms < flickStart ? 0.0 : (ms - flickStart) / (_tFlash - flickStart);
      final all = ms >= _tWarn ? (ms - _tWarn) / (_tFlash - _tWarn) : 0.0;
      if (_hatch) {
        // 알은 점점 세게 흔들리다가 마지막에만 깜빡인다.
        shake = math.sin(ms / 1000 * (8 + 30 * all)) * (0.05 + 0.25 * all);
        if (p > 0.7) showNew = ((ms / (60 + 140 * (1 - p))).floor()) % 2 == 1;
      } else if (ms >= flickStart) {
        showNew = _flipCount(p) % 2 == 1;
      }
    }
    final flash = ms < _tFlash
        ? 0.0
        : ms < _tFlash + 250
            ? (ms - _tFlash) / 250
            : (1 - (ms - _tFlash - 250) / 250).clamp(0.0, 1.0);
    final revealed = ms >= _tFlash + 250;
    final pulse = ms >= _tWarn && !revealed ? 1 + 0.06 * math.sin(ms / 1000 * 2 * math.pi * 3) : 1.0;
    final bg = Color.lerp(const Color(0x00141030), const Color(0xFA141030), (ms / 600).clamp(0.0, 1.0))!;

    final white = ColorFiltered(
      colorFilter: const ColorFilter.mode(Colors.white, BlendMode.srcIn),
      child: PixelImage(showNew ? newAsset : oldAsset, size: petSize),
    );
    // 새 모습은 나타나자마자 기뻐서 폴짝폴짝 뛴다.
    Widget pet = revealed
        ? PetMotion(species: s, stage: widget.to, size: petSize, loops: 4)
        : PixelImage(oldAsset, size: petSize);
    if (!revealed && glow >= 1) {
      pet = white; // 하얀 실루엣만
    } else if (!revealed && glow > 0) {
      pet = Stack(alignment: Alignment.center, children: [
        pet,
        Opacity(
          opacity: glow,
          child: ColorFiltered(
            colorFilter: const ColorFilter.mode(Colors.white, BlendMode.srcIn),
            child: PixelImage(showNew ? newAsset : oldAsset, size: petSize),
          ),
        ),
      ]);
    }
    if (revealed) {
      final pop = Curves.elasticOut.transform(((ms - _tFlash - 250) / 700).clamp(0.0, 1.0));
      pet = Transform.scale(scale: 0.6 + 0.4 * pop, child: pet);
    }

    final title = revealed
        // 한 번에 여러 단계를 건너뛰면(예: 새싹이 5시간 기록) 그림은 꽃인데 '싹을 틔웠어요'라 하던 것(12-24 점검).
        ? (_seed && widget.to == widget.species.lastStage
            ? tr('{p0|이} 꽃을 피웠어요!', {'p0': widget.name})
            : _hatch && widget.to > 1
                ? tr('{p0|이} 단숨에 {p1}단계까지 자랐어요!', {'p0': widget.name, 'p1': widget.to + 1})
                : _hatch
                    ? (_seed ? tr('{p0|이} 싹을 틔웠어요!', {'p0': widget.name}) : tr('알에서 {p0|이} 깨어났어요!', {'p0': widget.name}))
                    : tr('{p0|이} {p1}단계로 자랐어요!', {'p0': widget.name, 'p1': widget.to + 1}))
        : ms < _tWarn
            ? tr('어? {p0}의 모습이…!', {'p0': widget.name})
            : (_hatch ? (_seed ? tr('씨앗이 들썩들썩…!') : tr('알이 들썩들썩…!')) : tr('빛이 나고 있어요…!'));

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: _skip,
      child: Material(
        color: bg,
        child: Stack(children: [
          Positioned.fill(
            child: AnimatedBuilder(
              animation: _loop,
              builder: (_, _) => CustomPaint(
                painter: _RaysPainter(
                  t: _loop.value,
                  strength: revealed ? 1.0 : (ms >= _tWarn ? ((ms - _tWarn) / 2500).clamp(0.0, 0.7) : 0),
                  revealed: revealed,
                  seconds: ms / 1000,
                ),
              ),
            ),
          ),
          Center(
            child: SafeArea(child: SingleChildScrollView(clipBehavior: Clip.none, child: Column(mainAxisSize: MainAxisSize.min, children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: Text(title,
                    key: const Key('evolveTitle'),
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: revealed ? 22 : 18,
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      shadows: const [Shadow(blurRadius: 8, color: Color(0xAA000000))],
                    )),
              ),
              const SizedBox(height: 48), // 폴짝 뛸 때 뿔·귀가 글을 가리지 않게
              Transform.rotate(angle: shake, alignment: Alignment.bottomCenter, child: Transform.scale(scale: pulse, child: pet)),
              const SizedBox(height: 24),
              AnimatedOpacity(
                opacity: revealed ? 1 : 0,
                duration: const Duration(milliseconds: 500),
                child: Column(children: [
                  if (widget.note != null)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(32, 0, 32, 12),
                      child: Text(widget.note!,
                          textAlign: TextAlign.center, style: const TextStyle(color: Color(0xFFFFE9A8), fontSize: 14)),
                    ),
                  FilledButton(
                    key: const Key('evolveOk'),
                    style: FilledButton.styleFrom(backgroundColor: const Color(0xFFFFC533), foregroundColor: const Color(0xFF3A2A1A)),
                    onPressed: revealed ? () => Navigator.of(context).pop() : null,
                    child: Padding(padding: EdgeInsets.symmetric(horizontal: 18, vertical: 6), child: Text(tr('좋아요!'))),
                  ),
                ]),
              ),
            ]))),
          ),
          if (!revealed && ms > 600)
            Positioned(
              right: 16,
              bottom: 32,
              child: Text(tr('누르면 건너뛰기'), style: TextStyle(color: Colors.white38, fontSize: 12)),
            ),
          if (flash > 0) Positioned.fill(child: IgnorePointer(child: ColoredBox(color: Colors.white.withValues(alpha: flash)))),
        ]),
      ),
    );
  }

  /// 깜빡인 횟수: 간격이 처음 0.45초에서 끝에 0.05초로 줄도록, 시간에 따라 빈도를 키워 셈.
  int _flipCount(double p) {
    const d = (_tFlash - _tWarn - 700) / 1000; // 깜빡이는 2.9초
    // 빈도 f(p) = 1/(0.45 - 0.40p) 를 적분: -(1/0.40) ln(0.45-0.40p) + C
    // p(0~1)를 초로 바꿔 적분한 값 = 지금까지 깜빡인 횟수.
    return (d * (math.log(0.45) - math.log(0.45 - 0.40 * p)) / 0.40).floor();
  }
}

/// 뒤쪽에서 도는 빛살과 떠오르는 반짝이.
class _RaysPainter extends CustomPainter {
  _RaysPainter({required this.t, required this.strength, required this.revealed, required this.seconds});
  final double t, strength, seconds;
  final bool revealed;

  @override
  void paint(Canvas canvas, Size s) {
    if (strength <= 0) return;
    final c = Offset(s.width / 2, s.height / 2 + 10);
    final r = s.longestSide;
    final rays = 14;
    final rot = t * 2 * math.pi;
    final col = revealed ? const Color(0xFFFFE08A) : const Color(0xFFB9C8FF);
    final paint = Paint()..color = col.withValues(alpha: 0.18 * strength);
    for (var i = 0; i < rays; i++) {
      final a = rot + i * 2 * math.pi / rays;
      final path = Path()
        ..moveTo(c.dx, c.dy)
        ..lineTo(c.dx + r * math.cos(a - 0.09), c.dy + r * math.sin(a - 0.09))
        ..lineTo(c.dx + r * math.cos(a + 0.09), c.dy + r * math.sin(a + 0.09))
        ..close();
      canvas.drawPath(path, paint);
    }
    // 가운데 빛 번짐
    canvas.drawCircle(
        c,
        s.width * 0.42,
        Paint()
          ..shader = RadialGradient(colors: [
            col.withValues(alpha: 0.55 * strength),
            col.withValues(alpha: 0),
          ]).createShader(Rect.fromCircle(center: c, radius: s.width * 0.42)));
    // 반짝이: 정해진 씨앗으로 같은 자리에서 떠오른다.
    final rnd = math.Random(3);
    for (var i = 0; i < 36; i++) {
      final x = rnd.nextDouble() * s.width;
      final speed = 30 + rnd.nextDouble() * 60;
      final y = s.height - ((seconds * speed + rnd.nextDouble() * s.height) % (s.height + 40));
      final tw = 0.5 + 0.5 * math.sin(seconds * 6 + i);
      final sz = 2 + rnd.nextDouble() * 3;
      final p = Paint()..color = (revealed ? const Color(0xFFFFF3C4) : Colors.white).withValues(alpha: 0.8 * strength * tw);
      canvas.drawRect(Rect.fromCenter(center: Offset(x, y), width: sz, height: sz), p);
      if (sz > 4) {
        canvas.drawRect(Rect.fromCenter(center: Offset(x, y), width: sz * 3, height: 1.5), p);
        canvas.drawRect(Rect.fromCenter(center: Offset(x, y), width: 1.5, height: sz * 3), p);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _RaysPainter old) => true;
}
