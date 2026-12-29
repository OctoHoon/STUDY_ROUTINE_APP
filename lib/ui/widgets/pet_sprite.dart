import 'dart:async';

import 'package:flutter/material.dart';

import '../../domain/species.dart';
import 'pet_rigs.dart';

/// 단계별 펫 도트 그림 경로. stage는 0(알)~4(어른).
String petStageAsset(Species s, int stage) =>
    'assets/pets/${s.name}/stage${stage.clamp(0, s.lastStage) + 1}.png';

/// 동작 그림은 96px 상자에 발이 아래에서 8px 위(88px)에 오도록 맞춰 두었다(단계 그림은 64px).
const rigBox = 96.0;
const stageBox = 64.0;
const rigFeet = 88.0;

String _rigDir(Species s, int stage) => 'assets/pets/${s.name}/s${stage + 1}';
Map<String, int>? _rig(Species s, int stage) => petRigs['${s.name}${stage + 1}'];

/// 방향별 그림과 동작이 있는 종·단계인지.
bool hasRigFor(Species s, int stage) => _rig(s, stage) != null;

bool hasAnim(Species s, int stage, String anim) => _rig(s, stage)?.containsKey(anim) ?? false;

int animFrames(Species s, int stage, String anim) => _rig(s, stage)?[anim] ?? 1;

String petFacingAsset(Species s, int stage, String dir) =>
    hasRigFor(s, stage) ? '${_rigDir(s, stage)}/$dir.png' : petStageAsset(s, stage);

String petAnimFrame(Species s, int stage, String anim, int i) {
  final n = animFrames(s, stage, anim);
  // 잠 그림이 두 장(들숨·날숨)이면 천천히 번갈아 보인다.
  if (anim == 'sleep' && n == 2) return '${_rigDir(s, stage)}/${anim}_00${(i ~/ 5) % 2}.png';
  // 잠 동작은 앞쪽 프레임이 눈 뜬 채 잠드는 장면이라, 눈 감은 뒤쪽 절반만 되풀이한다.
  final h = anim == 'sleep' && n >= 4 ? n ~/ 2 : 0;
  final k = h + i % (n - h);
  return '${_rigDir(s, stage)}/${anim}_${k.toString().padLeft(3, '0')}.png';
}

String? _warmed;

/// 집에서 쓰는 동작 그림을 자주 쓰는 것부터 차례로 불러 둔다(처음 하는 동작에서 펫이 잠깐 안 보이거나 끊기지 않게).
Future<void> warmPetFrames(BuildContext context, Species s, int stage) async {
  final key = '${s.name}$stage', rig = _rig(s, stage);
  if (_warmed == key || rig == null) return;
  _warmed = key;
  const first = ['wobble', 'rest', 'walk_south', 'walk_east', 'walk_north', 'cheer'];
  final anims = [...first.where(rig.containsKey), ...rig.keys.where((a) => !first.contains(a))];
  for (final a in anims) {
    if (_warmed != key || !context.mounted) return;
    await Future.wait([
      for (var i = 0; i < rig[a]!; i++)
        precacheImage(AssetImage('${_rigDir(s, stage)}/${a}_${i.toString().padLeft(3, '0')}.png'), context, onError: (_, _) {}),
    ]);
  }
}

/// 도트를 흐리지 않게 그리는 그림.
class PixelImage extends StatelessWidget {
  const PixelImage(this.asset, {super.key, required this.size});
  final String asset;
  final double size;

  @override
  Widget build(BuildContext context) => Image.asset(
        asset,
        width: size,
        height: size,
        fit: BoxFit.contain,
        filterQuality: FilterQuality.none,
        gaplessPlayback: true,
        // 이름이 늘 옆에 글로 있는 꾸밈 그림이라 화면 읽어 주기에선 건너뛴다.
        excludeFromSemantics: true,
      );
}

/// 단계 그림 하나를 보여 주는 펫(진화 축하, 첫 화면 등).
class PetSprite extends StatelessWidget {
  const PetSprite({super.key, required this.species, required this.stage, required this.size});
  final Species species;
  final int stage;
  final double size;

  @override
  Widget build(BuildContext context) => PixelImage(petStageAsset(species, stage), size: size);
}

/// 한 자리에서 동작을 몇 번 하고 멈추는 펫(보상·진화·도감). 동작 그림이 없는 단계는 가만히 서 있는다.
/// 단계 그림([PetSprite])과 같은 크기의 상자에 발을 맞춰 그린다.
class PetMotion extends StatefulWidget {
  const PetMotion({super.key, required this.species, required this.stage, required this.size, this.anim = 'cheer', this.loops = 3});
  final Species species;
  final int stage;
  final double size;
  final String anim;
  final int loops;

  @override
  State<PetMotion> createState() => _PetMotionState();
}

class _PetMotionState extends State<PetMotion> {
  Timer? _t;
  int _i = 0;

  /// 알은 흔들리기, 그 밖에는 고른 동작(없으면 쉬는 동작).
  String? get _anim => [if (widget.stage == 0) 'wobble', widget.anim, 'rest'].where((a) => hasAnim(widget.species, widget.stage, a)).firstOrNull;

  @override
  void initState() {
    super.initState();
    _start();
  }

  @override
  void didUpdateWidget(PetMotion old) {
    super.didUpdateWidget(old);
    if (old.species != widget.species || old.stage != widget.stage || old.anim != widget.anim) _start();
  }

  void _start() {
    _t?.cancel();
    _i = 0;
    final a = _anim;
    if (a == null) return;
    final end = animFrames(widget.species, widget.stage, a) * widget.loops;
    _t = Timer.periodic(const Duration(milliseconds: 120), (t) {
      if (!mounted) return;
      setState(() => _i++);
      if (_i >= end) t.cancel();
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final a = _anim;
    if (a == null) return;
    // 웹에서 첫 바퀴가 끊기지 않게 미리 불러 둔다.
    for (var i = 0; i < animFrames(widget.species, widget.stage, a); i++) {
      precacheImage(AssetImage(petAnimFrame(widget.species, widget.stage, a, i)), context);
    }
  }

  @override
  void dispose() {
    _t?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final a = _anim;
    if (a == null) return PetSprite(species: widget.species, stage: widget.stage, size: widget.size);
    // 동작 그림은 상자(96) 안에 몸이 작게 들어 있어 그만큼 키우고 발(88)을 상자 바닥 가까이에 맞춘다.
    final box = widget.size * rigBox / stageBox * 1.04;
    return SizedBox(
      width: widget.size,
      height: widget.size,
      child: Stack(clipBehavior: Clip.none, children: [
        Positioned(
          left: (widget.size - box) / 2,
          top: widget.size * 0.96 - box * rigFeet / rigBox,
          child: PixelImage(petAnimFrame(widget.species, widget.stage, a, _i), size: box),
        ),
      ]),
    );
  }
}
