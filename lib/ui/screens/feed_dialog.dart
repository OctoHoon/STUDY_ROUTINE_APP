import '../../l10n/tr.dart';
import 'dart:async';

import 'package:flutter/material.dart';

import '../../data/app_controller.dart';
import '../../domain/branch.dart';
import '../../domain/species.dart';
import '../sfx.dart';
import 'evolve_scene.dart';
import '../widgets/currency.dart';
import '../widgets/pet_sprite.dart';
import '../keep_words.dart';

/// 간식 먹는 연출: 펫 앞의 간식이 세 입에 걸쳐 줄어들고 사라진 뒤 햇살을 보여 준다.
/// 다 먹고 자랐으면 창을 닫은 뒤 진화 장면을 보여 준다.
Future<void> showFeedDialog(BuildContext context, AppController c, FeedResult r) async {
  // 먹는 동작 그림을 미리 불러 둔다(웹에서 첫 장면에 펫이 늦게 뜨지 않게).
  final s = c.state.species!, st = r.stageBefore;
  await Future.wait([
    precacheImage(AssetImage(r.snack.asset), context),
    for (final a in const ['eat', 'cheer', 'rest'])
      if (hasAnim(s, st, a))
        for (var i = 0; i < animFrames(s, st, a); i++) precacheImage(AssetImage(petAnimFrame(s, st, a, i)), context),
    if (!hasRigFor(s, st)) precacheImage(AssetImage(petStageAsset(s, st)), context),
  ]).timeout(const Duration(seconds: 2), onTimeout: () => const []);
  if (!context.mounted) return;
  await showDialog(
    context: context,
    barrierDismissible: false,
    builder: (_) => _FeedDialog(c: c, r: r),
  );
  if (r.evolved && context.mounted) {
    final sp = c.state.species!;
    await showEvolveScene(context,
        species: sp,
        from: r.stageBefore,
        to: r.stageAfter,
        name: c.state.petName ?? sp.defaultPetName,
        note: r.newBranch == null ? null : tr('그동안의 기록을 닮아 "{p0}" 갈래로 자라기 시작했어요!', {'p0': r.newBranch!.branchLabel}));
  }
}

class _FeedDialog extends StatefulWidget {
  const _FeedDialog({required this.c, required this.r});
  final AppController c;
  final FeedResult r;

  @override
  State<_FeedDialog> createState() => _FeedDialogState();
}

class _FeedDialogState extends State<_FeedDialog> {
  Timer? _t;
  int _tick = 0; // 130ms 단위
  static const _biteEvery = 5; // 약 0.65초마다 한 입

  int get _bites => (_tick ~/ _biteEvery).clamp(0, 3);
  bool get _done => _tick >= _biteEvery * 3 + 3;

  @override
  void initState() {
    super.initState();
    _t = Timer.periodic(const Duration(milliseconds: 130), (_) {
      if (!mounted) return;
      setState(() => _tick++);
      if (_tick == _biteEvery) SfxPlayer.play(Sfx.eat);
      if (_tick == _biteEvery * 3 + 3) {
        SfxPlayer.play(widget.r.evolved ? Sfx.rise : Sfx.seed);
      }
    });
  }

  @override
  void dispose() {
    _t?.cancel();
    super.dispose();
  }

  String _petFrame(Species s, int st) {
    final hop = (_tick ~/ 2) % 2 == 0;
    final after = _tick - _biteEvery * 3 - 3;
    if (_done && hasAnim(s, st, 'cheer')) return petAnimFrame(s, st, 'cheer', after);
    if (_done && hasAnim(s, st, 'rest')) return petAnimFrame(s, st, 'rest', after);
    if (!_done && hasAnim(s, st, 'eat')) return petAnimFrame(s, st, 'eat', _tick);
    if (hasRigFor(s, st)) return petFacingAsset(s, st, hop ? 'south' : 'south');
    return petStageAsset(s, st);
  }

  @override
  Widget build(BuildContext context) {
    final r = widget.r;
    final s = widget.c.state.species!;
    final st = r.stageBefore; // 자란 모습은 진화 장면에서 공개
    final left = 1 - _bites / 3;
    final chew = !_done && (_tick % _biteEvery) < 2 && _tick >= _biteEvery;
    return AlertDialog(
      key: const Key('feedDialog'),
      title: Text(_done
          ? (r.evolved ? tr('어? 몸이 근질근질…!') : tr('잘 먹었어요!'))
          : tr('{p0} 냠냠…', {'p0': r.snack.name})),
      content: Column(mainAxisSize: MainAxisSize.min, children: [
        SizedBox(
          width: 200,
          height: 170,
          child: Stack(alignment: Alignment.bottomCenter, children: [
            Positioned(
              bottom: chew ? 4 : 0,
              child: PixelImage(_petFrame(s, st), size: 150),
            ),
            if (left > 0)
              Positioned(
                bottom: 10,
                right: 18,
                child: AnimatedScale(
                  scale: left,
                  duration: const Duration(milliseconds: 180),
                  child: PixelImage(r.snack.asset, size: 56),
                ),
              ),
            if (chew)
              Positioned(
                top: 6,
                right: 10,
                child: Text(tr('냠!'), style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Color(0xFFE0703A))),
              ),
          ]),
        ),
        const SizedBox(height: 8),
        AnimatedOpacity(
          opacity: _done ? 1 : 0,
          duration: const Duration(milliseconds: 250),
          child: Column(children: [
            if (!widget.c.grownUp) CurrencyChip(icon: sunIcon, value: r.snack.sunshine, label: tr('받은 햇살')),
            if (r.newBranch != null) ...[
              const SizedBox(height: 6),
              Text(keepWords(tr('"{p0}" 갈래로 자라기 시작했어요!', {'p0': r.newBranch!.branchLabel})), textAlign: TextAlign.center),
            ],
            const SizedBox(height: 4),
            Text(r.snack.free ? tr('무료 간식은 내일 또 받을 수 있어요') : tr('오늘 간식 {p0}번 남았어요', {'p0': widget.c.snacksLeftToday}),
                style: const TextStyle(fontSize: 12, color: Color(0xFF8A7A6A))),
          ]),
        ),
      ]),
      actions: [
        FilledButton(
          key: const Key('feedOk'),
          onPressed: _done ? () => Navigator.pop(context) : null,
          child: Text(tr('좋아요')),
        ),
      ],
    );
  }
}
