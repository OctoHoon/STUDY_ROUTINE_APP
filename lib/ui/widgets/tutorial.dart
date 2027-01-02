import '../../l10n/tr.dart';
import 'package:flutter/material.dart';

import '../../domain/species.dart';
import '../sfx.dart';
import '../keep_words.dart';
import 'currency.dart';
import 'pet_sprite.dart';

/// 첫 실행 안내에서 비춰 줄 자리들.
class TutorialKeys {
  static final room = GlobalKey(debugLabel: 'tut-room');
  static final clock = GlobalKey(debugLabel: 'tut-clock');
  static final tasks = GlobalKey(debugLabel: 'tut-tasks');
  static final close = GlobalKey(debugLabel: 'tut-close');
  static final nav = GlobalKey(debugLabel: 'tut-nav');
}

class TutorialStep {
  const TutorialStep(this.text, {this.target, this.navSlot});
  final String text;
  final GlobalKey? target;

  /// 아래 탭 막대에서 몇 번째 칸을 비출지(0부터). target 은 nav.
  final int? navSlot;
}

/// 받침 있는 이름이면 '이야', 없으면 '야'.
String withYa(String name) {
  if (name.isEmpty) return tr('새싹이야');
  final c = name.codeUnitAt(name.length - 1);
  if (c < 0xAC00 || c > 0xD7A3) return tr('{p0}야', {'p0': name});
  return (c - 0xAC00) % 28 == 0 ? tr('{p0}야', {'p0': name}) : tr('{p0}이야', {'p0': name});
}

/// 처음 알아야 할 것 넷만: 누구인지, 할 일과 보상, 시계와 마감, 상점(12-30 사용자 결정으로 8장에서 줄임).
/// 기록 고치기·달력·새 알은 그 화면에 가면 저절로 보인다.
List<TutorialStep> tutorialSteps(String petName) => [
      TutorialStep(tr('안녕! 나는 {p0}.\n오늘부터 이 집에서 너랑 같이 자랄 거야.', {'p0': withYa(petName.trim())}), target: TutorialKeys.room),
      TutorialStep(tr('할 일을 누르면 시간 기록이 시작돼.\n5분 넘게 하면 씨앗과 햇살을 받고, 햇살이 모이면 내가 쑥쑥 자라!'), target: TutorialKeys.tasks),
      TutorialStep(tr('기록한 시간은 하루 시계에 색칠돼.\n하루가 끝나면 \'하루 마감\'을 눌러 도장을 쾅 찍어 줘!'), target: TutorialKeys.clock),
      TutorialStep(tr('씨앗으로 가구와 간식을 살 수 있어.\n그럼 이제 시작해 볼까? 천천히 해도 괜찮아!'), target: TutorialKeys.nav, navSlot: 1),
    ];

/// 화면을 어둡게 덮고 한 곳만 비추며 새싹이가 차례로 설명한다.
class TutorialOverlay extends StatefulWidget {
  TutorialOverlay(
      {super.key, required this.steps, required this.onDone, this.navCount = 4, this.speaker = '새싹이', this.speakerAsset, this.delay = Duration.zero});
  final List<TutorialStep> steps;

  /// 말하는 펫 이름.
  final String speaker;

  /// 말하는 펫 그림(없으면 새싹이). 나중에 다시 볼 땐 그때 키우는 펫이 말한다.
  final String? speakerAsset;

  /// 펫이 집에 걸어 들어오는 장면을 먼저 보여 주고 안내를 띄운다.
  final Duration delay;
  final VoidCallback onDone;
  final int navCount;

  @override
  State<TutorialOverlay> createState() => _TutorialOverlayState();
}

