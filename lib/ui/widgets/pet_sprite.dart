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
