import 'dart:async';

import 'package:flutter/material.dart';

import '../../domain/models.dart';
import '../../domain/species.dart';
import 'currency.dart';
import 'pet_sprite.dart';

/// 방 그림의 원래 크기(도트 픽셀).
const roomPixelWidth = 488.0;
const roomPixelHeight = 344.0;

/// 펫이 서는 자리(방 그림 좌표, 64px 상자의 왼쪽 위)와 그 자리에서 하는 동작.
class _Spot {
  const _Spot(this.x, this.y, this.anim, this.dir);
  final double x, y;
  final String? anim; // 어른 고양이 동작 이름. null이면 서 있기.
  final String dir;
}

const _idle = _Spot(190, 150, null, 'south');
const _bed = _Spot(282, 204, 'sleep', 'south');
const _spots = {
  TaskCategory.study: _Spot(160, 92, 'study', 'north'),
  TaskCategory.exercise: _Spot(250, 130, 'run', 'east'),
  TaskCategory.hobby: _Spot(150, 165, 'read', 'south'),
  TaskCategory.life: _Spot(150, 165, 'read', 'south'),
};

/// 화면 폭에 꽉 맞춘 아이소메트릭 방. 활동 중이면 펫이 그 가구로 걸어가 같은 동작을 한다.
/// [sleeping]이면(휴가·밤) 침대에서 잔다.
class RoomStage extends StatefulWidget {
  const RoomStage({
    super.key,
    required this.species,
    required this.stage,
    this.activity,
    this.sleeping = false,
    this.motto,
    this.onMottoTap,
    this.bubble,
  });

  final Species species;
  final int stage;
  final TaskCategory? activity;
  final bool sleeping;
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
  String _walkDir = 'walk_east';

  _Spot _spotFor(TaskCategory? a, bool sleeping) =>
      a != null ? _spots[a]! : (sleeping ? _bed : _idle);
  _Spot get _target => _spotFor(widget.activity, widget.sleeping);

  @override
  void initState() {
    super.initState();
    _frames = Timer.periodic(const Duration(milliseconds: 120), (_) {
      if (mounted) setState(() => _frame++);
    });
  }

  @override
  void didUpdateWidget(RoomStage old) {
    super.didUpdateWidget(old);
    final from = _spotFor(old.activity, old.sleeping);
    if (from != _target) {
      _walkDir = _target.y > from.y ? 'walk_south' : 'walk_east';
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

  /// 서 있을 때는 가끔(약 8초마다) 기지개를 켠다.
  String _rigAsset(_Spot t) {
    if (_moving) return petAnimFrame(_walkDir, _frame);
    if (t.anim != null) {
      final slow = t.anim == 'sleep' ? _frame ~/ 2 : _frame;
      return petAnimFrame(t.anim!, slow);
    }
    final cycle = _frame % 66;
    if (cycle < rigAnimFrames['rest']!) return petAnimFrame('rest', cycle);
    return petFacingAsset(widget.species, widget.stage, t.dir);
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
      final boxPx = rig ? rigBox : stageBox;
      final asset = rig ? _rigAsset(t) : petStageAsset(s, st);
      // 단계 그림만 있는 펫은 통통 튀는 느낌을 준다. 자는 중이면 가만히 있는다.
      final bob = rig || t.anim == 'sleep' ? 0.0 : ((_frame ~/ 4) % 2 == 0 ? 0.0 : -2.0);
      final petSize = boxPx * scale;
      final offset = (boxPx - stageBox) / 2 * scale;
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
            top: 20 + t.y * scale - offset + bob * scale,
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
              left: (t.x * scale + stageBox * scale * 0.3).clamp(4, box.maxWidth - 190),
              top: 20 + t.y * scale - 26,
              child: _Bubble(text: t.anim == 'sleep' ? 'Zzz…' : widget.bubble!),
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