class _TutorialOverlayState extends State<TutorialOverlay> with WidgetsBindingObserver {
  final _self = GlobalKey();
  int _i = 0;
  Rect? _hole;
  late bool _ready = widget.delay == Duration.zero;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    if (_ready) {
      _focus();
    } else {
      Future.delayed(widget.delay, () {
        if (!mounted) return;
        setState(() => _ready = true);
        _focus();
      });
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  /// 화면을 돌리거나 크기가 바뀌면 비추는 자리도 다시 잰다.
  @override
  void didChangeMetrics() {
    if (_ready) WidgetsBinding.instance.addPostFrameCallback((_) => _focus());
  }

  Future<void> _focus() async {
    if (!mounted) return;
    final step = widget.steps[_i];
    final ctx = step.target?.currentContext;
    if (ctx != null && step.navSlot == null) {
      await Scrollable.ensureVisible(ctx,
          alignment: 0.4, duration: const Duration(milliseconds: 300), curve: Curves.easeOut);
    }
    WidgetsBinding.instance.addPostFrameCallback((_) => _measure());
  }

  void _measure() {
    if (!mounted) return;
    final step = widget.steps[_i];
    final tbox = step.target?.currentContext?.findRenderObject() as RenderBox?;
    final mine = _self.currentContext?.findRenderObject() as RenderBox?;
    Rect? r;
    if (tbox != null && mine != null && tbox.attached) {
      final o = mine.globalToLocal(tbox.localToGlobal(Offset.zero));
      r = o & tbox.size;
      if (step.navSlot != null) {
        final w = r.width / widget.navCount;
        r = Rect.fromLTWH(r.left + w * step.navSlot!, r.top, w, r.height);
      }
      r = r.inflate(4);
    }
    setState(() => _hole = r);
  }

  void _next() {
    SfxPlayer.play(Sfx.tap);
    if (_i >= widget.steps.length - 1) return widget.onDone();
    setState(() {
      _i++;
      _hole = null;
    });
    _focus();
  }

  @override
  Widget build(BuildContext context) {
    // 기다리는 동안은 화면을 막지 않는다(걸어 들어오는 장면).
    if (!_ready) return const IgnorePointer(child: SizedBox.expand());
    final step = widget.steps[_i];
    final last = _i == widget.steps.length - 1;
    final hole = _hole;
    return LayoutBuilder(builder: (context, box) {
      final cardAtTop = hole != null && hole.center.dy > box.maxHeight * 0.55;
      return GestureDetector(
        key: _self,
        behavior: HitTestBehavior.opaque,
        onTap: _next,
        child: Stack(children: [
          Positioned.fill(child: CustomPaint(painter: _ScrimPainter(hole))),
          Positioned(
            left: 14,
            right: 14,
            top: cardAtTop ? 24 : null,
            bottom: cardAtTop ? null : 24 + (hole == null ? box.maxHeight * 0.3 : 0),
            // 작은 폰에서 큰 글씨면 안내 카드가 비추는 자리를 덮어서, 키우는 정도를 줄인다.
            child: MediaQuery.withClampedTextScaling(maxScaleFactor: box.maxHeight < 700 ? 1.4 : 2, child: _Card(
              key: const Key('tutorialCard'),
              text: step.text,
              speaker: widget.speaker,
              asset: widget.speakerAsset ?? petStageAsset(Species.sprout, 1),
              index: _i,
              count: widget.steps.length,
              last: last,
              onNext: _next,
              onSkip: last ? null : widget.onDone,
            )),
          ),
        ]),
      );
    });
  }
}

class _ScrimPainter extends CustomPainter {
  _ScrimPainter(this.hole);
  final Rect? hole;

  @override
  void paint(Canvas canvas, Size size) {
    final all = Path()..addRect(Offset.zero & size);
    final h = hole;
    if (h == null) {
      canvas.drawPath(all, Paint()..color = const Color(0xB0000000));
      return;
    }
    final rr = RRect.fromRectAndRadius(h, const Radius.circular(14));
    final p = Path.combine(PathOperation.difference, all, Path()..addRRect(rr));
    canvas.drawPath(p, Paint()..color = const Color(0xB0000000));
    canvas.drawRRect(
        rr,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3
          ..color = const Color(0xFFFFD24A));
  }

  @override
  bool shouldRepaint(_ScrimPainter old) => old.hole != hole;
}

class _Card extends StatelessWidget {
  const _Card({
    super.key,
    required this.text,
    required this.speaker,
    required this.asset,
    required this.index,
    required this.count,
    required this.last,
    required this.onNext,
    this.onSkip,
  });
  final String text, speaker, asset;
  final int index, count;
  final bool last;
  final VoidCallback onNext;
  final VoidCallback? onSkip;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
      decoration: BoxDecoration(
        color: const Color(0xFFFFFBF2),
        border: Border.all(color: inkColor, width: 2),
        borderRadius: BorderRadius.circular(16),
        boxShadow: const [BoxShadow(color: Color(0x55000000), offset: Offset(0, 4))],
      ),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          PixelImage(asset, size: 64),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(tr(speaker), style: TextStyle(fontSize: 13, color: Color(0xFF6E9B3A), fontWeight: FontWeight.bold)),
              const SizedBox(height: 2),
              Text(keepWords(text), style: const TextStyle(fontSize: 15, height: 1.4, color: inkColor)),
            ]),
          ),
        ]),
        const SizedBox(height: 6),
        Row(children: [
          for (var k = 0; k < count; k++)
            Container(
              width: k == index ? 14 : 6,
              height: 6,
              margin: const EdgeInsets.only(right: 4),
              decoration: BoxDecoration(
                color: k <= index ? const Color(0xFFFFD24A) : const Color(0xFFE6DCCB),
                border: Border.all(color: inkColor, width: 1),
                borderRadius: BorderRadius.circular(3),
              ),
            ),
          const Spacer(),
          if (onSkip != null)
            TextButton(
              key: const Key('tutorialSkip'),
              onPressed: onSkip,
              child: Text(tr('건너뛰기'), style: TextStyle(color: Color(0xFF6F6152))),
            ),
          const SizedBox(width: 4),
          FilledButton(
            key: const Key('tutorialNext'),
            onPressed: onNext,
            child: Text(last ? tr('시작!') : tr('다음')),
          ),
        ]),
      ]),
    );
  }
}
