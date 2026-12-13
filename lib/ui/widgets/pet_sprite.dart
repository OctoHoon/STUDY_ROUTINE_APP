import 'package:flutter/material.dart';

import '../../domain/species.dart';

/// 단계별 펫 도트 그림 경로. stage는 0(알)~4(어른).
String petStageAsset(Species s, int stage) =>
    'assets/pets/${s.name}/stage${stage.clamp(0, Species.adultStage) + 1}.png';

/// 방향별 그림과 걷기 동작은 지금 어른 고양이만 있다.
bool hasRigFor(Species s, int stage) => s == Species.cat && stage >= Species.adultStage;

/// 동작 그림은 96px 상자 가운데에 맞춰 두었다(단계 그림은 64px).
const rigBox = 96.0;
const stageBox = 64.0;

/// 어른 고양이 동작별 프레임 수.
const rigAnimFrames = {
  'walk_south': 9,
  'walk_east': 9,
  'study': 9,
  'run': 9,
  'rest': 9,
  'read': 5,
  'sleep': 9,
};

String petFacingAsset(Species s, int stage, String dir) =>
    hasRigFor(s, stage) ? 'assets/pets/cat/adult/$dir.png' : petStageAsset(s, stage);

String petAnimFrame(String anim, int i) =>
    'assets/pets/cat/adult/${anim}_${(i % rigAnimFrames[anim]!).toString().padLeft(3, '0')}.png';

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
