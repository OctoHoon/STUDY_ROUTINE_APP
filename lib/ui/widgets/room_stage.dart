import '../../l10n/tr.dart';
import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import '../../domain/furniture.dart';
import '../../domain/models.dart';
import '../../domain/species.dart';
import '../sfx.dart';
import 'currency.dart';
import 'furniture_sizes.dart';
import 'pet_sprite.dart';
import 'sky.dart';
import '../../domain/chatter.dart';
import 'wall_piece.dart';
import '../../domain/wall.dart';

/// 단계 그림 상자에서 발이 닿는 높이(상자 위에서부터, 도트 픽셀).
const _stageFeet = 60.0;

/// 이불 속에서 잘 때 펫 머리가 오는 곳(침대 그림 좌표, 돌리지 않은 모습 기준).
/// 침대 그림에서 이 높이 아래쪽 이불을 [<id>_cover.png]로 잘라 펫 위에 한 번 더 그린다.
const bedHeadAnchors = <String, Offset>{
  'bed_quilt': Offset(74, 46),
  'bed_cloud': Offset(66, 44),
  'bed_basket': Offset(48, 56),
  'bed_canopy': Offset(68, 80),
  'bed_farm': Offset(70, 54),
  'bed_wizard': Offset(72, 55),
  'bed_luxury': Offset(48, 96),
  'bed_beach': Offset(72, 44),
  'bed_clam': Offset(66, 58),
  'bed_wings': Offset(70, 52),
  'bed_log': Offset(78, 36),
};

/// 잘 때 발 위치를 머리 기준점보다 얼마나 아래에 둘지(도트 픽셀). 몸이 이불에 가려진다.
const _sleepSink = 0.0;

/// 자는 그림에서 머리가 상자 가운데보다 옆으로 치우친 정도(도트 픽셀).
const _sleepHeadShift = 10.0;

/// 칸 위치에서 펫이 하는 동작.
class _Spot {
  const _Spot(this.pos, this.anim, this.dir, {this.onTop = false, this.mirror = false, this.cover});
  final Offset pos; // 발 위치(방 그림 좌표)
  final String? anim; // 어른 고양이 동작 이름. null이면 서 있기.
  final String dir;
  final bool onTop; // 가구 위(침대·러닝머신)라 가구보다 앞에 그린다.

  /// 동작 그림을 좌우로 뒤집을지(가구 방향에 맞춤).
  final bool mirror;

  /// 이불 속에서 잘 때 펫 위에 덮을 침대(이불 겹을 그린다).
  final Placement? cover;

  @override
  bool operator ==(Object o) => o is _Spot && o.pos == pos && o.anim == anim;
  @override
  int get hashCode => Object.hash(pos, anim);
}

/// 방 그림 좌표 → 칸. 바닥 밖이면 null.
(int, int)? cellAt(Offset p) {
  final a = (p.dx - 224) / 32; // c - r
  final b = (p.dy - 160) / 16 + 2; // c + r
  final c = ((a + b) / 2).round();
  final r = ((b - a) / 2).round();
  if (c < 0 || r < 0 || c >= roomCols || r >= roomRows) return null;
  return (c, r);
}

/// 놓을 자리를 미리 보여 주는 표시.
class PlacementPreview {
  const PlacementPreview(this.placement, this.ok);
  final Placement placement;
  final bool ok;
}

/// 화면 폭에 꽉 맞춘 아이소메트릭 방. 놓인 가구를 그리고, 활동 중이면 펫이 그 가구로 걸어가
/// 같은 동작을 한다. [sleeping]이면(휴가·밤) 침대에서 잔다.
/// 꾸미기 중에는 [onCellTap]으로 칸을 누를 수 있고 [preview]·[selected]를 보여 준다.
class RoomStage extends StatefulWidget {
  const RoomStage({
    super.key,
    required this.species,
    required this.stage,
    required this.placements,
    this.activity,
    this.sleeping = false,
    this.mood,
    this.interactive = false,
    this.motto,
    this.onMottoTap,
    this.bubble,
    this.showPet = true,
    this.showGrid = false,
    this.preview,
    this.selected,
    this.onCellTap,
    this.roomAsset = 'assets/rooms/room_base.png',
    this.skyClock,
    this.wall = const {},
    this.roomId = 'basic',
    this.showWallSlots = false,
    this.wallSelected,
    this.onWallSlotTap,
    this.bubbleLines = const [],
    this.greetLine,
  });

