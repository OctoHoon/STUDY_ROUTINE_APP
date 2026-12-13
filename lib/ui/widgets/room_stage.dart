import 'dart:async';

import 'package:flutter/material.dart';

import '../../domain/models.dart';
import '../../domain/species.dart';
import 'currency.dart';
import 'pet_sprite.dart';

/// 방 그림의 원래 크기(도트 픽셀).
const roomPixelWidth = 488.0;
const roomPixelHeight = 344.0;

/// 펫이 서는 자리(방 그림 좌표, 64px 상자의 왼쪽 위)와 바라보는 방향.
class _Spot {
  const _Spot(this.x, this.y, this.dir);
  final double x, y;
  final String dir;
}

const _idle = _Spot(190, 150, 'south');
const _spots = {
  TaskCategory.study: _Spot(160, 92, 'north'),
  TaskCategory.exercise: _Spot(250, 78, 'east'),
  TaskCategory.hobby: _Spot(150, 165, 'south'),
  TaskCategory.life: _Spot(300, 175, 'south'),
};

/// 화면 폭에 꽉 맞춘 아이소메트릭 방. 활동 중이면 펫이 그 가구로 걸어간다.
class RoomStage extends StatefulWidget {
  const RoomStage({
    super.key,
    required this.species,
    required this.stage,
    this.activity,
    this.motto,
    this.onMottoTap,
    this.bubble,
  });

  final Species species;
  final int stage;
  final TaskCategory? activity;
  final String? motto;
  final VoidCallback? onMottoTap;
  final String? bubble;

  @override
  State<RoomStage> createState() => _RoomStageState();
}

class _RoomStageState extends State<RoomStage> {
  static const _walk = Duration(milliseconds: 1400);
  Timer? _frames;
  Timer? _arrive;
  int _frame = 0;
  bool _moving = false;
  String _walkDir = 'east';

  _Spot get _target => widget.activity == null ? _idle : _spots[widget.activity]!;

  @override
  void initState() {
    super.initState();
    _frames = Timer.periodic(const Duration(milliseconds: 110), (_) {
      if (mounted) setState(() => _frame++);
    });
  }

  @override
  void didUpdateWidget(RoomStage old) {
    super.didUpdateWidget(old);
    if (old.activity != widget.activity) {
      final from = old.activity == null ? _idle : _spots[old.activity]!;
      _walkDir = _target.y > from.y ? 'south' : 'east';
      _moving = true;
      _arrive?.cancel();
      _arrive = Timer(_walk, () {
        if (mounted) setState(() => _moving = false);
      });
    }
  }

  @override
  void dispose() {
    _frames?.cancel();
    _arrive?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, box) {
      final scale = box.maxWidth / roomPixelWidth;
      final h = roomPixelHeight * scale;
      final t = _target;
      final s = widget.species;
      final st = widget.stage;
      final rig = hasRigFor(s, st);
      // 걷기 프레임은 84px 상자, 서 있는 그림은 64px 상자라서 크기를 맞춘다.
      final walking = rig && _moving;
      final boxPx = walking ? 84.0 : 64.0;
      final asset = walking ? petWalkFrame(_walkDir, _frame) : petFacingAsset(s, st, t.dir);
      // 단계 그림만 있는 펫은 통통 튀는 느낌을 준다.
      final bob = rig ? 0.0 : ((_frame ~/ 4) % 2 == 0 ? 0.0 : -2.0);
      final petSize = boxPx * scale;
      final offset = (boxPx - 64) / 2 * scale;
      return SizedBox(
        height: h + 24,
        child: Stack(clipBehavior: Clip.none, children: [
          Positioned.fill(
            child: const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0xFFBFE3F2), Color(0xFFE9F4F0)],
                ),
              ),
            ),
          ),
          Positioned(
            left: 0,
            top: 20,
            width: box.maxWidth,
            height: h,
            child: Image.asset('assets/rooms/cozy_study.png',
                fit: BoxFit.fill, filterQuality: FilterQuality.none),
          ),
          AnimatedPositioned(
            duration: _walk,
            curve: Curves.easeInOut,
            left: t.x * scale - offset,
            top: 20 + t.y * scale - offset * 2 + bob * scale,
            child: PixelImage(asset, size: petSize),
          ),
          if (widget.motto != null)
            Positioned(
              top: 6,
              left: 0,
              right: 0,
              child: Center(child: _Motto(text: widget.motto!, onTap: widget.onMottoTap)),
            ),
          if (widget.bubble != null)
            AnimatedPositioned(
              duration: _walk,
              curve: Curves.easeInOut,
              left: (t.x * scale + petSize * 0.3).clamp(4, box.maxWidth - 190),
              top: 20 + t.y * scale - 26,
              child: _Bubble(text: widget.bubble!),
            ),
        ]),
      );
    });
  }
}

class _Motto extends StatelessWidget {
  const _Motto({required this.text, this.onTap});
  final String text;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    const wood = Color(0xFF7A4A22);
    return GestureDetector(
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(maxWidth: 260),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 3),
        decoration: BoxDecoration(
          color: const Color(0xFFFFFDF5),
          border: Border.all(color: wood, width: 2),
          borderRadius: BorderRadius.circular(6),
          boxShadow: const [BoxShadow(offset: Offset(0, 2), color: wood)],
        ),
        child: Text('가훈 · $text',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 12, color: Color(0xFF5A3412))),
      ),
    );
  }
}

class _Bubble extends StatelessWidget {
  const _Bubble({required this.text});
  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(maxWidth: 186),
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: inkColor, width: 2),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(text,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 12, color: inkColor)),
    );
  }
}
