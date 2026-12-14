import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'pet_sprite.dart';

/// 도장 인주색.
const stampInk = Color(0xFFD9534F);

/// 빨간 인주로 찍은 펫 얼굴 도장.
class PetStamp extends StatelessWidget {
  const PetStamp({super.key, required this.asset, required this.turn, this.size = 36});
  final String asset;
  final double turn;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Transform.rotate(
      angle: turn * math.pi,
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: stampInk.withValues(alpha: 0.08),
          border: Border.all(color: stampInk.withValues(alpha: 0.75), width: size / 18),
        ),
        alignment: Alignment.center,
        child: PixelImage(asset, size: size * 0.83),
      ),
    );
  }
}