  /// 번갈아 할 말(약 12초마다 바뀌고 잠깐씩 쉰다). 비어 있으면 [bubble]을 계속 보여 준다.
  final List<String> bubbleLines;

  /// 나타날 때(또는 바뀔 때) 한 번 기뻐하며 할 말.
  final String? greetLine;

  /// 방 바탕 그림(테마).
  final String roomAsset;

  /// 하늘·방 분위기를 정할 시계. 없으면 늘 낮(꾸미기 화면 등).
  final DateTime Function()? skyClock;

  /// 벽 장식(자리 → 장식 id)과 방 id(자리 목록이 방마다 다름).
  final Map<String, String> wall;
  final String roomId;

  /// 상점에서 벽 장식을 걸 때 자리를 보여 주고 누르게 한다.
  final bool showWallSlots;
  final String? wallSelected;
  final void Function(String slot)? onWallSlotTap;

  final Species species;
  final int stage;
  final List<Placement> placements;
  final TaskCategory? activity;
  final bool sleeping;

  /// 하는 일이 없을 때 가끔 보여 줄 기분 동작('cheer' 기뻐하기, 'sulk' 시무룩).
  final String? mood;

  /// 펫을 눌러 쓰다듬거나 꾹 눌러 옮길 수 있는지(홈 화면).
  final bool interactive;
  final String? motto;
  final VoidCallback? onMottoTap;
  final String? bubble;
  final bool showPet;
  final bool showGrid;
  final PlacementPreview? preview;
  final String? selected;
  final void Function(int c, int r)? onCellTap;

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
  bool _walkLeft = false;

  /// 할 일이 없을 때 방 안을 돌아다니는 자리(방 그림 좌표, 발 위치).
  Offset? _wander;
  Timer? _wanderTimer;

  /// 놀아 주기: 쓰다듬으면 이 프레임까지 기뻐하고, 들어 올리면 손가락 위치(방 좌표)를 따라간다.
  int _petUntil = -1;
  int _dropUntil = -1;
  Offset? _drag;

  /// 짧은 시간에 너무 자주 찌르면 잠깐 삐진다(약 5초). 삐진 동안은 쓰다듬어도 고개를 돌린다.
  final _pokes = <int>[];
  int _sulkUntil = -1;
  static const _pokeWindow = 25; // 약 3초
  static const _pokeLimit = 5;
  final _rand = math.Random();

  /// 심심하면 혼자 가구로 가서 노는 중인 활동과 끝나는 프레임.
  TaskCategory? _idlePlay;
  int _idlePlayUntil = -1;

  /// 반기기(기뻐하며 한마디)와 잘 때 눌렀을 때 잠꼬대.
  String? _greet;
  int _greetUntil = -1;
  int _sleepTalkUntil = -1;

  /// 돌리지 않았을 때 펫이 왼쪽을 봐야 하는 가구.
  static const _facesLeft = {'treadmill'};

  Placement? _find(List<Placement> ps, FurnitureRole role) {
    for (final p in ps) {
      if (p.item.role == role) return p;
    }
    return null;
  }

  _Spot _spotFor(TaskCategory? a, bool sleeping, List<Placement> ps) {
    final idle = _Spot(_wander ?? cellCenter(3, 3), null, 'south');
    if (a != null) {
      final p = _find(ps, roleFor(a));
      final anim = switch (a) {
        TaskCategory.study => 'study',
        TaskCategory.exercise => 'run',
        _ => 'read',
      };
      final dir = switch (a) {
        TaskCategory.study => 'north',
        TaskCategory.exercise => 'east',
        _ => 'south',
      };
      if (p != null) {
        final special = switch (p.itemId) {
          'bike' => 'pedal',
          'yoga' => 'yoga',
          'punchbag' => 'punch',
          _ => anim,
        };
        final sdir = special == 'yoga' ? 'south' : dir;
        // 동작 그림은 오른쪽을 본다. 가구가 돌려져 있으면 펫도 같이 뒤집는다.
        // 러닝머신은 기본 방향일 때 손잡이가 왼쪽 위라 반대로 본다.
        final mirror = p.flipped != _facesLeft.contains(p.itemId);
        return _Spot(p.useSpot, special, sdir, onTop: a == TaskCategory.exercise, mirror: mirror);
      }
      // 맞는 가구가 없으면 러그(없으면 방 가운데)에서 한다.
      final rug = _find(ps, FurnitureRole.rug);
      return _Spot(rug?.center ?? idle.pos, anim, dir, onTop: true);
    }
    if (sleeping) {
      final bed = _find(ps, FurnitureRole.bed);
      final head = bed == null ? null : bedHeadAnchors[bed.itemId];
      if (bed != null && head != null && hasAnim(widget.species, widget.stage, 'sleep')) {
        final (iw, ih) = furnitureSizes[bed.itemId] ?? (64, 64);
        final b = bed.base;
        final hx = bed.flipped ? iw - head.dx + _sleepHeadShift : head.dx - _sleepHeadShift;
        final pos = Offset(b.dx - iw / 2 + hx, b.dy - ih + bed.item.lift + head.dy + _sleepSink);
        // 자는 그림은 머리가 왼쪽이다. 베개가 오른쪽 위인 침대에서는 뒤집어 머리를 베개 쪽으로.
        return _Spot(pos, 'sleep', 'south', onTop: true, mirror: !bed.flipped, cover: bed);
      }
      return _Spot(bed?.center ?? idle.pos, 'sleep', 'south', onTop: true);
    }
    return idle;
  }

  _Spot get _target =>
      _spotFor(widget.activity ?? (widget.sleeping ? null : _idlePlay), widget.sleeping, widget.placements);

  /// 목표 자리로 걸어가기 시작한다.
  void _walkTo(_Spot from, _Spot to) {
    if (from == to) return;
    _walkDir = to.pos.dy > from.pos.dy ? 'walk_south' : 'walk_east';
    _walkLeft = to.pos.dx < from.pos.dx;
    _moving = true;
    _arrive?.cancel();
    _arrive = Timer(_walk, () {
      if (mounted) setState(() => _moving = false);
    });
  }

  void _startGreet(String? line) {
    if (line == null) return;
    _greet = line;
    _greetUntil = _frame + 42;
  }

  @override
  void initState() {
    super.initState();
    _frames = Timer.periodic(const Duration(milliseconds: 120), (_) {
      if (!mounted) return;
      setState(() {
        _frame++;
        if (_idlePlay != null && _frame >= _idlePlayUntil && !_moving) {
          final from = _target;
          _idlePlay = null;
          _walkTo(from, _target);
        }
      });
    });
    _wanderTimer = Timer.periodic(const Duration(seconds: 5), (_) => _maybeWander());
    _startGreet(widget.greetLine);
  }

  /// 쉬는 중이면 가끔 빈 칸으로 한두 칸 걸어간다. 알·잠·할 일 중에는 가만히 있는다.
  void _maybeWander() {
    final w = widget;
    if (!mounted || _moving || _drag != null || !w.showPet || w.activity != null || w.sleeping) return;
    if (w.stage == 0 || !hasAnim(w.species, w.stage, 'walk_east')) return;
    if (_idlePlay != null) return;
    if (_rand.nextDouble() < 0.35) return;
    // 홈에서는 가끔(약 4번에 1번) 가구로 가서 혼자 논다.
    if (w.interactive && _rand.nextDouble() < 0.25) {
      final kinds = [
        for (final k in const [TaskCategory.study, TaskCategory.exercise, TaskCategory.hobby])
          if (_find(w.placements, roleFor(k)) != null) k,
      ];
      if (kinds.isNotEmpty) {
        final from = _target;
        setState(() {
          _idlePlay = kinds[_rand.nextInt(kinds.length)];
          _idlePlayUntil = _frame + 12 + 60; // 걸어가기 + 약 7초
          _walkTo(from, _target);
        });
        return;
      }
    }
    final taken = <(int, int)>{
      for (final p in w.placements)
        if (!p.item.flat) ...p.cells,
    };
    final here = _wander ?? cellCenter(3, 3);
    final free = <Offset>[
      for (var c = 0; c < roomCols; c++)
        for (var r = 0; r < roomRows; r++)
          if (!taken.contains((c, r)) && (cellCenter(c, r) - here).distance > 8 && (cellCenter(c, r) - here).distance < 100)
            cellCenter(c, r),
    ];
    if (free.isEmpty) return;
    final to = free[_rand.nextInt(free.length)];
    setState(() {
      _walkDir = to.dy > here.dy + 4 ? 'walk_south' : 'walk_east';
      _walkLeft = to.dx < here.dx;
      _wander = to;
      _moving = true;
    });
    _arrive?.cancel();
    _arrive = Timer(_walk, () {
      if (mounted) setState(() => _moving = false);
    });
  }

  @override
  void didUpdateWidget(RoomStage old) {
    super.didUpdateWidget(old);
    if (widget.greetLine != null && widget.greetLine != old.greetLine) _startGreet(widget.greetLine);
    if (widget.activity != null || widget.sleeping) _idlePlay = null;
    final from = _spotFor(old.activity ?? (old.sleeping ? null : _idlePlay), old.sleeping, old.placements);
    final to = _target;
    if (from != to) {
      _walkDir = to.pos.dy > from.pos.dy ? 'walk_south' : 'walk_east';
      _walkLeft = to.pos.dx < from.pos.dx;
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
    _wanderTimer?.cancel();
    super.dispose();
  }

  /// 지금 말풍선에 띄울 말(없으면 말풍선을 숨긴다).
  String? _bubbleText(_Spot t) {
    if (widget.bubble == null && widget.bubbleLines.isEmpty && _greet == null) return null;
    if (t.anim == 'sleep') return _frame < _sleepTalkUntil ? tr('으음… 5분만 더…') : 'Zzz…';
    if (_frame < _sulkUntil) return tr('흥! 그만 찔러…');
    if (_frame < _petUntil) return tr('헤헤, 좋아!');
    if (_frame < _greetUntil && _greet != null) return _greet;
    if (_idlePlay != null && widget.activity == null) return idlePlayLine(_idlePlay!.name);
    final lines = widget.bubbleLines;
    if (lines.isEmpty) return widget.bubble;
    // 약 12초마다 다음 말, 마지막 3.6초는 쉰다.
    final slot = _frame ~/ 100, phase = _frame % 100;
    if (phase >= 70) return null;
    return lines[slot % lines.length];
  }

  bool get _canPlay => widget.interactive && widget.activity == null && !widget.sleeping;

  final _petHitKey = GlobalKey(debugLabel: 'petHit');

  /// 손가락이 펫 위(조금 넉넉하게)에 닿았는가.
  bool _onPetArea(Offset global) {
    final b = _petHitKey.currentContext?.findRenderObject() as RenderBox?;
    if (b == null || !b.attached) return false;
    final r = b.localToGlobal(Offset.zero) & b.size;
    return r.inflate(10).contains(global);
  }

  void _onPet() {
    if (widget.interactive && widget.sleeping) {
      SfxPlayer.play(Sfx.tap);
      setState(() => _sleepTalkUntil = _frame + 25);
      return;
    }
    if (!_canPlay) return;
    if (_frame < _sulkUntil) {
      SfxPlayer.play(Sfx.sulk);
      return;
    }
    _pokes
      ..add(_frame)
      ..removeWhere((f) => _frame - f > _pokeWindow);
    if (_pokes.length >= _pokeLimit) {
      _pokes.clear();
      SfxPlayer.play(Sfx.sulk);
      setState(() {
        _petUntil = -1;
        _sulkUntil = _frame + 42;
      });
      return;
    }
    SfxPlayer.play(Sfx.poke);
    setState(() => _petUntil = _frame + 14);
  }

  Offset _toRoom(Offset global, double scale) {
    final box = context.findRenderObject() as RenderBox;
    final l = box.globalToLocal(global);
    return Offset(l.dx / scale, (l.dy - 20) / scale);
  }

  bool _onLift(Offset global, double scale) {
    if (!_canPlay) return false;
    // 돌아다니는 중이어도 잡을 수 있다: 걷기를 멈추고 손에 든다.
    _arrive?.cancel();
    _moving = false;
    _idlePlay = null;
    SfxPlayer.play(Sfx.lift);
    setState(() => _drag = _toRoom(global, scale));
    return true;
  }

  void _onDragMove(Offset global, double scale) {
    if (_drag == null) return;
    setState(() => _drag = _toRoom(global, scale));
  }

  /// 놓으면 가장 가까운 빈 칸으로 툭 떨어진다.
  void _onDrop() {
    final d = _drag;
    if (d == null) return;
    final taken = <(int, int)>{
      for (final p in widget.placements)
        if (!p.item.flat) ...p.cells,
    };
    Offset? best;
    for (var c = 0; c < roomCols; c++) {
      for (var r = 0; r < roomRows; r++) {
        if (taken.contains((c, r))) continue;
        final o = cellCenter(c, r);
        if (best == null || (o - d).distance < (best - d).distance) best = o;
      }
    }
    SfxPlayer.play(Sfx.drop);
    setState(() {
      _wander = best ?? _wander;
      _drag = null;
      _dropUntil = _frame + 5;
    });
  }

  /// 동작이 없는 단계는 비슷한 동작으로 대신한다(가구별 운동 → 달리기).
  String? _animOrFallback(String? anim) {
    final sp = widget.species, st = widget.stage;
    if (anim == null) return null;
    if (hasAnim(sp, st, anim)) return anim;
    if ((anim == 'pedal' || anim == 'yoga' || anim == 'punch') && hasAnim(sp, st, 'run')) return 'run';
    return null;
  }

  /// 서 있을 때는 가끔(약 8초마다) 기지개를 켠다. 알은 늘 흔들흔들한다.
  String _rigAsset(_Spot t) {
    final sp = widget.species, st = widget.stage;
    if (_drag != null) return petFacingAsset(sp, st, 'south');
    if (_moving && hasAnim(sp, st, _walkDir)) return petAnimFrame(sp, st, _walkDir, _frame);
    if (_frame < _sulkUntil && t.anim == null && hasAnim(sp, st, 'sulk')) {
      return petAnimFrame(sp, st, 'sulk', (_frame ~/ 2));
    }
    if ((_frame < _petUntil || _frame < _greetUntil) && t.anim == null) {
      final a = hasAnim(sp, st, 'cheer') ? 'cheer' : (hasAnim(sp, st, 'rest') ? 'rest' : null);
      if (a != null) return petAnimFrame(sp, st, a, _frame);
    }
    final a = _animOrFallback(t.anim);
    if (a != null) {
      final slow = a == 'sleep' || a == 'wobble' ? _frame ~/ 2 : _frame;
      return petAnimFrame(sp, st, a, slow);
    }
    if (hasAnim(sp, st, 'wobble')) return petAnimFrame(sp, st, 'wobble', _frame ~/ 2);
    final cycle = _frame % 66;
    final m = widget.mood;
    if (m != null && hasAnim(sp, st, m) && cycle >= 33 && cycle < 33 + animFrames(sp, st, m) * 2) {
      return petAnimFrame(sp, st, m, (cycle - 33) ~/ 2);
    }
    if (hasAnim(sp, st, 'rest') && cycle < animFrames(sp, st, 'rest')) {
      return petAnimFrame(sp, st, 'rest', cycle);
    }
    return petFacingAsset(sp, st, t.dir);
  }

  Widget _furniture(Placement p, double scale, {double opacity = 1, bool cover = false}) {
    final f = p.item;
    final (iw, ih) = furnitureSizes[f.id] ?? (64, 64);
    final b = p.base;
    Widget img = Image.asset(
      cover ? f.asset.replaceFirst('.png', '_cover.png') : f.asset,
      width: iw * scale,
      height: ih * scale,
      fit: BoxFit.fill,
      filterQuality: FilterQuality.none,
    );
    if (p.flipped) img = Transform.flip(flipX: true, child: img);
    if (opacity < 1) img = Opacity(opacity: opacity, child: img);
    if (widget.selected == f.id && !cover) {
      img = DecoratedBox(
        decoration: BoxDecoration(
          boxShadow: [
            BoxShadow(
              color: Colors.yellow.withValues(alpha: 0.35),
              blurRadius: 12,
            ),
          ],
        ),
        child: img,
      );
    }
    return Positioned(
      left: (b.dx - iw / 2) * scale,
      top: 20 + (b.dy - ih + f.lift) * scale,
      child: IgnorePointer(child: img),
    );
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, box) {
        final scale = box.maxWidth / roomW;
        final h = roomH * scale;
        final t = _target;
        final s = widget.species;
        final st = widget.stage;
        final rig = hasRigFor(s, st);
        final boxPx = rig ? rigBox : stageBox;
        final feet = rig ? rigFeet : _stageFeet;
        final asset = rig ? _rigAsset(t) : petStageAsset(s, st);
        // 단계 그림만 있는 펫은 통통 튀는 느낌을 준다. 자는 중이면 가만히 있는다.
        final bob = rig || t.anim == 'sleep'
            ? 0.0
            : ((_frame ~/ 4) % 2 == 0 ? 0.0 : -2.0);
        final petSize = boxPx * scale;
        // 들고 있으면 손가락보다 조금 위에 매달린다.
        final at = _drag != null ? _drag! + const Offset(0, 30) : t.pos;
        final petLeft = (at.dx - boxPx / 2) * scale;
        final petTop = 20 + (at.dy - feet + bob) * scale;
        final dropping = _frame < _dropUntil;
        final breathe = _moving || t.anim != null || _drag != null ? 1.0 : 1 + 0.03 * math.sin(_frame * math.pi / 9);
        final squash = dropping ? 0.82 + 0.18 * (1 - (_dropUntil - _frame) / 5) : breathe;

        final pv = widget.preview;
        final items = [
          for (final p in widget.placements)
            if (pv == null || pv.placement.itemId != p.itemId) p,
        ];
        final layers = <(double, Widget)>[
          for (final p in items) (p.depth, _furniture(p, scale)),
          if (widget.showPet)
            (
              _drag != null ? 9999 : t.cover != null ? t.cover!.depth + 0.5 : t.pos.dy + (t.onTop ? 40 : 16),
              AnimatedPositioned(
                key: const ValueKey('pet'),
                duration: _drag != null || dropping ? Duration.zero : _walk,
                curve: Curves.easeInOut,
                left: petLeft,
                top: petTop,
                child: SizedBox(
                  width: petSize,
                  height: petSize,
                  child: Stack(clipBehavior: Clip.none, children: [
                    IgnorePointer(
                      child: Transform.rotate(
                        // 들려 있으면 대롱대롱 흔들린다.
                        angle: _drag != null ? 0.18 * math.sin(_frame * math.pi / 4) : 0,
                        alignment: Alignment.topCenter,
                        child: Transform.flip(
                          flipX: _moving ? _walkLeft : t.mirror,
                          // 가만히 서 있을 때는 숨 쉬듯 살짝 부풀었다 줄어들고, 떨어지면 찌그러졌다 펴진다.
                          child: Transform.scale(
                            scaleY: squash,
                            scaleX: dropping ? 2 - squash : 1,
                            alignment: Alignment.bottomCenter,
                            child: PixelImage(asset, size: petSize),
                          ),
                        ),
                      ),
                    ),
                    if (_frame < _petUntil)
                      Positioned(
                        left: petSize * 0.42,
                        top: petSize * (0.22 - 0.012 * (14 - (_petUntil - _frame))),
                        child: IgnorePointer(
                          child: Icon(Icons.favorite, color: const Color(0xFFFF6F91), size: petSize * 0.16),
                        ),
                      ),
                    // 말풍선이 없는 화면에서만 작은 "흥!"을 띄운다(있으면 말풍선 글이 바뀐다).
                    if (_frame < _sulkUntil && widget.bubble == null)
                      Positioned(
                        key: const Key('sulkBubble'),
                        left: petSize * 0.52,
                        top: petSize * 0.12,
                        child: IgnorePointer(child: _SulkBubble(size: petSize * 0.14)),
                      ),
                    if (widget.interactive)
                      Positioned(
                        key: const Key('petHit'),
                        left: petSize * 0.15,
                        top: petSize * 0.25,
                        width: petSize * 0.7,
                        height: petSize * 0.72,
                        // 손가락 처리는 방 맨 위 덮개(_PetGrab)가 한다. 여기는 펫 자리만 알려 준다.
                        child: SizedBox(key: _petHitKey),
                      ),
                  ]),
                ),
              ),
            ),
          if (widget.showPet && t.cover != null && !_moving)
            (t.cover!.depth + 0.6, _furniture(t.cover!, scale, cover: true)),
          if (pv != null)
            (
              pv.placement.depth + 0.5,
              _furniture(pv.placement, scale, opacity: 0.85),
            ),
        ]..sort((a, b) => a.$1.compareTo(b.$1));

        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapUp: widget.onCellTap == null
              ? null
              : (d) {
                  final cell = cellAt(
                    Offset(
                      d.localPosition.dx / scale,
                      (d.localPosition.dy - 20) / scale,
                    ),
                  );
                  if (cell != null) widget.onCellTap!(cell.$1, cell.$2);
                },
          child: SizedBox(
            height: h + 24,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Positioned.fill(child: SkyBackdrop(clock: widget.skyClock)),
                // (펫 잡기 덮개는 맨 끝에 둔다)
                Positioned(
                  left: 0,
                  top: 20,
                  width: box.maxWidth,
                  height: h,
                  child: Image.asset(
                    widget.roomAsset,
                    fit: BoxFit.fill,
                    filterQuality: FilterQuality.none,
                  ),
                ),
                for (final slot in wallSlotsFor(widget.roomId))
                  if (wallItemById(widget.wall[slot.id] ?? '') case final w?)
                    Positioned(
                      key: Key('wall-${slot.id}'),
                      left: slot.x * scale,
                      top: 20 + slot.y * scale,
                      width: 64 * scale,
                      height: 64 * scale,
                      child: IgnorePointer(child: WallPiece(item: w, flip: slot.left, clock: widget.skyClock)),
                    ),
                if (widget.showWallSlots)
                  for (final slot in wallSlotsFor(widget.roomId))
                    Positioned(
                      key: Key('wallSlot-${slot.id}'),
                      left: (slot.x + 6) * scale,
                      top: 20 + (slot.y + 4) * scale,
                      width: 44 * scale,
                      height: 58 * scale,
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () => widget.onWallSlotTap?.call(slot.id),
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            color: widget.wall[slot.id] != null &&
                                    widget.wall[slot.id] == widget.wallSelected
                                ? const Color(0x55FFD24A)
                                : const Color(0x22FFFFFF),
                            border: Border.all(color: const Color(0xFFFFB300), width: 2),
                            borderRadius: BorderRadius.circular(6),
                          ),
                        ),
                      ),
                    ),
                if (widget.showGrid || pv != null)
                  Positioned(
                    left: 0,
                    top: 20,
                    width: box.maxWidth,
                    height: h,
                    child: IgnorePointer(
                      child: CustomPaint(
                        painter: _GridPainter(
                          scale: scale,
                          grid: widget.showGrid,
                          mark: pv?.placement.cells.toList() ?? const [],
                          ok: pv?.ok ?? true,
                        ),
                      ),
                    ),
                  ),
                for (final l in layers) l.$2,
                if (widget.skyClock != null) Positioned.fill(child: RoomTint(clock: widget.skyClock!)),
                if (widget.motto != null)
                  Positioned(
                    top: 6,
                    left: 0,
                    right: 0,
                    child: Center(
                      child: _Motto(
                        text: widget.motto!,
                        onTap: widget.onMottoTap,
                      ),
                    ),
                  ),
                if (_bubbleText(t) != null && widget.showPet)
                  AnimatedPositioned(
                    duration: _walk,
                    curve: Curves.easeInOut,
                    left: (petLeft + petSize * 0.55).clamp(
                      4,
                      box.maxWidth - 190,
                    ),
                    top: petTop - 4,
                    child: _Bubble(text: _bubbleText(t)!),
                  ),
                // 펫 잡기 덮개: 펫 위에서 손가락이 닿으면 바로 차지한다(목록 스크롤에 뺏기지 않게).
                // 톡 = 쓰다듬기, 0.18초 누르고 있거나 조금이라도 끌면 들어 올린다.
                if (widget.interactive && widget.showPet)
                  Positioned.fill(
                    child: RawGestureDetector(
                      behavior: HitTestBehavior.translucent,
                      gestures: {
                        _PetGrab: GestureRecognizerFactoryWithHandlers<_PetGrab>(
                          () => _PetGrab(),
                          (g) => g
                            ..allow = ((p) => (_canPlay || (widget.interactive && widget.sleeping && widget.activity == null)) && _onPetArea(p))
                            ..onTap = _onPet
                            ..onLift = ((p) => _onLift(p, scale))
                            ..onMove = ((p) => _onDragMove(p, scale))
                            ..onDrop = _onDrop,
                        ),
                      },
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _GridPainter extends CustomPainter {
  _GridPainter({
    required this.scale,
    required this.grid,
    required this.mark,
    required this.ok,
  });
  final double scale;
  final bool grid;
  final List<(int, int)> mark;
  final bool ok;

  Path _diamond(int c, int r) {
    final m = cellCenter(c, r);
    return Path()
      ..moveTo((m.dx) * scale, (m.dy - 16) * scale)
      ..lineTo((m.dx + 32) * scale, m.dy * scale)
      ..lineTo(m.dx * scale, (m.dy + 16) * scale)
      ..lineTo((m.dx - 32) * scale, m.dy * scale)
      ..close();
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (grid) {
      final line = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = Colors.white.withValues(alpha: 0.45);
      for (var c = 0; c < roomCols; c++) {
        for (var r = 0; r < roomRows; r++) {
          canvas.drawPath(_diamond(c, r), line);
        }
      }
    }
    final fill = Paint()
      ..color = (ok ? const Color(0xFF7BC47F) : const Color(0xFFE85D5D))
          .withValues(alpha: 0.45);
    for (final (c, r) in mark) {
      if (c < 0 || r < 0 || c >= roomCols || r >= roomRows) continue;
      canvas.drawPath(_diamond(c, r), fill);
    }
  }

  @override
  bool shouldRepaint(_GridPainter o) =>
      o.grid != grid ||
      o.ok != ok ||
      o.mark.toString() != mark.toString() ||
      o.scale != scale;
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
        constraints: const BoxConstraints(maxWidth: 300),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 3),
        decoration: BoxDecoration(
          color: const Color(0xFFFFFDF5),
          border: Border.all(color: wood, width: 2),
          borderRadius: BorderRadius.circular(6),
          boxShadow: const [BoxShadow(offset: Offset(0, 2), color: wood)],
        ),
        child: Text(
          tr('다짐 · {p0}', {'p0': text}),
          maxLines: 2,
          textAlign: TextAlign.center,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 12, color: Color(0xFF5A3412)),
        ),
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
      child: Text(
        text,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        textWidthBasis: TextWidthBasis.longestLine,
        style: const TextStyle(fontSize: 12, color: inkColor),
      ),
    );
  }
}


/// 삐졌을 때 머리 옆에 뜨는 작은 말풍선.
class _SulkBubble extends StatelessWidget {
  const _SulkBubble({required this.size});
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: size * 0.4, vertical: size * 0.12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(size),
        border: Border.all(color: const Color(0xFF8D6E63), width: 1.5),
      ),
      child: Text(tr('흥!'), style: TextStyle(fontSize: size * 0.8, fontWeight: FontWeight.w800, color: const Color(0xFF6D4C41), height: 1.1)),
    );
  }
}


/// 펫 위에 닿은 손가락을 곧바로 차지하는 제스처(스크롤과 다투지 않음).
class _PetGrab extends OneSequenceGestureRecognizer {
  bool Function(Offset global) allow = (_) => false;
  VoidCallback? onTap;
  bool Function(Offset global)? onLift;
  void Function(Offset global)? onMove;
  VoidCallback? onDrop;

  Offset? _down;
  bool _lifted = false;
  bool _tried = false;
  Timer? _hold;

  @override
  bool isPointerAllowed(PointerDownEvent event) => allow(event.position) && super.isPointerAllowed(event);

  @override
  void addAllowedPointer(PointerDownEvent event) {
    super.addAllowedPointer(event);
    _down = event.position;
    _lifted = false;
    _tried = false;
    resolve(GestureDisposition.accepted);
    _hold?.cancel();
    _hold = Timer(const Duration(milliseconds: 180), () {
      _tried = true;
      if (_down != null) _lift(_down!);
    });
  }

  void _lift(Offset p) {
    if (_lifted) return;
    _hold?.cancel();
    _lifted = onLift?.call(p) ?? false;
  }

  @override
  void handleEvent(PointerEvent event) {
    if (event is PointerMoveEvent) {
      if (!_lifted && !_tried && (event.position - _down!).distance > 6) {
        _tried = true;
        _lift(event.position);
      }
      if (_lifted) onMove?.call(event.position);
    } else if (event is PointerUpEvent) {
      _hold?.cancel();
      if (_lifted) {
        onDrop?.call();
      } else if ((event.position - _down!).distance < 12) {
        onTap?.call();
      }
      stopTrackingPointer(event.pointer);
    } else if (event is PointerCancelEvent) {
      _hold?.cancel();
      if (_lifted) onDrop?.call();
      stopTrackingPointer(event.pointer);
    }
  }

  @override
  void didStopTrackingLastPointer(int pointer) {
    _lifted = false;
    _down = null;
  }

  @override
  void dispose() {
    _hold?.cancel();
    super.dispose();
  }

  @override
  String get debugDescription => 'petGrab';
}
