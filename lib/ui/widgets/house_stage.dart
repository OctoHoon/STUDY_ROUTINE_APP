import '../../l10n/tr.dart';
import 'dart:ui' as ui;
import 'dart:async';
import 'pixel_beat.dart';
import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../../domain/chatter.dart';
import '../../domain/furniture.dart';
import '../../domain/house.dart';
import '../../domain/models.dart';
import '../../domain/species.dart';
import '../../domain/wall.dart';
import 'pet_bounds.dart';
import 'pet_scale.dart';
import '../keep_words.dart';
import '../sfx.dart';
import 'currency.dart';
import 'house_shadow.dart';
import 'house_sizes.dart';
import 'pet_sprite.dart';
import 'sky.dart';

/// 집 안에서 펫 그림 비율(칸 32px 집에서는 동작 그림 그대로).
const housePetScale = 1.0;

/// 단계 그림만 있는 펫의 발 높이(상자 위에서부터).
const _stageFeet = 60.0;

/// 책상 의자에 뒤돌아 앉은 펫을 얼마나 올려 앉힐까. 의자 등받이는 38px이라 작은 새싹이·알은 잎만 보이고
/// 통째로 가려졌다(12-30, 첫 기록에서 펫이 안 보임). 몸의 55%는 등받이 위로 나오게 한다.
double houseSeatLift(Species s, int stage) {
  if (!hasRigFor(s, stage)) return 0;
  final top = (petClockBounds['${s.name}/s${stage + 1}'] ?? const [24, 30, 72, 88])[1];
  final body = (88 - top) * housePetScale * petSizeScale(s, stage) * rigBox / 96;
  final chair = houseFurnitureSizes['chair_back']!.$2;
  return math.max(0, chair - _seatUp - body * 0.45);
}

/// 앉은 펫 발이 의자 바닥보다 올라온 높이.
const _seatUp = 12.0;

/// 집에서 같이 사는 다른 펫(자라지 않고 돌아다니기만 함).
class HouseBuddy {
  const HouseBuddy(this.species, this.stage);
  final Species species;
  final int stage;
}

/// 놓을 자리 미리 보기.
class HousePreview {
  const HousePreview(this.placement, this.ok);
  final HousePlacement placement;
  final bool ok;
}

class _Spot {
  const _Spot(this.tile, this.pos, this.anim, this.dir,
      {this.onTop = false, this.mirror = false, this.over, this.lift = 0});
  final (int, int) tile; // 걸어갈 칸
  final Offset pos; // 마지막 발 위치(집 그림 좌표)
  final String? anim;
  final String dir;
  final bool onTop;
  final bool mirror;

  /// 이 가구 위에 올라가 있다(가구보다 앞에 그린다).
  final HousePlacement? over;

  /// 그릴 때만 이만큼 올린다(앞뒤 순서는 [pos] 그대로).
  final double lift;

  @override
  bool operator ==(Object o) => o is _Spot && o.pos == pos && o.anim == anim && o.tile == tile;
  @override
  int get hashCode => Object.hash(pos, anim, tile);
}

/// 걸어 다니는 몸 하나(키우는 펫과 같이 사는 펫이 같이 씀).
class _Walker {
  _Walker(this.pos);
  Offset pos;
  final List<Offset> path = [];
  String walkDir = 'walk_south';
  bool left = false;
  bool get moving => path.isNotEmpty;

  /// 지금 걷는 그림. 뒷모습이 없는 친구는 위로 걸을 때 옆모습으로.
  String? walkAsset(Species s, int stage, int frame) {
    final a = hasAnim(s, stage, walkDir) ? walkDir : 'walk_east';
    return moving && hasAnim(s, stage, a) ? petAnimFrame(s, stage, a, frame) : null;
  }

  /// 한 걸음(dt초). 다 왔으면 true.
  bool step(double dt, double speed) {
    if (path.isEmpty) return false;
    var budget = speed * dt;
    while (budget > 0 && path.isNotEmpty) {
      final next = path.first;
      final d = next - pos;
      final len = d.distance;
      if (len > 0.01) {
        if (d.dy.abs() > d.dx.abs()) {
          walkDir = d.dy > 0 ? 'walk_south' : 'walk_north';
        } else {
          walkDir = 'walk_east';
          left = d.dx < 0;
        }
      }
      if (len <= budget) {
        pos = next;
        path.removeAt(0);
        budget -= len;
      } else {
        pos = pos + d / len * budget;
        budget = 0;
      }
    }
    return path.isEmpty;
  }
}

class _BuddyState {
  _BuddyState(this.buddy, Offset at) : walker = _Walker(at);
  final HouseBuddy buddy;
  final _Walker walker;
  int phase = math.Random().nextInt(40);
}

/// 위에서 내려다본 여러 방 집. 평소에는 키우는 펫을 따라 확대해 보여 주고,
/// 두 손가락으로 줄이거나 아래 버튼을 누르면 집 전체가 보인다.
class HouseStage extends StatefulWidget {
  const HouseStage({
    super.key,
    required this.species,
    this.heightFactor = 1.0,
    required this.stage,
    required this.placements,
    required this.rooms,
    this.buddies = const [],
    this.activity,
    this.activityTitle,
    this.activitySeed,
    this.sleeping = false,
    this.mood,
    this.interactive = false,
    this.motto,
    this.onMottoTap,
    this.bubble,
    this.bubbleLines = const [],
    this.greetLine,
    this.showPet = true,
    this.edit = false,
    this.preview,
    this.blockedTiles,
    this.selected,
    this.onTileTap,
    this.onRoomTap,
    this.onWake,
    this.roomPrice,
    this.roomThemes = const {},
    this.roomFloors = const {},
    this.skyClock,
    this.focusTile,
    this.entrance = false,
    this.onEntered,
    this.doorPlate,
    this.wall = const {},
    this.wallPick = false,
    this.onWallSlotTap,
    this.wallPickId,
    this.wideView = false,
    this.camMode = 'room',
    this.onCamMode,
    this.onItemDragStart,
    this.onItemDrag,
    this.onLook,
    this.furnitureFirst,
    this.onWallMove,
    this.onWallItemTap,
    this.onPickRoom,
    this.wallTrySlot,
  });

  /// 벽 장식을 끌어서 다른 칸으로 옮겼을 때(자리 id → 자리 id).
  final void Function(String from, String to)? onWallMove;

  /// 꾸미기 중 걸린 벽 장식을 눌렀을 때: 그 장식 id와 걸린 자리.
  final void Function(String itemId, String slot)? onWallItemTap;

  /// 꾸미기 전체 보기에서 지은 방을 눌렀을 때(없으면 방 누르기를 쓰지 않는다).
  final void Function(int roomId)? onPickRoom;

  /// 사기 전에 걸어 보는 장식의 자리(여기엔 떼기 표시를 그리지 않는다).
  final String? wallTrySlot;

  /// 꾸미기: 이 칸을 눌러 끌기 시작하면 가구를 끈다(true를 돌려주면 화면 대신 가구가 움직인다).
  final bool Function(int tx, int ty)? onItemDragStart;

  /// 꾸미기: 끄는 동안 손가락 밑 칸(done이면 손을 뗀 것).
  final void Function(int tx, int ty, bool done)? onItemDrag;

  /// 꾸미기: 손가락으로 둘러보기를 마쳤을 때.
  final VoidCallback? onLook;

  /// 꾸미기: 이 칸을 누르면 뒤에 가린 벽 장식보다 가구를 먼저 고르나.
  final bool Function(int tx, int ty)? furnitureFirst;

  /// 시점: room(방 하나씩)·follow(펫 따라가기)·free(손가락으로 둘러보기).
  final String camMode;

  /// 시점 버튼을 눌렀을 때(없으면 버튼을 숨긴다).
  final ValueChanged<String>? onCamMode;

  final Species species;
  final int stage;
  final List<HousePlacement> placements;
  final Set<int> rooms;
  final List<HouseBuddy> buddies;
  final TaskCategory? activity;

  /// 지금 하는 할 일 이름(어울리는 가구 고르기에 쓴다).
  final String? activityTitle;

  /// 이번 기록의 씨앗(시작 시각 등). 이름에 맞는 가구가 없으면 같은 쓰임 가구 중 이걸로 하나를 뽑는다.
  final int? activitySeed;
  final bool sleeping;
  final String? mood;
  final bool interactive;
  final String? motto;
  final VoidCallback? onMottoTap;
  final String? bubble;
  final List<String> bubbleLines;
  final String? greetLine;
  final bool showPet;

  /// 꾸미기(상점): 손가락으로 끌어 집을 둘러보고, 칸을 눌러 가구를 놓는다.
  final bool edit;

  /// 화면 높이 배율(상점은 물건이 더 보이게 조금 낮춘다).
  final double heightFactor;
  final HousePreview? preview;

  /// 가구 놓기 중 고른 가구를 못 놓는 칸(빨간 표시).
  final Set<(int, int)>? blockedTiles;
  final String? selected;
  final void Function(int x, int y)? onTileTap;

  /// 자는 펫을 눌렀을 때(깨우기). 없으면 잠꼬대만.
  final VoidCallback? onWake;

  /// 잠긴 방을 눌렀을 때.
  final void Function(int roomId)? onRoomTap;

  /// 잠긴 방에 보여 줄 값(없으면 숨김).
  final int Function(int roomId)? roomPrice;

  /// 방 id → 테마 id(없으면 기본 벽지·바닥).
  final Map<int, String> roomThemes;

  /// 방 id → 바닥 id(없으면 기본). 벽지(roomThemes)와 따로 바른다.
  final Map<int, String> roomFloors;
  final DateTime Function()? skyClock;

  /// 꾸미기에서 처음 보여 줄 칸.
  final (int, int)? focusTile;

  /// 처음 들어오는 장면: 펫이 현관에서 걸어 들어온다(끝나면 [onEntered]).
  final bool entrance;
  final VoidCallback? onEntered;

  /// 현관 옆 팻말 글(목표).
  final String? doorPlate;

  /// 벽 자리 id → 벽 장식 id.
  final Map<String, String> wall;

  /// 벽 장식을 걸 자리를 보여 주고 누르게 한다.
  final bool wallPick;
  final void Function(String slotId)? onWallSlotTap;

  /// 걸려는 벽 장식(크기에 맞는 자리만 보여 준다).
  final String? wallPickId;

  /// 집 전체(다음에 붙일 방 자리까지)를 한눈에 보여 준다. 상점 '집 넓히기'에서 쓴다.
  final bool wideView;

  @override
  State<HouseStage> createState() => HouseStageState();
}

class HouseStageState extends State<HouseStage> with SingleTickerProviderStateMixin {
  static const _speed = 92.0; // 집 그림 px/초
  /// 그림 한 칸 넘기기(PixelBeat 박자, 120ms).
  void _beat() {
    if (!mounted) return;
    setState(() {
      _frame++;
      if (_idlePlay != null && _frame >= _idlePlayUntil && !_me.moving) {
        _idlePlay = null;
        _go();
      }
    });
  }
  // 12-19 걷기·카메라는 화면 새로 그릴 때마다(Ticker) 움직인다. 33ms 타이머는 따라가기 화면이 뚝뚝 끊겼다.
  Ticker? _move;
  Duration _lastTick = Duration.zero;

  /// 아무것도 안 움직인 연속 틱 수. 한참 가만있으면 틱을 멈춰 배터리를 아낀다(움직일 일이 생기면 다시 켠다).
  int _idleTicks = 0;

  bool get _wantsTick {
    if (_me.moving || _drag != null || _pinching || _fade > 0 || _fadeTo != null || _cam == null || _zoomCur == null) return true;
    if (_buddies.any((b) => b.walker.moving)) return true;
    if ((_camWant() - _cam!).distance > 0.3) return true;
    return (_zoomWant() - _zoomCur!).abs() >= 0.002;
  }

  void _wakeTicker() {
    final m = _move;
    if (m == null || m.isActive || !_wantsTick) return;
    _lastTick = Duration.zero;
    _idleTicks = 0;
    m.start();
  }
  Timer? _wanderTimer;
  int _frame = 0;
  final _rand = math.Random();

  late _Walker _me;
  _Spot? _goal; // 걸어가는 중인 목표
  Timer? _enterTimer;
  (int, int)? _wanderTile;

  /// 놀아 주기.
  int _petUntil = -1;
  int _dropUntil = -1;
  Offset? _drag; // 집 그림 좌표
  final _pokes = <int>[];
  int _sulkUntil = -1;
  static const _pokeWindow = 25;
  static const _pokeLimit = 5;
  TaskCategory? _idlePlay;
  int _idlePlayUntil = -1;
  String? _greet;
  int _greetUntil = -1;
  int _sleepTalkUntil = -1;
  int _wakeTalkUntil = -1;

  /// 카메라.
  bool overview = false;


  Offset? _cam; // 화면 가운데가 보는 집 좌표

  /// 꾸미기에서 가구를 끄는 중.
  bool _itemDragging = false;

  /// 끄는 벽 장식(걸려 있던 자리)과 손가락 밑 벽 칸.
  String? _wallDragFrom, _wallDragTo;
  (int, int)? _itemDragTile;

  /// 지금 화면 가운데가 보는 칸(새 가구를 처음 놓을 때 쓴다).
  /// 꾸미기에서는 화면이 그쪽으로 미끄러지는 중이거나 전체 보기여도 마지막에 가까이 본 자리(1-2: 방을 고르자마자 가구를 누르면 앞 방에 놓였음).
  (int, int) get viewCenterTile {
    final c = widget.edit ? (_editCenter ?? houseRoomById(startRoomId).rect.center) : (_cam ?? _camWant());
    return (c.dx ~/ houseTile, c.dy ~/ houseTile);
  }
  Offset? _editCenter;

  /// 꾸미기: 이 칸이 가운데 오게 가까이 본다.
  void lookAt((int, int) tile) => setState(() {
        overview = false;
        _editCenter = tileFeet(tile);
      });

  final List<_BuddyState> _buddies = [];

  HouseMap get _map => HouseMap(widget.rooms, widget.placements);

  @override
  void initState() {
    super.initState();
    final start = _map.nearestWalkable(houseRoomById(startRoomId).middle);
    _wanderTile = start;
    overview = widget.wideView;
    _me = _Walker(tileFeet(start));
    // 기록을 시작해 화면이 바뀌어도 펫이 순간이동하지 않고, 방금 있던 자리에서 가구까지 걸어간다.
    // (가구는 그 자리에서 가까운 것을 고르니 먼저 자리를 옮겨 두고 고른다.)
    final last = _lastPetPos;
    if (!widget.entrance && widget.activity != null && last != null) _me.pos = last;
    final t = _target;
    _me.pos = t.pos;
    _goal = t;
    if (!widget.entrance && widget.activity != null && last != null && (last - t.pos).distance > 12) {
      _me.pos = last;
      _goal = null;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _go();
      });
    }
    if (widget.entrance) {
      // 현관 밖에서 시작해 집 안으로 걸어 들어온다.
      _me.pos = tileFeet(houseFrontDoor) + const Offset(0, 24);
      _goal = null;
      _startGreet(tr('두근두근… 여기가 새 집?'));
      WidgetsBinding.instance.addPostFrameCallback((_) {
        // 장면은 이 화면에서 계속 이어지니 바로 봤다고 적어 둔다.
        if (mounted) widget.onEntered?.call();
      });
      _enterTimer = Timer(const Duration(milliseconds: 1800), () {
        if (!mounted) return;
        _go();
        _startGreet(tr('여기가 우리 집이구나! 잘 부탁해!'));
      });
    }
    _syncBuddies();
    if (widget.focusTile != null) _editCenter = tileFeet(widget.focusTile!);
    PixelBeat.add(_beat);
    _move = createTicker((t) {
      final dt = ((t - _lastTick).inMicroseconds / 1e6).clamp(0.0, 0.05);
      _lastTick = t;
      if (dt > 0) _tick(dt);
      if (_idleTicks > 20 && !_wantsTick) _move?.stop();
    })
      ..start();
    _wanderTimer = Timer.periodic(const Duration(seconds: 5), (_) => _maybeWander());
    _startGreet(widget.greetLine);
  }

  void _syncBuddies() {
    final map = _map;
    final free = map.freeTiles;
    _buddies
      ..clear()
      ..addAll([
        for (final b in widget.buddies)
          _BuddyState(b, tileFeet(free.isEmpty ? houseRoomById(startRoomId).middle : free[_rand.nextInt(free.length)])),
      ]);
  }

  /// 마지막으로 보인 펫 자리(화면이 바뀌어도 이어 걷게).
  static Offset? _lastPetPos;

  void _tick(double dt) {
    if (!mounted) return;
    if (widget.showPet && !widget.edit) _lastPetPos = _me.pos;
    var changed = false;
    if (_drag == null && _me.moving) {
      _me.step(dt, _speed);
      changed = true;
    }
    for (final b in _buddies) {
      if (b.walker.moving) {
        b.walker.step(dt, _speed * 0.8);
        changed = true;
      }
    }
    if (_stepRoomFade(dt)) changed = true;
    // 카메라는 펫을 부드럽게 따라간다.
    final want = _camWant();
    if (_cam == null) {
      _cam = want;
      changed = true;
    } else if ((want - _cam!).distance > 0.3) {
      // 펫을 따라갈 땐 거의 따라잡으면 펫과 같은 걸음으로 붙어 움직인다(따로 미끄러지며 떨리지 않게).
      final petCam = _drag == null && (_follow || (!_roomMode && !_free && !overview && !widget.edit && _userZoom > 1.05));
      if (petCam && (want - _cam!).distance < 8) {
        _cam = want;
      } else {
        _cam = Offset.lerp(_cam, want, 1 - math.pow(0.88, dt / 0.033).toDouble());
      }
      changed = true;
    }
    final zw = _zoomWant();
    if (_zoomCur == null || _pinching || (zw - _zoomCur!).abs() < 0.002) {
      if (_zoomCur != zw) changed = true;
      _zoomCur = zw;
    } else {
      _zoomCur = _zoomCur! + (zw - _zoomCur!) * (1 - math.pow(0.88, dt / 0.033).toDouble());
      changed = true;
    }
    _idleTicks = changed ? 0 : _idleTicks + 1;
    if (changed) setState(() {});
  }

  /// 방 하나만 꽉 차게 보고, 다른 방은 가린다(집 화면·기록 화면). 상점·편집·전체 보기는 집 전체.
  /// 키우는 펫의 집 화면 크기 배율(종·단계별).
  double get _ps => housePetScale * petSizeScale(widget.species, widget.stage);

  bool get _roomMode => !overview && !widget.edit && widget.onRoomTap == null && widget.camMode == 'room';
  bool get _follow => !overview && !widget.edit && widget.onRoomTap == null && widget.camMode == 'follow';
  bool get _free => !overview && !widget.edit && widget.onRoomTap == null && widget.camMode == 'free';

  /// 둘러보기 시점에서 손가락으로 옮긴 화면 가운데(없으면 펫).
  Offset? _freeCenter;

  /// 시점을 바꾼 뒤 잠깐 보여 줄 이름.
  String? _camToast;
  Timer? _camToastTimer;

  static const camModes = ['room', 'follow', 'free'];
  static Map<String, String> get camLabels => {'room': tr('방 하나씩 보기'), 'follow': tr('펫 따라가기'), 'free': tr('손가락으로 둘러보기')};

  void _nextCam() {
    final i = camModes.indexOf(widget.camMode);
    final next = camModes[(i + 1) % camModes.length];
    _freeCenter = _me.pos;
    overview = false;
    _userZoom = 1.0;
    _cam = null;
    widget.onCamMode?.call(next);
    _camToastTimer?.cancel();
    setState(() => _camToast = camLabels[next]);
    _camToastTimer = Timer(const Duration(milliseconds: 1600), () {
      if (mounted) setState(() => _camToast = null);
    });
  }

  /// 지금 화면에 보이는 방. 펫이 다른 방 바닥에 들어서면 바뀐다.
  int? _viewRoom;

  /// 방 바꿈 어둠: 0이면 밝음. 어두워지는 중(_fadeTo 있음)엔 1까지 올라가고 방을 바꾼 뒤 내려간다.
  double _fade = 0;
  int? _fadeTo;

  int? _roomOfPet() {
    final t = _myTile;
    for (final r in houseRooms) {
      if (r.hasFloor(t.$1, t.$2) && widget.rooms.contains(r.id)) return r.id;
    }
    // 위층 통로는 아래층 방의 벽 자리에 있다. 통로에 들어서면 그 방을 보여 준다
    // (1-2: 내려오는 동안 위층만 보여 펫이 화면에서 사라졌음).
    for (final r in houseRooms) {
      if (widget.rooms.contains(r.id) && t.$1 >= r.left && t.$1 <= r.right && t.$2 >= r.y && t.$2 <= r.floorBottom) return r.id;
    }
    return null;
  }

  /// 매 틱: 펫 방이 바뀌었으면 어둡게 → 방 바꿈 → 밝게.
  bool _stepRoomFade(double dt) {
    final now = _roomOfPet();
    var changed = false;
    if (_viewRoom == null) {
      _viewRoom = now ?? startRoomId;
      changed = true;
    } else if (now != null && now != _viewRoom && _fadeTo == null) {
      // 어둡게 바꾸는 건 방 하나씩 볼 때만(12-24 사용자: 펫 따라가기는 암전 없이 이어서).
      if (_roomMode) {
        _fadeTo = now;
      } else {
        _viewRoom = now;
      }
    }
    if (_fadeTo != null) {
      _fade = math.min(1, _fade + dt / 0.18);
      if (_fade >= 1) {
        _viewRoom = _fadeTo;
        _fadeTo = null;
        _cam = _camWant(); // 어두울 때 카메라를 바로 옮긴다
        _zoomCur = _zoomWant();
      }
      changed = true;
    } else if (_fade > 0) {
      _fade = math.max(0, _fade - dt / 0.25);
      changed = true;
    }
    return changed;
  }

  Offset _camWant() {
    if (overview) return _overviewRect.center;
    if (widget.edit) return _editCenter ?? houseRoomById(startRoomId).rect.center;
    if (_drag != null && !_roomMode) return _drag!;
    if (_free) return _freeCenter ?? _me.pos;
    // 발이 아니라 몸 가운데가 화면 가운데에 오게(위 상태 표시줄·말풍선 몫까지 조금 더 내린다).
    if (_follow) return _me.pos - Offset(0, rigBox * _ps * 0.45);
    // 손가락으로 크게 확대했으면 방 가운데 대신 펫을 따라간다.
    if (_userZoom > 1.05) return _me.pos;
    // 방 하나씩 보기: 지금 보는 방 가운데(방이 바뀔 땐 화면이 어두워졌다가 넘어간다).
    if (_roomMode) return _roomHoleWorld(houseRoomById(_viewRoom ?? startRoomId)).center;
    // 펫이 있는 방이 통째로 보이게 방 가운데를 본다.
    final tile = _myTile;
    for (final r in houseRooms) {
      if (!r.hasFloor(tile.$1, tile.$2)) continue;
      // 아직 안 연 방(현관 밖 앞마당 등)에 있으면 시작 방을 보여 준다.
      if (!widget.rooms.contains(r.id)) return houseRoomById(startRoomId).rect.center;
      // 넓은 앞마당은 펫을 따라 옆으로 움직인다.
      if (r.w > _wideRoom) return Offset(_me.pos.dx, r.rect.center.dy);
      return r.rect.center;
    }
    return _me.pos;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (widget.showPet) warmPetFrames(context, widget.species, widget.stage);
  }

  @override
  void didUpdateWidget(HouseStage old) {
    super.didUpdateWidget(old);
    if (widget.showPet && (old.species != widget.species || old.stage != widget.stage || !old.showPet)) {
      warmPetFrames(context, widget.species, widget.stage);
    }
    if (widget.focusTile != null && widget.focusTile != old.focusTile) _editCenter = tileFeet(widget.focusTile!);
    if (widget.greetLine != null && widget.greetLine != old.greetLine) _startGreet(widget.greetLine);
    if (widget.activity != null || widget.sleeping) _idlePlay = null;
    if (widget.activity != old.activity || widget.activityTitle != old.activityTitle) _picked = null;
    if (widget.wideView != old.wideView) overview = widget.wideView;
    if (old.buddies.length != widget.buddies.length || old.rooms.length != widget.rooms.length) _syncBuddies();
    final t = _target;
    if (t != _goal && !(_enterTimer?.isActive ?? false)) _go();
  }

  @override
  void dispose() {
    PixelBeat.remove(_beat);
    _move?.dispose();
    _wanderTimer?.cancel();
    _enterTimer?.cancel();
    _camToastTimer?.cancel();
    super.dispose();
  }

  void _startGreet(String? line) {
    if (line == null) return;
    _greet = line;
    _greetUntil = _frame + 60;
  }

  (int, int) get _myTile {
    final p = _me.pos;
    return (p.dx ~/ houseTile, (p.dy - 2) ~/ houseTile);
  }

  /// 지금 목표로 걸어간다(칸 길을 따라).
  void _go() {
    final t = _target;
    _goal = t;
    final map = _map;
    var from = _myTile;
    final outside = !map.walkable(from.$1, from.$2);
    if (outside) from = map.nearestWalkable(from);
    final path = map.path(from, t.tile) ?? const [];
    _me.path
      ..clear()
      ..addAll([if (outside) tileFeet(from), for (final s in path) tileFeet(s)])
      ..add(t.pos);
  }

  HousePlacement? _find(FurnitureRole role) => _map.find(role);

  /// 벽 자리(줄 장식 자리는 지금 지은 방에 맞춰 늘이고, 이어져 안 쓰는 자리는 뺀다).
  Iterable<HouseWallSlot> get _slots => houseWallSlots.map((s) => houseGarlandSlot(s, widget.rooms)).whereType<HouseWallSlot>();
  HouseWallSlot? _slotById(String id) => switch (houseWallSlotById(id)) { final s? => houseGarlandSlot(s, widget.rooms), _ => null };

  /// 고른 장식이 이 자리에 들어가나(이미 걸린 자리는 떼려고 누를 수 있게 보여 준다).
  /// 같은 장식이 이미 다 걸려 있으면 하나는 옮겨 가니, 그 장식들은 비켜 있다고 본다.
  /// 걸 수 있는 자리 표시: 칸마다 고리가 있지만 표시는 장식 폭만큼 띄워 겹치지 않게 고른다.
  List<HouseWallSlot> _pickMarks() {
    final id = widget.wallPickId;
    final garland = houseGarlandItems.contains(id);
    final width = id == null ? houseWallArt : houseWallWidth(id);
    // 이미 걸린 것의 자리를 먼저 넣고, 빈 자리 표시는 그것들과 겹치지 않는 칸만.
    final out = [for (final slot in _slots) if (widget.rooms.contains(slot.room) && widget.wall[slot.id] == id) slot];
    for (final slot in _slots) {
      if (!widget.rooms.contains(slot.room) || slot.id == mottoSlotId || slot.garland != garland) continue;
      if (widget.wall.containsKey(slot.id) || !_wallSlotFits(slot.id)) continue;
      if (garland ? out.any((o) => o.id == slot.id) : out.any((o) => o.room == slot.room && (slot.cx - o.cx).abs() < width + 4)) continue;
      out.add(slot);
    }
    out.removeWhere((s) => s.id == widget.wallTrySlot);
    return out;
  }

  bool _wallSlotFits(String slot) {
    final id = widget.wallPickId;
    if (id == null) return true;
    if (widget.wall[slot] == id) return true;
    final rest = {for (final e in widget.wall.entries) if (e.value != id) e.key: e.value};
    return houseCanHang(rest, widget.rooms, id, slot);
  }

  /// 이번 활동에 고른 가구(활동 중에는 바꾸지 않는다).
  (TaskCategory, String, int, int)? _picked;

  HousePlacement? _pickFor(TaskCategory a) {
    final map = _map;
    final k = _picked;
    if (k != null && k.$1 == a) {
      for (final p in map.placements) {
        if (p.key == k.$2 && p.x == k.$3 && p.y == k.$4) return p;
      }
    }
    final p = map.pick(roleFor(a),
        title: a == widget.activity ? widget.activityTitle : null,
        from: _myTile,
        seed: a == widget.activity ? widget.activitySeed : null);
    _picked = p == null ? null : (a, p.key, p.x, p.y);
    return p;
  }

  /// 가구 앞(아래) 칸. 막혀 있으면 가장 가까운 빈 칸.
  (int, int) _front(HousePlacement p) {
    final map = _map;
    final t = (p.x + p.w ~/ 2, p.y + p.h);
    return map.walkable(t.$1, t.$2) ? t : map.nearestWalkable(t);
  }

  /// 책상 앞에 늘 놓이는 의자(앉아서 공부하는 자리). 뒤돌린 책상은 의자가 책상에 가려 그리지 않는다.
  ({String art, Offset base, bool mirror})? _chairFor(HousePlacement p) {
    if (p.item.role != FurnitureRole.study || p.itemId == 'desk_stump') return null;
    final b = _baseOf(p);
    if (p.side) {
      final t = p.flipped ? (p.x + p.w, p.y + p.h - 1) : (p.x - 1, p.y + p.h - 1);
      if (!_map.walkable(t.$1, t.$2)) return null;
      return (art: 'chair_side', base: tileFeet(t) + Offset(p.flipped ? -4 : 4, 3), mirror: !p.flipped);
    }
    if (p.back) return null;
    final f = (p.x + p.w ~/ 2, p.y + p.h);
    if (!_map.walkable(f.$1, f.$2)) return null;
    return (art: 'chair_back', base: Offset(b.dx, b.dy + chairDrop), mirror: false);
  }

  /// 앉은 펫 발 위치와 의자 바닥 사이(의자가 펫 허리 아래를 가린다).
  static const chairDrop = 22.0;

  Widget _chair(({String art, Offset base, bool mirror}) c, String key) {
    final (w, h) = houseFurnitureSizes[c.art] ?? (40, 48);
    Widget img = Image.asset(houseFurnitureAsset(c.art),
        width: w.toDouble(), height: h.toDouble(), fit: BoxFit.fill, filterQuality: FilterQuality.none);
    if (c.mirror) img = Transform.flip(flipX: true, child: img);
    return Positioned(key: ValueKey('chair-$key'), left: c.base.dx - w / 2, top: c.base.dy - h, child: IgnorePointer(child: img));
  }

  /// 창문은 밤(18~6시)에 별 뜬 남색 유리 그림(<id>_night.png)으로.
  String _wallArt(WallItem item) =>
      (item.window || item.id == houseWindowId) && !_daylight ? item.asset.replaceFirst('.png', '_night.png') : item.asset;

  bool get _daylight {
    final h = (widget.skyClock?.call() ?? DateTime.now()).hour;
    return h >= 6 && h < 18;
  }

  /// 말풍선 폭 어림(짧은 말은 좁다). 꼬리가 몸통 밖으로 나가지 않게 쓴다.
  double _bubbleWidth(String text) => _Bubble.widthFor(text);

  double _bubbleLeft(String text, double petX, double vw) =>
      (petX - 16).clamp(4.0, math.max(4.0, vw - _bubbleWidth(text) - 4));

  /// 방 맨 끝 칸에 서면 몸이 옆벽에 걸치니 벽에서 조금 떨어뜨린다.
  Offset _offWall((int, int) tile, Offset feet) {
    final r = _map.roomAt(tile.$1, tile.$2);
    if (r == null || r.outdoor) return feet;
    final m = 24.0 * _ps.clamp(0.5, 1.4);
    return Offset(feet.dx.clamp(r.rect.left + m, r.rect.right - m), feet.dy);
  }

  _Spot _spotFor(TaskCategory? a, bool sleeping) {
    final idleTile = _wanderTile ?? _map.nearestWalkable(houseRoomById(startRoomId).middle);
    final idle = _Spot(idleTile, _offWall(idleTile, tileFeet(idleTile)), null, 'south');
    if (a != null) {
      final p = _pickFor(a);
      final anim = switch (a) {
        TaskCategory.study => 'study',
        TaskCategory.exercise => 'run',
        // 취미·생활은 책 읽기 대신 콧노래 부르며 흔들흔들(소품 그대로). 없는 애는 읽기.
        _ => hasAnim(widget.species, widget.stage, 'hobby') ? 'hobby' : 'read',
      };
      if (p != null) {
        final b = _baseOf(p);
        switch (p.item.role) {
          case FurnitureRole.exercise:
            final special = switch (p.itemId) {
              'bike' => 'pedal',
              'yoga' => 'yoga',
              'punchbag' => 'punch',
              _ => anim,
            };
            if (special == 'punch') {
              // 샌드백 옆에 서서 친다.
              final side = p.flipped ? (p.x + p.w, p.y) : (p.x - 1, p.y);
              final st = _map.walkable(side.$1, side.$2) ? side : _front(p);
              final pos = Offset(b.dx + (p.flipped ? 30 : -30), b.dy - 4);
              return _Spot(st, pos, special, 'east', onTop: true, mirror: p.flipped);
            }
            final pos = Offset(b.dx, b.dy - (special == 'yoga' ? 8 : 14));
            return _Spot(_front(p), pos, special, special == 'yoga' ? 'south' : 'east', onTop: true, mirror: p.flipped);
          case FurnitureRole.study:
            if (p.side) {
              // 옆으로 놓인 책상: 열린 쪽 옆 칸에 선다.
              final t = p.flipped ? (p.x + p.w, p.y + p.h - 1) : (p.x - 1, p.y + p.h - 1);
              final st = _map.walkable(t.$1, t.$2) ? t : _front(p);
              final ch = st == t ? _chairFor(p) : null;
              return _Spot(st, ch == null ? tileFeet(st) : ch.base - const Offset(0, 5), 'read', p.flipped ? 'west' : 'east');
            }
            if (p.back) {
              // 뒤돌린 책상: 책상 너머(위 칸)에서 이쪽을 보고 앉는다.
              final t = (p.x + p.w ~/ 2, p.y - 1);
              if (_map.walkable(t.$1, t.$2)) return _Spot(t, Offset(b.dx, p.y * houseTile - 12), 'read', 'south');
            }
            final f = _front(p);
            final ch = _chairFor(p);
            return _Spot(f, ch == null ? Offset(b.dx, b.dy + 18) : ch.base - const Offset(0, _seatUp), anim, 'north', lift: ch == null ? 0 : houseSeatLift(widget.species, widget.stage));
          default:
            final f = _front(p);
            // 바로 앞에 서면 가구 가운데에 맞춘다(폭이 짝수 칸이면 앞 칸 가운데는 반 칸 치우친다).
            final feet = tileFeet(f);
            final straight = f == (p.x + p.w ~/ 2, p.y + p.h);
            return _Spot(f, _offWall(f, straight ? Offset(b.dx, feet.dy) : feet), anim, 'south');
        }
      }
      final rug = _find(FurnitureRole.rug);
      if (rug != null) return _Spot(_front(rug), _baseOf(rug) - const Offset(0, 16), anim, 'south', onTop: true);
      return _Spot(idle.tile, idle.pos, anim, 'south');
    }
    if (sleeping) {
      final bed = _map.bed();
      if (bed != null && hasAnim(widget.species, widget.stage, 'sleep')) {
        // 몸 가운데를 침대 윗면에 맞춘다. 가로든 세로든 같은 모습으로 눕는다(12-27 사용자: 세로 침대에서 돌리지 않기).
        final (iw, ih) = _artSize(bed);
        final b = _baseOf(bed);
        final at = houseSleepAt(bed);
        final center = Offset(b.dx + (at.dx - 0.5) * iw, b.dy - ih * (1 - at.dy));
        final rig = hasRigFor(widget.species, widget.stage);
        final boxPx = (rig ? rigBox : stageBox) * _ps * (rig ? 1 : 1.3);
        final pos = center + Offset(0, boxPx * 20 / 96);
        return _Spot(_front(bed), pos, 'sleep', 'south', onTop: true, mirror: bed.flipped, over: bed);
      }
      return _Spot(idle.tile, idle.pos, 'sleep', 'south');
    }
    return idle;
  }

  _Spot get _target => _spotFor(widget.activity ?? (widget.sleeping ? null : _idlePlay), widget.sleeping);

  void _maybeWander() {
    final w = widget;
    if (!mounted) return;
    // 같이 사는 펫들은 늘 가끔 돌아다닌다.
    final map = _map;
    for (final b in _buddies) {
      if (b.walker.moving || _rand.nextDouble() < 0.4 || w.sleeping) continue;
      if (!hasAnim(b.buddy.species, b.buddy.stage, 'walk_east')) continue;
      final from = (b.walker.pos.dx ~/ houseTile, (b.walker.pos.dy - 2) ~/ houseTile);
      final to = _nearbyFree(map, from, 5);
      if (to == null) continue;
      final path = map.path(map.walkable(from.$1, from.$2) ? from : map.nearestWalkable(from), to);
      if (path != null) b.walker.path.addAll([for (final s in path) tileFeet(s)]);
    }
    if ((_enterTimer?.isActive ?? false) || _me.moving || _drag != null || !w.showPet || w.activity != null || w.sleeping) return;
    if (w.stage == 0 || !hasAnim(w.species, w.stage, 'walk_east')) return;
    if (_idlePlay != null) return;
    if (_rand.nextDouble() < 0.35) return;
    if (w.interactive && _rand.nextDouble() < 0.25) {
      final kinds = [
        for (final k in const [TaskCategory.study, TaskCategory.exercise, TaskCategory.hobby])
          if (_find(roleFor(k)) != null) k,
      ];
      if (kinds.isNotEmpty) {
        setState(() {
          _picked = null;
          _idlePlay = kinds[_rand.nextInt(kinds.length)];
          _idlePlayUntil = _frame + 30 + 60;
          _go();
        });
        return;
      }
    }
    final to = _nearbyFree(map, _myTile, 4);
    if (to == null) return;
    setState(() {
      _wanderTile = to;
      _go();
    });
  }

  bool _hiddenTile((int, int) t) {
    final f = tileFeet(t);
    return widget.placements.any((p) => _hidesPet(p, f, f.dy + 0.1, busy: false));
  }

  (int, int)? _nearbyFree(HouseMap map, (int, int) from, int r) {
    // 키 큰 가구 바로 뒤(펫이 가려지는 칸)에는 멈춰 서지 않는다. 지나가는 건 괜찮다.
    final free = [
      for (final t in map.freeTiles)
        if ((t.$1 - from.$1).abs() + (t.$2 - from.$2).abs() <= r && t != from && !_hiddenTile(t)) t,
    ];
    if (free.isEmpty) return null;
    return free[_rand.nextInt(free.length)];
  }

  String? _bubbleText(_Spot t) {
    if (widget.bubble == null && widget.bubbleLines.isEmpty && _greet == null) return null;
    if (t.anim == 'sleep' && !_me.moving) return _frame < _sleepTalkUntil ? tr('으음… 5분만 더…') : 'Zzz…';
    if (_frame < _wakeTalkUntil) return tr('하암… 깼다! 조금만 놀자');
    if (_frame < _sulkUntil) return _talk;
    if (_frame < _petUntil) return _talk;
    if (_frame < _greetUntil && _greet != null) return _greet;
    if (_idlePlay != null && widget.activity == null) return idlePlayLine(_idlePlay!.name);
    final lines = widget.bubbleLines;
    if (lines.isEmpty) return widget.bubble;
    final slot = _frame ~/ 100, phase = _frame % 100;
    if (phase >= 70) return null;
    return lines[_lineAt(slot, lines.length)];
  }

  /// 쓰다듬거나 찔렀을 때 고른 말.
  String _talk = '';

  /// 말 차례. 화면을 열면 첫 말은 기분, 그다음은 섞은 차례(늘 같은 앞줄 몇 개만 보이지 않게).
  List<int> _order = const [];
  int _lineAt(int slot, int n) {
    if (slot == 0 || n < 2) return 0;
    if (_order.length != n - 1) _order = [for (var i = 1; i < n; i++) i]..shuffle(_rand);
    final k = (slot - 1) % n;
    return k == n - 1 ? 0 : _order[k];
  }

  bool get _canPlay => widget.interactive && widget.activity == null && !widget.sleeping;

  int _taps = 0;

  final _petHitKey = GlobalKey(debugLabel: 'petHit');

  /// 세상 좌표 w에 걸린 벽 장식(id, 자리). 다짐 액자 포함.
  (String, String)? _wallItemAt(Offset w) {
    for (final e in widget.wall.entries) {
      final s = _slotById(e.key);
      final item = wallItemById(e.value);
      if (s == null || item == null || !widget.rooms.contains(s.room)) continue;
      final hw = (s.garland ? s.span : houseWallWidth(e.value)) / 2;
      final hgt = s.garland ? houseGarlandH + 4 : (item.id == houseWindowId ? houseWindowSize.height + 4 : houseMottoSize.height);
      if (Rect.fromLTRB(s.cx - hw, s.top - 4, s.cx + hw, s.top + hgt).contains(w)) return (e.value, e.key);
    }
    return null;
  }

  bool _onPetArea(Offset global) {
    final b = _petHitKey.currentContext?.findRenderObject() as RenderBox?;
    if (b == null || !b.attached) return false;
    final r = b.localToGlobal(Offset.zero) & b.size;
    return r.inflate(10).contains(global);
  }

  void _onPet() {
    if (widget.interactive && widget.sleeping) {
      SfxPlayer.play(Sfx.tap);
      if (widget.onWake != null) {
        // 깨면 기지개 말 한마디 하고 침대에서 내려온다.
        setState(() => _wakeTalkUntil = _frame + 40);
        widget.onWake!();
      } else {
        setState(() => _sleepTalkUntil = _frame + 25);
      }
      return;
    }
    if (!_canPlay) return;
    if (widget.stage == 0) {
      // 알은 삐지지 않는다. 안에서 대답만 한다.
      SfxPlayer.play(Sfx.poke);
      final lines = eggTapLines(seed: widget.species == Species.sprout);
      setState(() {
        _talk = lines[_taps++ % lines.length];
        _petUntil = _frame + 24;
      });
      return;
    }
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
        _talk = sulkLine;
        _sulkUntil = _frame + 42;
      });
      return;
    }
    SfxPlayer.play(Sfx.poke);
    final lines = petTapLines();
    setState(() {
      // 이어서 쓰다듬는 동안에는 말을 바꾸지 않는다(깜빡이지 않게).
      if (_frame >= _petUntil) _talk = lines[_taps++ % lines.length];
      _petUntil = _frame + 14;
    });
  }

  // ---- 화면 ↔ 집 좌표 ----
  Size _view = Size.zero;
  double? _zoomCur;
  double get _zoom => _zoomCur ?? _zoomWant();

  /// 두 손가락으로 벌리고 오므려 고른 배율(방 맞춤 배율에 곱함). 탭을 옮겨도 유지.
  static double _userZoom = 1.0;
  static const _userZoomMax = 2.6;
  double _pinchStart = 1.0;
  bool _pinching = false;

  /// 보고 있는 방이 통째로 들어오는 확대 배율(방마다 크기가 달라 바뀐다).
  double _zoomWant() {
    if (_view.width == 0) return 1;
    final ov = _overviewRect;
    final fit = math.min(_view.width / ov.width, _view.height / ov.height);
    if (overview) return fit;
    if (_roomMode) {
      // 방이 화면에 꽉 차게(보이는 칸이 화면 폭·높이 중 먼저 닿는 쪽에 맞춤).
      final h = _roomHoleWorld(houseRoomById(_viewRoom ?? startRoomId));
      return math.max(fit, math.min(_view.width / h.width, _view.height / h.height) * _userZoom);
    }
    final c = _cam ?? _camWant();
    var room = houseRoomById(startRoomId);
    final ct = ((c.dx / houseTile).floor(), (c.dy / houseTile).floor());
    for (final r in houseRooms) {
      if (r.hasFloor(ct.$1, ct.$2) || (r.rect.inflate(houseTile / 2).contains(c) && !r.outdoor)) {
        room = r;
        break;
      }
    }
    // 펫 따라가기는 방보다 조금 더 가까이.
    return math.max(fit, _roomFit(room) * (widget.edit ? 1.0 : _userZoom) * (_follow ? 1.3 : 1.0));
  }

  /// 집 전체 보기: 지은 방(+ 상점이면 다음 방 자리)과 현관 앞 길까지.
  Rect get _overviewRect {
    Rect? b;
    for (final r in houseRooms) {
      if (!widget.rooms.contains(r.id)) continue;
      b = b == null ? r.rect : b.expandToInclude(r.rect);
    }
    if (widget.onRoomTap != null) {
      if (houseNextRoom(widget.rooms) case final n? when !n.soon) b = b!.expandToInclude(n.rect);
    }
    final r = b ?? houseRoomById(startRoomId).rect;
    return Rect.fromLTRB(r.left - houseTile * 1.5, r.top - houseTile * 1.5, r.right + houseTile * 1.5, r.bottom + houseTile * 3.5);
  }

  /// 방 하나씩 보기에서 보이는 구멍(화면 좌표): 방 + 둘레 벽 윗면 한 칸 + 앞 문지방·계단.
  Rect _roomHole(HouseRoom r) {
    final w = _roomHoleWorld(r);
    final a = _toScreen(w.topLeft), b = _toScreen(w.bottomRight);
    return Rect.fromPoints(a, b);
  }

  /// 방 하나씩 보기에서 보이는 칸(집 그림 좌표): 방 + 둘레 벽(바깥 벽은 20px) + 앞 문지방·계단.
  Rect _roomHoleWorld(HouseRoom r) => Rect.fromLTRB(r.rect.left - houseTile * 0.6, r.rect.top - houseTile * 0.6,
      r.rect.right + houseTile * 0.6, r.rect.bottom + houseTile * (r.id == startRoomId ? 1.5 : 0.8));

  /// 집 그림 [asset]의 [src] 위치에서 [dst] 크기만큼 잘라 [dst]에 깐다.
  Widget _sample(Rect dst, Offset src, String asset, {Key? key}) {
    final hw = houseCols * houseTile, hh = houseRows * houseTile;
    return Positioned.fromRect(
      key: key,
      rect: dst,
      child: ClipRect(
        child: OverflowBox(
          alignment: Alignment.topLeft,
          minWidth: hw,
          maxWidth: hw,
          minHeight: hh,
          maxHeight: hh,
          child: Transform.translate(
            offset: Offset(-src.dx, -src.dy),
            // 그림을 바꿀 때 새 그림이 읽힐 때까지 옛 그림을 둔다(12-23 사용자: 벽지 미리보기 바꾸면 원래 벽지로 깜빡).
            child: Image.asset(asset, width: hw, height: hh, fit: BoxFit.fill, filterQuality: FilterQuality.none, gaplessPlayback: true),
          ),
        ),
      ),
    );
  }

  /// 방 바닥 그림(기본 바닥이면 지금 집 그림, 아니면 바닥 그림).
  String _floorAsset(int roomId) {
    final fl = houseRoomById(roomId).themeable ? widget.roomFloors[roomId] : null;
    return fl == null || fl == 'basic' ? houseAssetFor(widget.rooms) : houseThemeAsset(fl);
  }

  List<Widget> _doorFloor(HouseDoor d) {
    final r = _doorRect(d);
    final ra = houseRoomById(d.a), rb = houseRoomById(d.b);
    const t = houseTile;
    if (r.width <= t + 0.5) {
      // 옆문(세로 한 칸): 왼쪽 반은 왼쪽 방, 오른쪽 반은 오른쪽 방 바닥.
      final left = ra.rect.center.dx < rb.rect.center.dx ? ra : rb;
      final right = identical(left, ra) ? rb : ra;
      return [
        _sample(Rect.fromLTWH(r.left, r.top, t / 2, r.height), Offset(r.left - t, r.top), _floorAsset(left.id)),
        _sample(Rect.fromLTWH(r.left + t / 2, r.top, t / 2, r.height), Offset(r.left + t, r.top), _floorAsset(right.id)),
        Positioned.fromRect(rect: r, child: const CustomPaint(painter: _DoorSill(across: true))),
      ];
    }
    // 위층으로 가는 통로: 위층 방 바닥이 이어지고, 아래 방과 만나는 곳에 문턱.
    final up = ra.rect.top < rb.rect.top ? ra : rb;
    return [
      _sample(r, Offset(r.left, r.top - r.height), _floorAsset(up.id)),
      Positioned.fromRect(rect: r, child: const CustomPaint(painter: _DoorSill(across: false))),
    ];
  }

  Rect _doorRect(HouseDoor d) {
    final xs = d.tiles.map((t) => t.$1), ys = d.tiles.map((t) => t.$2);
    return Rect.fromLTRB(xs.reduce(math.min) * houseTile, ys.reduce(math.min) * houseTile, (xs.reduce(math.max) + 1) * houseTile,
        (ys.reduce(math.max) + 1) * houseTile);
  }

  double _roomFit(HouseRoom room) {
    final rw = math.min(room.w, _wideRoom);
    return math.min(_view.width / ((rw + 2) * houseTile), _view.height / ((room.h + 2) * houseTile));
  }

  /// 펫이 있는 방 기준, 이 배율 아래로 내리면 집 전체 보기가 된다.
  double get _minUserZoom {
    if (_view.width == 0) return 0.5;
    final ov = _overviewRect;
    final fit = math.min(_view.width / ov.width, _view.height / ov.height);
    final tile = _myTile;
    final room = houseRooms.firstWhere((r) => r.hasFloor(tile.$1, tile.$2), orElse: () => houseRoomById(startRoomId));
    return fit / _roomFit(room);
  }

  Offset _camClamped() {
    final z = _zoom;
    final c = _cam ?? _camWant();
    double clampAxis(double v, double viewLen, double worldLen) {
      final half = viewLen / (2 * z);
      if (worldLen <= half * 2) return worldLen / 2;
      return v.clamp(half, worldLen - half);
    }

    return Offset(clampAxis(c.dx, _view.width, houseW), clampAxis(c.dy, _view.height, houseH));
  }

  Offset _toWorld(Offset local) {
    final z = _zoom;
    final cam = _camClamped();
    return Offset((local.dx - _view.width / 2) / z + cam.dx, (local.dy - _view.height / 2) / z + cam.dy);
  }

  Offset _toScreen(Offset w) {
    final z = _zoom;
    final cam = _camClamped();
    return Offset((w.dx - cam.dx) * z + _view.width / 2, (w.dy - cam.dy) * z + _view.height / 2);
  }

  Offset _globalToWorld(Offset global) {
    final box = context.findRenderObject() as RenderBox;
    return _toWorld(box.globalToLocal(global));
  }

  bool _onLift(Offset global) {
    if (!_canPlay) return false;
    _me.path.clear();
    _idlePlay = null;
    SfxPlayer.play(Sfx.lift);
    setState(() => _drag = _globalToWorld(global));
    return true;
  }

  void _onDragMove(Offset global) {
    if (_drag == null) return;
    setState(() => _drag = _globalToWorld(global));
    _dragThroughDoor();
  }

  /// 방 하나씩 보기에서 펫을 들고 문에 닿으면 문 너머 방에 내려놓는다(화면이 어두워졌다 그 방으로).
  void _dragThroughDoor() {
    final d = _drag;
    if (d == null || !_roomMode || _fadeTo != null) return;
    final feet = d + const Offset(0, 30);
    final here = _viewRoom ?? startRoomId;
    for (final door in houseDoors) {
      if (door.a == door.b || (door.a != here && door.b != here)) continue;
      final other = door.a == here ? door.b : door.a;
      if (!widget.rooms.contains(other)) continue;
      if (!_doorRect(door).inflate(houseTile * 0.3).contains(feet)) continue;
      final otherRoom = houseRoomById(other);
      final to = door.front.where((t) => otherRoom.hasFloor(t.$1, t.$2) && _map.walkable(t.$1, t.$2)).firstOrNull ??
          _map.nearestWalkable(door.front.firstWhere((t) => otherRoom.hasFloor(t.$1, t.$2), orElse: () => otherRoom.middle));
      SfxPlayer.play(Sfx.drop);
      setState(() {
        _wanderTile = to;
        _me.pos = tileFeet(to);
        _goal = _target;
        _drag = null;
        _dropUntil = _frame + 5;
      });
      return;
    }
  }

  void _onDrop() {
    final d = _drag;
    if (d == null) return;
    final map = _map;
    var t = map.nearestWalkable((d.dx ~/ houseTile, (d.dy + 40) ~/ houseTile));
    // 방 하나씩 보기에선 보고 있는 방 안에만 내려놓는다.
    final vr = _roomMode ? houseRoomById(_viewRoom ?? startRoomId) : null;
    if (vr != null && !vr.hasFloor(t.$1, t.$2)) {
      final want = (d.dx ~/ houseTile, (d.dy + 40) ~/ houseTile);
      (int, int)? best;
      var bd = 1 << 30;
      for (var x = vr.left; x <= vr.right; x++) {
        for (var y = vr.floorTop; y <= vr.floorBottom; y++) {
          if (!map.walkable(x, y)) continue;
          final dd = (x - want.$1) * (x - want.$1) + (y - want.$2) * (y - want.$2);
          if (dd < bd) {
            bd = dd;
            best = (x, y);
          }
        }
      }
      if (best != null) t = best;
    }
    SfxPlayer.play(Sfx.drop);
    setState(() {
      _wanderTile = t;
      _me.pos = tileFeet(t);
      _goal = _target;
      _drag = null;
      _dropUntil = _frame + 5;
    });
  }

  /// 전체 보기 ↔ 펫 보기.
  // ---- 두 손가락 확대·축소(제스처 경쟁 없이 손가락 위치를 직접 읽음) ----
  final _pts = <int, Offset>{};
  double? _pinchDist0;

  void _onPinchDown(PointerDownEvent e) {
    _pts[e.pointer] = e.localPosition;
    if (_pts.length == 2 && !widget.edit) _beginPinch();
  }

  void _beginPinch() {
    final v = _pts.values.toList();
    _pinchDist0 = (v[0] - v[1]).distance;
    _pinchStart = overview ? _minUserZoom : _userZoom;
    _pinching = true;
  }

  void _onPinchMove(PointerMoveEvent e) {
    if (!_pts.containsKey(e.pointer)) return;
    _pts[e.pointer] = e.localPosition;
    if (_pts.length != 2 || _pinchDist0 == null || widget.edit) return;
    final v = _pts.values.toList();
    final d = (v[0] - v[1]).distance;
    if (_pinchDist0! < 8) return;
    final want = _pinchStart * d / _pinchDist0!;
    final min = _minUserZoom;
    setState(() {
      // 벌리면 크게, 오므리면 작게. 끝까지 오므리면 집 전체 보기.
      if (want <= min * 0.97) {
        overview = true;
        _userZoom = 1.0;
      } else {
        overview = false;
        _userZoom = want.clamp(math.min(min, 1.0), _userZoomMax);
      }
      _zoomCur = _zoomWant(); // 손가락을 그대로 따라오게 바로 적용
    });
  }

  void _onPinchUp(PointerEvent e) {
    _pts.remove(e.pointer);
    if (_pts.length == 2) {
      _beginPinch();
    } else {
      _pinchDist0 = null;
      _pinching = false;
    }
  }

  void toggleOverview() => setState(() {
        overview = !overview;
        _userZoom = 1.0; // 버튼은 늘 '방 하나 ↔ 집 전체'로 돌아간다
      });

  String? _animOrFallback(String? anim) {
    final sp = widget.species, st = widget.stage;
    if (anim == null) return null;
    if (hasAnim(sp, st, anim)) return anim;
    if ((anim == 'pedal' || anim == 'yoga' || anim == 'punch') && hasAnim(sp, st, 'run')) return 'run';
    return null;
  }

  bool get _arrived => !_me.moving;

  String _rigAsset(_Spot t) {
    final sp = widget.species, st = widget.stage;
    if (_drag != null) return petFacingAsset(sp, st, 'south');
    if (_me.walkAsset(sp, st, _frame) case final walk?) return walk;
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
    // 톡톡 두드리면 알이 더 신나게 흔들린다.
    if (hasAnim(sp, st, 'wobble')) return petAnimFrame(sp, st, 'wobble', _frame < _petUntil ? _frame : _frame ~/ 2);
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

  /// 펫 발밑 둥근 그림자.
  Widget _petShadow(Offset feet, double w) => Positioned(
        left: (feet.dx - w / 2 + 3).roundToDouble(),
        top: (feet.dy - 8).roundToDouble(),
        width: w,
        height: 13,
        child: const IgnorePointer(child: CustomPaint(painter: PetShadowPainter())),
      );

  /// 바닥에 놓인 가구(와 책상 의자) 그림자. 펫이 움직일 때마다 다시 그리지 않게 따로 둔다.
  Widget _furnitureShadows(List<HousePlacement> items) {
    final shadows = <HouseShadow>[], stamp = StringBuffer(widget.rooms.join(','));
    for (final p in items) {
      if (!p.item.flat) {
        final (w, h) = _drawSize(p);
        shadows.add(HouseShadow.of(p.artId, _baseOf(p), w, h, flipped: p.flipped, quarterTurns: p.quarterTurns));
        stamp.write('|${p.itemId},${p.x},${p.y},${p.rot}');
      }
      if (_chairFor(p) case final c?) {
        final (w, h) = houseFurnitureSizes[c.art] ?? (40, 48);
        shadows.add(HouseShadow.of(c.art, c.base, w.toDouble(), h.toDouble(), flipped: c.mirror));
        stamp.write('|${c.art},${c.base.dx},${c.base.dy},${c.mirror}');
      }
    }
    return Positioned.fill(
      key: const Key('furnitureShadows'),
      child: IgnorePointer(
        child: RepaintBoundary(child: CustomPaint(painter: HouseShadowPainter(shadows, houseFloorRects(widget.rooms), '$stamp'))),
      ),
    );
  }

  /// 러그 두께만큼 옅은 그림자.
  Widget _rugShadow(HousePlacement p) {
    final (iw, ih) = _drawSize(p);
    final (ow, oh) = _artSize(p);
    return Positioned(
      left: _baseOf(p).dx - iw / 2 + houseRugShadowOffset.dx,
      top: _baseOf(p).dy - ih + houseRugShadowOffset.dy,
      child: IgnorePointer(
        child: RotatedBox(quarterTurns: p.quarterTurns, child: ArtShadow(asset: houseFurnitureAsset(p.artId), width: ow, height: oh)),
      ),
    );
  }

  /// 벽 장식 그림과 그 뒤 그림자.
  Widget _onWall(String asset, BoxFit fit, Widget art) => Stack(clipBehavior: Clip.none, fit: StackFit.expand, children: [
        Transform.translate(offset: houseWallShadowOffset, child: ArtShadow(asset: asset, fit: fit)),
        art,
      ]);

  /// 뒷벽에 붙여 놓은 가구가 벽에 드리우는 그림자(벽 띠 안에서만).
  Widget? _wallShadow(HousePlacement p) {
    if (p.item.flat || p.quarterTurns != 0) return null;
    HouseRoom? room;
    for (final r in houseRooms) {
      if (widget.rooms.contains(r.id) && p.y == r.floorTop && p.x >= r.x && p.x < r.x + r.w) room = r;
    }
    if (room == null) return null;
    final (w, h) = _artSize(p);
    final band = Rect.fromLTRB(room.rect.left, room.rect.top, room.rect.right, room.floorTop * houseTile);
    Widget img = ArtShadow(asset: houseFurnitureAsset(p.artId), width: w, height: h, alpha: 0.16);
    if (p.flipped) img = Transform.flip(flipX: true, child: img);
    return Positioned.fromRect(
      rect: band,
      child: IgnorePointer(
        child: ClipRect(
          child: Stack(clipBehavior: Clip.none, children: [
            Positioned(left: _baseOf(p).dx - w / 2 - band.left + 5, top: _baseOf(p).dy - h - band.top + 3, child: img),
          ]),
        ),
      ),
    );
  }

  /// 가구를 그리는 자리(그림 아래 가운데). 그림이 차지하는 칸보다 조금 넓은 가구(책장 등)를 방 끝 칸에 놓으면
  /// 옆벽 위로 삐져나오니, 그만큼 방 안쪽으로 밀어 벽에 딱 붙인다(12-27 사용자). 칸·놓기 규칙은 그대로.
  Offset _baseOf(HousePlacement p) {
    final b = p.base, half = _drawSize(p).$1 / 2;
    for (final r in houseRooms) {
      if (p.x < r.x || p.x >= r.x + r.w || p.y < r.y || p.y >= r.y + r.h) continue;
      final lo = r.rect.left + half, hi = r.rect.right - half;
      if (lo > hi) break; // 방보다 넓은 그림은 그대로.
      return Offset(b.dx.clamp(lo, hi), b.dy);
    }
    return b;
  }

  /// 화면에 그려지는 가구 그림 크기(돌린 것 반영).
  /// 펫이 가구 뒤를 지나가며 가려지면 가구를 반쯤 비친다(활동 중·잠잘 때는 그대로).
  bool _hidesPet(HousePlacement p, Offset feet, double petDepth, {required bool busy}) {
    if (!widget.showPet || p.item.flat || p.depth <= petDepth) return false;
    if (_drag == null && busy) return false;
    final (iw, ih) = _drawSize(p);
    final b = _baseOf(p);
    final art = Rect.fromLTWH(b.dx - iw / 2, b.dy - ih, iw.toDouble(), ih.toDouble());
    final body = Rect.fromLTRB(feet.dx - 18, feet.dy - 44, feet.dx + 18, feet.dy - 4);
    final hit = art.intersect(body);
    return hit.width > 0 && hit.height > 0 && hit.width * hit.height > body.width * body.height * 0.35;
  }

  /// 가구마다 조금씩 움직이는 효과. 효과는 그림 크기 비율로 잡아 줄여 그린 그림에도 맞는다.
  Widget _alive(HousePlacement p, Widget img, double ow, double oh) {
    final id = p.itemId;
    final ph = (p.x * 7 + p.y * 13) % 17; // 가구마다 박자를 조금 어긋나게
    final t = _frame + ph;
    final night = !_daylight;
    if (houseSwayItems.contains(id)) {
      final a = 0.035 * math.sin(t * 0.22);
      img = Transform(alignment: Alignment.bottomCenter, transform: Matrix4.skewX(a), child: img);
    }
    final rock = houseRockItems[id];
    if (rock != null) {
      // 흔들의자는 바닥 가운데, 풍선은 끈 끝(아래), 해먹은 가운데를 축으로 천천히 흔들린다.
      final a = rock * math.sin(t * (id == 'balloons' ? 0.14 : 0.2));
      img = Transform.rotate(angle: a, alignment: id == 'hammock' ? Alignment.center : Alignment.bottomCenter, child: img);
    }
    if (id == 'sky_island') img = Transform.translate(offset: Offset(0, 2.0 * math.sin(t * 0.18)), child: img);
    if (!houseFxItems.contains(id)) return img;
    // 책상 위 등불은 앞모습 자리만 안다(옆·뒤는 그대로).
    if (id.startsWith('desk_') && p.artId != id) return img;
    return SizedBox(
      width: ow,
      height: oh,
      child: Stack(clipBehavior: Clip.none, children: [
        img,
        Positioned.fill(child: CustomPaint(painter: _FurnitureFx(id, t, night, ow, oh, front: p.artId.endsWith('_front')))),
      ]),
    );
  }

  /// 그림 크기. 도트 굵기가 섞이지 않게 모든 그림을 1배로 그린다(12-27). 크기를 바꾸려면 그림을 다시 그릴 것.
  (double, double) _artSize(HousePlacement p) {
    final (w, h) = houseFurnitureSizes[p.artId] ?? houseFurnitureSizes[p.itemId] ?? (16, 16);
    return (w.toDouble(), h.toDouble());
  }

  (double, double) _drawSize(HousePlacement p) {
    final (w, h) = _artSize(p);
    return p.quarterTurns.isOdd ? (h, w) : (w, h);
  }

  Widget _furniture(HousePlacement p, {double opacity = 1}) {
    final (iw, ih) = _drawSize(p);
    final (ow, oh) = _artSize(p);
    final b = _baseOf(p);
    final asset = houseFurnitureAsset(p.artId);
    Widget img = Image.asset(
      asset,
      width: ow.toDouble(),
      height: oh.toDouble(),
      fit: BoxFit.fill,
      filterQuality: FilterQuality.none,
    );
    // 살아 있는 가구: 솥 거품·레코드 음표·밤 스탠드 불빛·흔들리는 화분 등(그림 좌표로 그린다).
    if (opacity >= 1) img = _alive(p, img, ow, oh);
    if (p.quarterTurns != 0) img = RotatedBox(quarterTurns: p.quarterTurns, child: img);
    if (p.flipped) img = Transform.flip(flipX: true, child: img);
    if (opacity < 1) img = Opacity(opacity: opacity, child: img);
    if (widget.selected == p.key) {
      img = DecoratedBox(
        decoration: BoxDecoration(boxShadow: [BoxShadow(color: Colors.yellow.withValues(alpha: 0.5), blurRadius: 6)]),
        child: img,
      );
    }
    return Positioned(
      key: ValueKey('hf-${p.key}${opacity < 1 ? '-p' : ''}'),
      left: b.dx - iw / 2,
      top: b.dy - ih,
      child: IgnorePointer(child: img),
    );
  }

  Widget _petBody({
    required Species s,
    required int st,
    required String asset,
    required Offset feet,
    required bool flip,
    double squash = 1,
    double squashX = 1,
    double angle = 0,
    Key? key,
    List<Widget> extras = const [],
  }) {
    final rig = hasRigFor(s, st);
    final boxPx = (rig ? rigBox : stageBox) * petSizeScale(s, st) * (rig ? 1 : 1.3);
    final feetPx = (rig ? rigFeet : _stageFeet) * petSizeScale(s, st) * (rig ? 1 : 1.3);
    return Positioned(
      key: key,
      left: feet.dx - boxPx / 2,
      top: feet.dy - feetPx,
      child: SizedBox(
        width: boxPx,
        height: boxPx,
        child: Stack(clipBehavior: Clip.none, children: [
          IgnorePointer(
            child: Transform.rotate(
              angle: angle,
              alignment: Alignment.topCenter,
              child: Transform.flip(
                flipX: flip,
                child: Transform.scale(
                  scaleY: squash,
                  scaleX: squashX,
                  alignment: Alignment.bottomCenter,
                  child: PixelImage(asset, size: boxPx),
                ),
              ),
            ),
          ),
          ...extras,
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, box) {
      final vw = box.maxWidth;
      final vh = (vw * (336 / 480) + 24) * widget.heightFactor;
      _view = Size(vw, vh);
      // 다시 그릴 때(손가락·걷기 시작·화면 바뀜 등) 움직일 게 있으면 멈춘 틱을 다시 켠다.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _wakeTicker();
      });
      final z = _zoom;
      final cam = _camClamped();
      final t = _goal ?? _target;
      final arrivedSpot = _arrived ? t : null;
      final s = widget.species, st = widget.stage;
      final rig = hasRigFor(s, st);
      final asset = rig ? _rigAsset(arrivedSpot ?? const _Spot((0, 0), Offset.zero, null, 'south')) : petStageAsset(s, st);
      final dropping = _frame < _dropUntil;
      final breathe = _me.moving || (arrivedSpot?.anim != null) || _drag != null ? 1.0 : 1 + 0.03 * math.sin(_frame * math.pi / 9);
      final squash = dropping ? 0.82 + 0.18 * (1 - (_dropUntil - _frame) / 5) : breathe;
      final feet = _drag != null ? _drag! + const Offset(0, 30) : _me.pos - Offset(0, arrivedSpot?.lift ?? 0);

      final pv = widget.preview;
      final items = [
        for (final p in widget.placements)
          if (pv == null || pv.placement.key != p.key) p,
      ];
      final shaded = widget.wallPick ? const <HousePlacement>[] : [...items, if (pv != null) pv.placement];
      final petDepth = _drag != null
          ? 1e9
              : arrivedSpot?.over != null
                  ? math.max(arrivedSpot!.over!.depth + 0.3, _me.pos.dy + 20)
                  : (arrivedSpot?.onTop ?? false)
                      ? _me.pos.dy + 20
                      : _me.pos.dy + 0.1;

      final layers = <(double, Widget)>[
        // 그림자는 러그 위, 가구·펫 아래(러그에 놓아도 그림자가 보이게).
        for (final p in shaded)
          if (p.item.flat) (p.depth - 0.1, _rugShadow(p)) else if (_wallShadow(p) case final ws?) (-1, ws),
        (0, _furnitureShadows(shaded)),
        for (final b in _buddies) (0.5, _petShadow(b.walker.pos, 40)),
        if (widget.showPet && arrivedSpot?.over == null && _drag == null)
          (0.5, _petShadow(_me.pos, 44)),
        for (final p in items)
          if (_chairFor(p) case final c?) (c.base.dy, _chair(c, p.key)),
        // 가구는 늘 불투명. 펫이 뒤로 지나가면 그냥 가려진다(그 칸에 오래 멈춰 서지는 않음).
        // 벽 장식을 거는 동안은 가구를 옅게 해서 뒤에 가린 벽이 보이게 한다.
        for (final p in items) (p.depth, _furniture(p, opacity: widget.wallPick ? 0.4 : 1)),
        for (final b in _buddies)
          (
            b.walker.pos.dy,
            _petBody(
              key: ValueKey(b),
              s: b.buddy.species,
              st: b.buddy.stage,
              feet: b.walker.pos,
              flip: b.walker.moving && b.walker.left,
              asset: _buddyAsset(b),
            ),
          ),
        if (widget.showPet)
          (
            petDepth,
            _petBody(
              key: const ValueKey('pet'),
              s: s,
              st: st,
              asset: asset,
              feet: feet,
              flip: _me.moving ? _me.left : (arrivedSpot?.mirror ?? false),
              squash: squash,
              squashX: dropping ? 2 - squash : 1,
              angle: _drag != null ? 0.18 * math.sin(_frame * math.pi / 4) : 0,
              extras: [
                if (_frame < _petUntil)
                  Positioned(
                    left: rigBox * _ps * 0.42,
                    top: rigBox * _ps * (0.22 - 0.012 * (14 - (_petUntil - _frame))),
                    child: IgnorePointer(
                      child: Icon(Icons.favorite, color: const Color(0xFFFF6F91), size: rigBox * _ps * 0.16),
                    ),
                  ),
                if (widget.interactive)
                  Positioned(
                    key: const Key('petHit'),
                    left: rigBox * _ps * 0.15,
                    top: rigBox * _ps * 0.25,
                    width: rigBox * _ps * 0.7,
                    height: rigBox * _ps * 0.72,
                    child: SizedBox(key: _petHitKey),
                  ),
              ],
            ),
          ),
        if (pv != null) (pv.placement.depth + 0.5, _furniture(pv.placement, opacity: 0.85)),
        // 가구 놓기: 고른 가구를 못 놓는 칸은 빨갛게(가구 위에도 얹어 막힌 걸 알 수 있게).
        if (widget.blockedTiles != null)
          (
            1e8,
            Positioned.fill(
              child: IgnorePointer(
              child: Stack(clipBehavior: Clip.none, children: [
                for (final (tx, ty) in widget.blockedTiles!)
                  Positioned(
                    left: tx * houseTile + 1.0,
                    top: ty * houseTile + 1.0,
                    width: houseTile - 2.0,
                    height: houseTile - 2.0,
                    child: const DecoratedBox(decoration: BoxDecoration(color: Color(0x55E5483A))),
                  ),
              ]),
            ),
            ),
          ),
      ]..sort((a, b) => a.$1.compareTo(b.$1));

      final world = SizedBox(
        width: houseW,
        height: houseH,
        child: Stack(clipBehavior: Clip.none, children: [
          // 바닥·벽·벽 장식은 잘 안 바뀌니 따로 그려 두고, 펫 그림이 바뀔 때마다 다시 그리지 않게 한다.
          Positioned.fill(child: RepaintBoundary(child: Stack(clipBehavior: Clip.none, children: [
          Positioned.fill(
            child: Image.asset(houseAssetFor(widget.rooms), fit: BoxFit.fill, filterQuality: FilterQuality.none),
          ),
          // 벽지(벽 띠)와 바닥은 방마다 따로 바른다.
          for (final r in houseRooms)
            if (r.themeable) ...[
              if (widget.roomThemes[r.id] case final th? when th != 'basic')
                _sample(Rect.fromLTWH(r.rect.left, r.rect.top, r.rect.width, houseWallRows * houseTile), r.rect.topLeft, houseThemeAsset(th),
                    key: Key('roomTheme-${r.id}')),
              if (widget.roomFloors[r.id] case final fl? when fl != 'basic')
                _sample(Rect.fromLTRB(r.rect.left, r.rect.top + houseWallRows * houseTile, r.rect.right, r.rect.bottom),
                    Offset(r.rect.left, r.rect.top + houseWallRows * houseTile), houseThemeAsset(fl),
                    key: Key('roomFloor-${r.id}')),
            ],
          Positioned.fill(
            child: IgnorePointer(child: Image.asset(houseShadeFor(widget.rooms), fit: BoxFit.fill, filterQuality: FilterQuality.none)),
          ),
          // 방 사이 문 바닥: 옆문은 반씩 양쪽 방 바닥, 위층 통로는 위층 방 바닥, 만나는 곳에 문턱.
          // 집 그림자(벽 어둡게) 위에 그려야 통로가 벽 그림자로 얼룩지지 않는다(12-20).
          for (final d in houseDoors)
            if (d.a != d.b && widget.rooms.contains(d.a) && widget.rooms.contains(d.b)) ..._doorFloor(d),
          // 창문 햇빛은 낮(6~18시)에만, 바깥으로 난 벽에 걸린 창문마다(창문을 옮기면 따라간다).
          if (_daylight)
            for (final e in widget.wall.entries)
              if ((_slotById(e.key), wallItemById(e.value)) case (final slot?, final item?)
                  when (item.window || item.id == houseWindowId) && houseSunnyRooms(widget.rooms).contains(slot.room))
                Positioned(
                  left: slot.cx - houseSunbeamOrigin.dx,
                  top: houseRoomById(slot.room).floorTop * houseTile - houseSunbeamOrigin.dy,
                  width: houseSunbeamSize.width,
                  height: houseSunbeamSize.height,
                  child: IgnorePointer(child: Image.asset(houseSunbeamAsset, fit: BoxFit.fill, filterQuality: FilterQuality.none)),
                ),
          for (final e in widget.wall.entries)
            if ((_slotById(e.key), wallItemById(e.value)) case (final slot?, final item?)
                when widget.rooms.contains(slot.room))
              if (slot.garland)
                // 줄 장식: 그림을 여러 번 이어 벽 폭을 꽉 채운다.
                Positioned(
                  key: Key('wallHung-${e.key}'),
                  left: slot.cx - slot.span / 2,
                  top: slot.top,
                  width: slot.span,
                  height: houseGarlandH,
                  child: IgnorePointer(child: _Garland(asset: item.asset, span: slot.span, glow: item.id == 'dec_lights' && !_daylight)),
                )
              else if (item.motto)
                Positioned(
                  key: Key('wallHung-${e.key}'),
                  left: slot.cx - houseMottoSize.width / 2,
                  top: slot.top - 2,
                  width: houseMottoSize.width,
                  height: houseMottoSize.height,
                  child: IgnorePointer(
                    ignoring: widget.edit || widget.wallPick || widget.onMottoTap == null,
                    child: GestureDetector(
                      key: Key('mottoFrame-${e.key}'),
                      onTap: widget.onMottoTap,
                      child: FittedBox(
                        child: SizedBox(width: _mottoW, height: _mottoH, child: _MottoFrame(asset: item.asset, text: widget.motto ?? '', light: item.id == 'motto_chalk')),
                      ),
                    ),
                  ),
                )
              else if (item.id == houseWindowId)
                // 기본 창문은 집 그림에 맞춘 크기로(벽 위쪽에 딱 맞게).
                Positioned(
                  key: Key('wallHung-${e.key}'),
                  left: slot.cx - houseWindowSize.width / 2,
                  top: slot.top + 2,
                  width: houseWindowSize.width,
                  height: houseWindowSize.height,
                  child: IgnorePointer(child: _onWall(_wallArt(item), BoxFit.fill, Image.asset(_wallArt(item), fit: BoxFit.fill, filterQuality: FilterQuality.none))),
                )
              else
                Positioned(
                  key: Key('wallHung-${e.key}'),
                  left: slot.cx - houseWallWidth(item.id) / 2,
                  top: slot.top,
                  width: houseWallWidth(item.id),
                  height: houseWallArt,
                  child: IgnorePointer(
                    child: _onWall(_wallArt(item), BoxFit.contain, Image.asset(_wallArt(item), fit: BoxFit.contain, filterQuality: FilterQuality.none)),
                  ),
                ),
          ]))),
          if (widget.doorPlate case final plate? when plate.isNotEmpty)
            Positioned(
              key: const Key('doorPlate'),
              left: (houseFrontDoor.$1 + 2) * houseTile + 6,
              top: houseFrontDoor.$2 * houseTile + 2,
              width: houseTile * 4,
              height: houseTile - 4,
              child: IgnorePointer(child: _DoorPlate(text: plate)),
            ),
          if (widget.edit || pv != null)
            Positioned.fill(
              child: IgnorePointer(
                child: CustomPaint(
                  painter: _GridPainter(
                    open: widget.rooms,
                    // 끄는 중이면 그 자리, 아니면 고른 가구가 차지한 칸.
                    mark: pv?.placement.tiles.toList() ??
                        [for (final p in widget.placements) if (p.key == widget.selected) ...p.tiles],
                    blocked: widget.blockedTiles ?? const {},
                  ),
                ),
              ),
            ),
          for (final l in layers) l.$2,
          // 벽 장식 걸기: 같은 간격의 고리(줄 장식이면 벽 위쪽 줄 자리)를 보여 주고, 걸 수 있는 곳은 초록(누르면 건다).
          if (widget.wallPick && _wallDragFrom == null)
            for (final slot in _pickMarks())
              if (slot.garland ? slot.span : houseWallWidth(widget.wallPickId ?? '') case final mw)
                Positioned(
                  key: Key('wallSlot-${slot.id}'),
                  left: slot.cx - mw / 2,
                  top: slot.top + 2,
                  width: mw,
                  height: slot.garland ? houseGarlandH - 4 : 48,
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => widget.onWallSlotTap?.call(slot.id),
                    child: CustomPaint(painter: _HookMark(hung: widget.wall[slot.id] == widget.wallPickId, wide: slot.garland)),
                  ),
                ),
          // 벽 장식을 끄는 중: 놓일 자리에 미리 보기(걸 수 있으면 초록, 없으면 빨강 테두리).
          if ((_wallDragFrom, _wallDragTo) case (final from?, final to?))
            if ((_slotById(to), widget.wall[from]) case (final s?, final id?))
              if (s.garland ? s.span : houseWallWidth(id) case final ww)
                Positioned(
                  key: const Key('wallDragGhost'),
                  left: s.cx - ww / 2,
                  top: s.top,
                  width: ww,
                  height: s.garland ? houseGarlandH : (wallItemById(id)!.motto ? houseMottoSize.height : houseWallArt),
                  child: IgnorePointer(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: (houseCanHang({for (final e in widget.wall.entries) if (e.key != from) e.key: e.value}, widget.rooms, id, to)
                                ? const Color(0xFF7BC47F)
                                : const Color(0xFFE85D5D))
                            .withValues(alpha: 0.45),
                        border: Border.all(color: Colors.white, width: 2),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Opacity(opacity: 0.8, child: Image.asset(wallItemById(id)!.asset, fit: BoxFit.contain, filterQuality: FilterQuality.none)),
                    ),
                  ),
                ),
          // 집 넓히기(상점): 다음에 붙일 방 자리를 풀밭 위에 점선으로 보여 준다.
          if (widget.onRoomTap != null)
            if (houseNextRoom(widget.rooms) case final r? when !r.soon)
              Positioned.fromRect(
                key: Key('lockedRoom-${r.id}'),
                rect: r.rect.inflate(houseTile / 2),
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => widget.onRoomTap!(r.id),
                  child: _LockedRoom(room: r, price: widget.roomPrice?.call(r.id)),
                ),
              ),
        ]),
      );

      final petScreen = _toScreen(feet);
      final petBox = rigBox * _ps * z;
      final bubble = widget.showPet ? _bubbleText(arrivedSpot ?? t) : null;

      return SizedBox(
        height: vh,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapUp: widget.onTileTap == null && widget.onWallItemTap == null
              ? null
              : (d) {
                  final w = _toWorld(d.localPosition);
                  // 벽에 걸린 장식을 누르면 그 장식을 고른다(12-22 사용자: 기본 창문을 눌러도 반응이 없음).
                  if (widget.edit && overview && widget.onPickRoom != null) {
                    for (final r in houseRooms) {
                      if (widget.rooms.contains(r.id) && r.rect.contains(w)) return widget.onPickRoom!(r.id);
                    }
                    return;
                  }
                  if (widget.onWallItemTap != null) {
                    final hit = _wallItemAt(w);
                    if (hit != null && !(widget.furnitureFirst?.call(w.dx ~/ houseTile, w.dy ~/ houseTile) ?? false)) {
                      widget.onWallItemTap!(hit.$1, hit.$2);
                      return;
                    }
                  }
                  widget.onTileTap?.call(w.dx ~/ houseTile, w.dy ~/ houseTile);
                },
          onScaleStart: (d) {
            _itemDragging = false;
            _wallDragFrom = null;
            if (d.pointerCount == 1 && widget.wallPick && widget.onWallMove != null) {
              final w = _toWorld(d.localFocalPoint);
              for (final e in widget.wall.entries) {
                if (e.value != widget.wallPickId) continue;
                final s = _slotById(e.key);
                if (s == null) continue;
                final hw = (s.garland ? s.span : houseWallWidth(e.value)) / 2;
                if (Rect.fromLTRB(s.cx - hw, s.top - 4, s.cx + hw, s.top + (s.garland ? houseGarlandH + 4 : houseMottoSize.height)).contains(w)) {
                  setState(() {
                    _wallDragFrom = e.key;
                    _wallDragTo = e.key;
                  });
                  return;
                }
              }
            }
            if (d.pointerCount == 1 && widget.edit && !overview && widget.onItemDragStart != null) {
              final w = _toWorld(d.localFocalPoint);
              _itemDragging = widget.onItemDragStart!(w.dx ~/ houseTile, w.dy ~/ houseTile);
              _itemDragTile = (w.dx ~/ houseTile, w.dy ~/ houseTile);
            }
          },
          onScaleEnd: (d) {
            if (_wallDragFrom case final from?) {
              final to = _wallDragTo;
              setState(() {
                _wallDragFrom = null;
                _wallDragTo = null;
              });
              if (to != null && to != from) widget.onWallMove?.call(from, to);
              return;
            }
            if (_itemDragging) {
              _itemDragging = false;
              final t = _itemDragTile;
              if (t != null) widget.onItemDrag?.call(t.$1, t.$2, true);
            }
            if (widget.edit && !overview) widget.onLook?.call();
          },
          onScaleUpdate: (d) {
            if (_wallDragFrom != null) {
              final w = _toWorld(d.localFocalPoint);
              HouseWallSlot? best;
              var bd = double.infinity;
              final dragId = widget.wall[_wallDragFrom];
              for (final s in _slots) {
                if (!widget.rooms.contains(s.room) || s.id == mottoSlotId) continue;
                if (s.garland != houseGarlandItems.contains(dragId)) continue;
                final r = houseRoomById(s.room);
                if (w.dy < r.y * houseTile - houseTile * 2 || w.dy > r.floorTop * houseTile + houseTile * 2) continue;
                final dd = (s.cx - w.dx).abs() + (w.dy - s.top).abs() * 0.2;
                if (dd < bd) {
                  bd = dd;
                  best = s;
                }
              }
              if (best != null && best.id != _wallDragTo) setState(() => _wallDragTo = best!.id);
              return;
            }
            if (_itemDragging) {
              final w = _toWorld(d.localFocalPoint);
              final t = (w.dx ~/ houseTile, w.dy ~/ houseTile);
              if (t != _itemDragTile) {
                _itemDragTile = t;
                widget.onItemDrag?.call(t.$1, t.$2, false);
              }
              // 화면 가장자리로 끌면 그쪽으로 둘러본다.
              final edge = d.localFocalPoint;
              var dx = 0.0, dy = 0.0;
              if (edge.dx < 30) dx = -6;
              if (edge.dx > vw - 30) dx = 6;
              if (edge.dy < 30) dy = -6;
              if (edge.dy > vh - 30) dy = 6;
              if (dx != 0 || dy != 0) {
                setState(() {
                  final c = _camClamped() + Offset(dx, dy) / z;
                  _editCenter = c;
                  _cam = c;
                });
              }
              return;
            }
            if (d.pointerCount >= 2 && !widget.edit) {
              // 확대·축소는 아래 Listener(_onPinch*)가 맡는다.
            } else if (d.pointerCount >= 2) {
              if (d.scale < 0.8 && !overview) {
                setState(() => overview = true);
              } else if (d.scale > 1.25 && overview) {
                setState(() => overview = false);
              }
            } else if (widget.edit && !overview) {
              setState(() {
                final c = _camClamped() - d.focalPointDelta / z;
                _editCenter = c;
                _cam = c;
              });
            } else if (_free && _drag == null) {
              setState(() {
                final c = _camClamped() - d.focalPointDelta / z;
                _freeCenter = c;
                _cam = c;
              });
            }
          },
          child: Listener(
            behavior: HitTestBehavior.translucent,
            onPointerDown: _onPinchDown,
            onPointerMove: _onPinchMove,
            onPointerUp: _onPinchUp,
            onPointerCancel: _onPinchUp,
            child: ClipRect(
            child: Stack(clipBehavior: Clip.hardEdge, children: [
              Positioned.fill(child: Container(color: const Color(0xFF2A1E1C))),
              // 집 그림 밖(전체 보기 양옆 등)도 풀밭이 이어지게(12-29: 검은 띠가 보였음).
              if (!_roomMode)
                Positioned.fill(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      image: DecorationImage(
                        image: const AssetImage('assets/house/grass.png'),
                        repeat: ImageRepeat.repeat,
                        scale: 32 / houseTile / z,
                        filterQuality: FilterQuality.none,
                      ),
                    ),
                  ),
                ),
              Positioned(
                left: 0,
                top: 0,
                child: Transform(
                  transform: Matrix4.identity()
                    ..translateByDouble(vw / 2 - cam.dx * z, vh / 2 - cam.dy * z, 0, 1)
                    ..scaleByDouble(z, z, 1, 1),
                  // 집 그림은 글자 크기 설정과 상관없이 그대로 두고(팻말·액자 글이 잘려서), 화면 읽어 주기에는
                  // 그림 수십 장 대신 '○○네 집' 하나로 알린다.
                  child: MediaQuery.withNoTextScaling(child: widget.interactive && widget.showPet ? ExcludeSemantics(child: world) : world),
                ),
              ),
              if (widget.skyClock != null) Positioned.fill(child: RoomTint(clock: widget.skyClock!, lightsOn: !widget.sleeping || widget.activity != null)),
              // 방 하나씩 보기: 지금 방(벽 윗면·앞 문지방까지) 밖은 가린다.
              if (_roomMode)
                Positioned.fill(
                  child: IgnorePointer(
                    child: CustomPaint(painter: _RoomMask(_roomHole(houseRoomById(_viewRoom ?? startRoomId)), const Color(0xFF2A1E1C))),
                  ),
                ),
              if (_fade > 0)
                Positioned.fill(child: IgnorePointer(child: ColoredBox(color: Color.fromRGBO(20, 14, 12, _fade.clamp(0.0, 1.0))))),
              if (bubble != null)
                Positioned(
                  left: _bubbleLeft(bubble, petScreen.dx, vw),
                  top: math.max(4, petScreen.dy - petBox * 0.62),
                  child: FractionalTranslation(
                    translation: const Offset(0, -1),
                    child: _Bubble(
                      text: bubble,
                      tailX: (petScreen.dx - _bubbleLeft(bubble, petScreen.dx, vw)).clamp(10.0, _bubbleWidth(bubble) - 10),
                    ),
                  ),
                ),
              if (_frame < _sulkUntil && widget.bubble == null)
                Positioned(
                  key: const Key('sulkBubble'),
                  left: petScreen.dx + petBox * 0.1,
                  top: petScreen.dy - petBox * 0.9,
                  child: IgnorePointer(child: MediaQuery.withNoTextScaling(child: const _SulkBubble(size: 12))),
                ),
              if (widget.onCamMode != null && widget.showPet && !widget.edit)
                Positioned(
                  right: 8,
                  bottom: 60,
                  child: _RoundButton(
                    key: const Key('houseCam'),
                    icon: switch (widget.camMode) {
                      'follow' => Icons.pets,
                      'free' => Icons.open_with,
                      _ => Icons.meeting_room_outlined,
                    },
                    label: tr('보기 바꾸기'),
                    onTap: _nextCam,
                  ),
                ),
              if (_camToast case final t?)
                Positioned(
                  left: 0,
                  right: 0,
                  top: 10,
                  child: IgnorePointer(
                    child: Center(
                      child: Container(
                        key: const Key('houseCamToast'),
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                        decoration: BoxDecoration(color: const Color(0xE62A1E1C), borderRadius: BorderRadius.circular(14)),
                        child: Text(t, style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w700)),
                      ),
                    ),
                  ),
                ),
              if (widget.showPet || widget.edit || widget.onRoomTap != null)
              Positioned(
                right: 8,
                bottom: 8,
                child: _RoundButton(
                  key: const Key('houseOverview'),
                  icon: overview ? Icons.zoom_in : Icons.zoom_out_map,
                  label: overview ? tr('가까이 보기') : tr('집 전체 보기'),
                  onTap: toggleOverview,
                ),
              ),
              if (widget.interactive && widget.showPet)
                Positioned.fill(
                  child: Semantics(
                    label: widget.doorPlate ?? tr('펫'),
                    hint: tr('쓰다듬기'),
                    onTap: _onPet,
                    child: RawGestureDetector(
                    behavior: HitTestBehavior.translucent,
                    gestures: {
                      _PetGrab: GestureRecognizerFactoryWithHandlers<_PetGrab>(
                        () => _PetGrab(),
                        (g) => g
                          ..allow = ((p) => (_canPlay || (widget.interactive && widget.sleeping && widget.activity == null)) && _onPetArea(p))
                          ..onTap = _onPet
                          ..onLift = _onLift
                          ..onMove = _onDragMove
                          ..onDrop = _onDrop,
                      ),
                    },
                  ),
                  ),
                ),
            ]),
          ),
          ),
        ),
      );
    });
  }

  String _buddyAsset(_BuddyState b) {
    final s = b.buddy.species, st = b.buddy.stage;
    if (!hasRigFor(s, st)) return petStageAsset(s, st);
    if (b.walker.walkAsset(s, st, _frame) case final walk?) return walk;
    if (widget.sleeping && hasAnim(s, st, 'sleep')) return petAnimFrame(s, st, 'sleep', (_frame + b.phase) ~/ 2);
    if (hasAnim(s, st, 'wobble')) return petAnimFrame(s, st, 'wobble', (_frame + b.phase) ~/ 2);
    final cycle = (_frame + b.phase) % 66;
    if (hasAnim(s, st, 'rest') && cycle < animFrames(s, st, 'rest')) return petAnimFrame(s, st, 'rest', cycle);
    return petFacingAsset(s, st, 'south');
  }
}

class _LockedRoom extends StatelessWidget {
  const _LockedRoom({required this.room, this.price});
  final HouseRoom room;
  final int? price;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: _DashedBox(),
      child: Center(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          decoration: BoxDecoration(
            color: const Color(0xFFFFF6E2),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: const Color(0xFF2A1712), width: 3),
          ),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text(tr('+ 방 붙이기'), style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800, color: Color(0xFF2A1712), height: 1.2)),
            if (price != null)
              Text(tr('씨앗 {p0}', {'p0': commas(price!)}), style: const TextStyle(fontSize: 20, color: Color(0xFF7A4A2E), height: 1.3)),
          ]),
        ),
      ),
    );
  }
}

class _DashedBox extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final r = Offset.zero & size;
    canvas.drawRRect(RRect.fromRectAndRadius(r.deflate(4), const Radius.circular(16)), Paint()..color = const Color(0x40FFF6E2));
    final p = Paint()
      ..color = const Color(0xFFFFF6E2)
      ..strokeWidth = 6
      ..style = PaintingStyle.stroke;
    const dash = 22.0, gap = 14.0;
    void line(Offset a, Offset b) {
      final len = (b - a).distance;
      final dir = (b - a) / len;
      for (var t = 0.0; t < len; t += dash + gap) {
        canvas.drawLine(a + dir * t, a + dir * math.min(t + dash, len), p);
      }
    }

    final q = r.deflate(6);
    line(q.topLeft, q.topRight);
    line(q.topRight, q.bottomRight);
    line(q.bottomRight, q.bottomLeft);
    line(q.bottomLeft, q.topLeft);
  }

  @override
  bool shouldRepaint(_DashedBox o) => false;
}

/// 이보다 넓은 방(앞마당)은 다 맞추지 않고 펫을 따라간다.
const _wideRoom = 16;

class _GridPainter extends CustomPainter {
  _GridPainter({required this.open, required this.mark, required this.blocked});
  final Set<int> open;
  final List<(int, int)> mark;

  /// 다른 가구가 차지했거나 문 앞이라 못 쓰는 칸(표시한 칸 중 여기 든 칸은 빨갛게).
  final Set<(int, int)> blocked;

  @override
  void paint(Canvas canvas, Size size) {
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.5
      ..color = Colors.white.withValues(alpha: 0.35);
    for (final r in houseRooms) {
      if (!open.contains(r.id)) continue;
      for (var x = r.left; x <= r.right; x++) {
        for (var y = r.floorTop; y <= r.floorBottom; y++) {
          if (!r.hasFloor(x, y)) continue;
          canvas.drawRect(Rect.fromLTWH(x * houseTile, y * houseTile, houseTile, houseTile), line);
        }
      }
    }
    final good = Paint()..color = const Color(0xFF7BC47F).withValues(alpha: 0.55);
    final bad = Paint()..color = const Color(0xFFE85D5D).withValues(alpha: 0.7);
    final edge = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5
      ..color = Colors.white.withValues(alpha: 0.9);
    for (final (x, y) in mark) {
      final floor = houseRooms.any((r) => open.contains(r.id) && r.hasFloor(x, y));
      final r = Rect.fromLTWH(x * houseTile, y * houseTile, houseTile, houseTile);
      canvas.drawRect(r, !floor || blocked.contains((x, y)) ? bad : good);
      canvas.drawRect(r.deflate(1), edge);
    }
  }

  @override
  bool shouldRepaint(_GridPainter o) => o.mark.toString() != mark.toString() || o.open.length != open.length || o.blocked.length != blocked.length;
}

/// 바깥 화면: 집 겉모습(지은 방만큼 넓어짐)과 마당. 펫과 친구들이 마당을 거닐고, 현관문을 누르면 들어간다.
class _RoundButton extends StatelessWidget {
  const _RoundButton({super.key, required this.icon, required this.label, required this.onTap});
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: const Color(0xFFFFFDF5),
      shape: const CircleBorder(side: BorderSide(color: inkColor, width: 2)),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: Padding(padding: const EdgeInsets.all(7), child: Icon(icon, size: 20, color: inkColor, semanticLabel: label)),
      ),
    );
  }
}

/// 가훈 액자 크기(집 그림 좌표).
const _mottoW = 112.0, _mottoH = 72.0;

/// 벽에 걸린 가훈 액자: 그림 가운데 종이에 목표 글을 쓴다.
class _MottoFrame extends StatelessWidget {
  const _MottoFrame({required this.asset, required this.text, this.light = false});
  final String asset, text;

  /// 칠판처럼 바탕이 어두우면 글씨를 밝게.
  final bool light;

  /// 한글 한 자 = 1, 로마자·숫자 = 0.6으로 센 길이(글자 크기 고르기용).
  double get _w => text.runes.fold(0.0, (a, r) => a + (r >= 0xAC00 && r <= 0xD7A3 ? 1 : 0.6));

  @override
  Widget build(BuildContext context) {
    return Stack(clipBehavior: Clip.none, fit: StackFit.expand, children: [
      Transform.translate(offset: houseWallShadowOffset, child: ArtShadow(asset: asset)),
      Image.asset(asset, fit: BoxFit.fill, filterQuality: FilterQuality.none),
      Padding(
        padding: const EdgeInsets.fromLTRB(15, 13, 15, 11),
        child: Center(
          child: Text(
            // 한국어 낱말이 중간에서 끊기지 않게 글자 사이를 붙인다.
            text.isEmpty ? tr('다짐') : text.split(' ').map((w) => w.characters.join('\u2060')).join(' '),
            // 낱말을 안 끊으니 20자 다짐은 두 줄에 안 들어갈 때가 많다 → 세 줄까지(12-24 점검).
            maxLines: _w <= 10 ? 2 : 3,
            textAlign: TextAlign.center,
            overflow: TextOverflow.ellipsis,
            // 짧으면 크게, 길면 세 줄에 들어가게 조금 작게.
            style: TextStyle(fontSize: _w <= 10 ? 12.5 : (_w <= 14 ? 11 : (_w <= 20 ? 9.5 : 8.5)), height: 1.15, color: light ? const Color(0xFFF6F2E4) : const Color(0xFF4A2A10), fontWeight: FontWeight.w700),
          ),
        ),
      ),
    ]);
  }
}

class _Bubble extends StatelessWidget {
  const _Bubble({required this.text, this.tailX = 16});
  final String text;

  /// 꼬리 끝의 가로 위치(말풍선 왼쪽에서). 펫 머리를 가리킨다.
  final double tailX;

  static const _fill = Color(0xFFFFFBEF);
  static const _line = Color(0xFF5A3A2A);
  static const _style = TextStyle(fontFamily: 'GowunDodum', fontSize: 11.5, height: 1.25, color: _line, fontWeight: FontWeight.w600);
  static const _maxText = 156.0; // 안쪽 글자 폭 최대(테두리·여백 빼고)
  static final _widths = <String, double>{};

  /// 실제 글자를 재서 말풍선 바깥 폭을 구한다(꼬리 위치·화면 안쪽 맞추기에 씀).
  static double widthFor(String text) => _widths.putIfAbsent(text, () {
        final tp = TextPainter(
          text: TextSpan(text: bubbleLines(text), style: _style),
          textDirection: TextDirection.ltr,
          maxLines: 3, // 긴 말(영어)은 세 줄까지
          textWidthBasis: TextWidthBasis.longestLine,
        )..layout(maxWidth: _maxText);
        return tp.width.ceilToDouble() + 24; // 여백 10+10, 테두리 2+2
      });

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      // 집 그림처럼 기기 글자 크기를 안 따른다. 글만 커지면 잰 폭과 어긋나 세 줄 뒤가 잘렸다(1-2 점검).
      child: MediaQuery.withNoTextScaling(child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        Container(
          constraints: const BoxConstraints(maxWidth: _maxText + 24),
          padding: const EdgeInsets.fromLTRB(10, 5, 10, 6),
          decoration: BoxDecoration(
            color: _fill,
            border: Border.all(color: _line, width: 2),
            borderRadius: BorderRadius.circular(9),
            boxShadow: const [BoxShadow(color: Color(0x33000000), offset: Offset(0, 2), blurRadius: 0)],
          ),
          // 줄이 바뀌어도 가장 긴 줄만큼만 넓게(기본값은 최대 폭을 다 차지해 말풍선이 쓸데없이 커짐).
          child: Text(bubbleLines(text),
              maxLines: 3, // 긴 말(영어)은 세 줄까지
              overflow: TextOverflow.ellipsis,
              textWidthBasis: TextWidthBasis.longestLine,
              style: _style),
        ),
        Transform.translate(
          offset: Offset(tailX - 7, -2),
          child: const CustomPaint(size: Size(14, 8), painter: _TailPainter(_fill, _line)),
        ),
      ])),
    );
  }
}

class _TailPainter extends CustomPainter {
  const _TailPainter(this.fill, this.line);
  final Color fill, line;
  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..moveTo(0, 0)
      ..lineTo(size.width * 0.35, size.height)
      ..lineTo(size.width, 0)
      ..close();
    canvas.drawPath(path, Paint()..color = fill);
    final edge = Path()
      ..moveTo(0, 0)
      ..lineTo(size.width * 0.35, size.height)
      ..lineTo(size.width, 0);
    canvas.drawPath(edge, Paint()
      ..color = line
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeJoin = StrokeJoin.round);
  }

  @override
  bool shouldRepaint(_TailPainter old) => false;
}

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

/// 펫 위에 닿은 손가락을 곧바로 차지하는 제스처(room_stage 와 같음).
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

/// 현관 옆 나무 팻말(목표).
class _DoorPlate extends StatelessWidget {
  const _DoorPlate({required this.text});
  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 3),
      decoration: BoxDecoration(
        color: const Color(0xFFE9C08A),
        borderRadius: BorderRadius.circular(3),
        border: Border.all(color: const Color(0xFF5B3524), width: 1.5),
        boxShadow: const [BoxShadow(color: Color(0x66000000), offset: Offset(0, 2))],
      ),
      alignment: Alignment.center,
      child: Text(text,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 11, height: 1.05, color: Color(0xFF3B2418), fontWeight: FontWeight.w600)),
    );
  }
}

/// 구멍 하나만 남기고 둘레를 칠한다(방 하나씩 보기).
class _RoomMask extends CustomPainter {
  const _RoomMask(this.hole, this.color);
  final Rect hole;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..fillType = PathFillType.evenOdd
      ..addRect(Offset.zero & size)
      ..addRRect(RRect.fromRectAndRadius(hole, const Radius.circular(6)));
    canvas.drawPath(path, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_RoomMask old) => old.hole != hole || old.color != color;
}

/// 흔들리는 화분·나무.
const houseSwayItems = {'plant', 'monstera', 'palm', 'sunflower', 'tomato', 'flower_shelf', 'mushrooms'};

/// 따로 그리는 움직임이 있는 가구.
const houseFxItems = {'cauldron', 'record', 'lamp', 'treasure', 'mushrooms', 'sky_island', 'aquarium', 'fireplace', 'grandfather_clock', 'piano', 'lava_lamp', 'moon_lamp', 'shower', 'fountain', 'bread_oven', 'carousel_box', 'arc_lamp', 'red_lantern', 'planet_lamp', 'jelly_lamp', 'igloo_lamp', 'xmas_tree', 'pond_basin', 'koi_bowl', 'desk_wood', 'desk_pink', 'desk_log', 'desk_wizard'};

/// 바닥을 축으로 앞뒤로 흔들리는 가구(흔들의자·해먹·풍선).
const houseRockItems = {'rocking_chair': 0.05, 'hammock': 0.035, 'balloons': 0.06};

/// 가구 위에 얹는 작은 움직임(도트 느낌으로 네모 점만 쓴다). 좌표는 그림 원본 크기 비율.
const _clockGlass = Color(0xFF292330);

class _FurnitureFx extends CustomPainter {
  _FurnitureFx(this.id, this.t, this.night, this.w, this.h, {this.front = false});
  final bool front;
  final String id;
  final int t;
  final bool night;
  final double w, h;

  void _dot(Canvas c, double x, double y, double s, Color col) =>
      c.drawRect(Rect.fromLTWH(x.roundToDouble(), y.roundToDouble(), s, s), Paint()..color = col);

  void _glow(Canvas c, Offset at, double r, Color col) {
    c.drawCircle(
      at,
      r,
      Paint()
        ..shader = RadialGradient(colors: [col, col.withValues(alpha: 0)]).createShader(Rect.fromCircle(center: at, radius: r))
        ..blendMode = BlendMode.plus,
    );
  }

  /// 아래에서 위로 떠오르는 것(거품·음표·불씨) 한 개의 위치: 0..1 진행.
  double _life(int i, int period) => ((t + i * period ~/ 3) % period) / period;

  @override
  void paint(Canvas c, Size size) {
    final sx = w / _base.width, sy = h / _base.height;
    c.save();
    c.scale(sx, sy);
    switch (id) {
      case 'cauldron':
        // 초록 거품이 보글보글 올라와 톡 터진다.
        for (var i = 0; i < 4; i++) {
          final l = _life(i, 22);
          final x = 14.0 + i * 10 + 2 * math.sin((t + i * 5) * 0.4);
          final y = 10 - l * 30;
          final s = l > 0.85 ? 4.0 : (l < 0.15 ? 2.0 : 3.0);
          _dot(c, x, y, s, Color.fromRGBO(140, 255, 120, l > 0.85 ? 0.4 : 0.95));
          _dot(c, x + 1, y, 1, const Color(0xFFE8FFD8));
        }
        _glow(c, const Offset(31, 12), 24, Color.fromRGBO(110, 255, 90, 0.22 + 0.06 * math.sin(t * 0.3)));
      case 'record':
        // 레코드가 돌며 음표가 둥실.
        final a = t * 0.6;
        c.drawLine(Offset(20 + 5 * math.cos(a), 8 + 2 * math.sin(a)), Offset(20 - 5 * math.cos(a), 8 - 2 * math.sin(a)),
            Paint()..color = const Color(0x88FFFFFF)..strokeWidth = 1);
        for (var i = 0; i < 2; i++) {
          final l = _life(i, 30);
          final x = 26.0 + i * 8 + 4 * math.sin((t + i * 9) * 0.2);
          final y = 2 - l * 26;
          final col = Color.fromRGBO(70, 50, 120, (1 - l) * 0.9);
          _dot(c, x, y, 3, col);
          c.drawRect(Rect.fromLTWH(x + 2, y - 6, 1, 6), Paint()..color = col);
          c.drawRect(Rect.fromLTWH(x + 2, y - 6, 3, 1), Paint()..color = col);
        }
      case 'lamp':
        if (night) {
          _glow(c, const Offset(20, 16), 64, const Color(0x88FFD36A));
          _glow(c, const Offset(20, 112), 40, const Color(0x55FFC850)); // 바닥에 떨어진 불빛
        }
      case 'arc_lamp':
        if (night) {
          _glow(c, const Offset(32, 40), 66, const Color(0x88FFD08A));
          _glow(c, const Offset(32, 108), 38, const Color(0x44FFC070));
        }
      case 'red_lantern':
        if (night) _glow(c, const Offset(16, 32), 46 + 2 * math.sin(t * 0.21), const Color(0x99FF6A3A));
      case 'planet_lamp':
        if (night) _glow(c, const Offset(24, 15), 38 + 2 * math.sin(t * 0.13), const Color(0x88C79BFF));
      case 'jelly_lamp':
        // 해파리가 천천히 빛났다 옅어졌다.
        if (night) _glow(c, const Offset(21, 16), 40, Color.fromRGBO(255, 130, 170, 0.45 + 0.12 * math.sin(t * 0.12)));
      case 'igloo_lamp':
        if (night) {
          _glow(c, const Offset(20, 18), 34, const Color(0x55FFB84A));
          _glow(c, const Offset(20, 28), 16 + math.sin(t * 0.5), const Color(0x99FFE08A));
        }
      case 'xmas_tree':
        // 꼬마전구가 차례로 반짝이고, 밤엔 별과 나무가 은은히 빛난다.
        if (night) {
          _glow(c, const Offset(35, 5), 22, const Color(0x88FFE28A));
          _glow(c, const Offset(35, 42), 46, const Color(0x33FFD070));
        }
        const bulbs = [(29, 23), (42, 24), (21, 37), (28, 42), (39, 47), (47, 45), (16, 55), (34, 62), (46, 58), (53, 50)];
        for (var i = 0; i < bulbs.length; i++) {
          if ((t ~/ 5 + i) % 3 != 0) continue;
          final (x, y) = bulbs[i];
          final p = Paint()..color = const Color(0xFFFFFBD8);
          c.drawRect(Rect.fromLTWH(x - 1.0, y.toDouble(), 3, 1), p);
          c.drawRect(Rect.fromLTWH(x.toDouble(), y - 1.0, 1, 3), p);
        }
      case 'pond_basin' || 'koi_bowl':
        // 물결이 한 군데씩 동그랗게 번진다.
        final pond = id == 'pond_basin';
        final spots = pond ? const [(47, 24), (24, 26), (52, 40), (36, 41)] : const [(17, 13), (30, 22), (38, 15)];
        const period = 34;
        final (sx0, sy0) = spots[(t ~/ period) % spots.length];
        final l = (t % period) / period;
        final rw = (pond ? 4 : 2) + l * (pond ? 9 : 6);
        c.drawOval(
            Rect.fromCenter(center: Offset(sx0.toDouble(), sy0.toDouble()), width: rw * 2, height: rw),
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = 1
              ..color = Color.fromRGBO(220, 250, 255, 0.7 * (1 - l)));
      case 'desk_wood':
        if (night) {
          _glow(c, const Offset(24, 13), 30, const Color(0x88FFD890));
          _glow(c, const Offset(30, 24), 26, const Color(0x44FFD080));
        }
      case 'desk_pink':
        if (night) _glow(c, const Offset(21, 8), 30, const Color(0x77FFD8B0));
      case 'desk_log':
        // 촛불이 살랑인다.
        _glow(c, const Offset(21, 3), (night ? 28 : 9) + math.sin(t * 0.8), Color.fromRGBO(255, 190, 90, night ? 0.5 : 0.3));
        _dot(c, 21 + (math.sin(t * 0.7) > 0.3 ? 1.0 : 0.0), 1, 1, const Color(0xFFFFF3B0));
      case 'desk_wizard':
        _glow(c, const Offset(28, 6), (night ? 26 : 13) + 2 * math.sin(t * 0.2), Color.fromRGBO(130, 170, 255, night ? 0.55 : 0.28));
      case 'fireplace':
        // 난로 창 안 불길이 일렁이고, 밤엔 둘레가 따뜻하게 밝다.
        _glow(c, const Offset(30, 56), (night ? 30 : 18) + 3 * math.sin(t * 0.7), Color.fromRGBO(255, 150, 60, night ? 0.5 : 0.28));
        for (var i = 0; i < 4; i++) {
          final l = _life(i, 10);
          _dot(c, 24.0 + i * 4 + 2 * math.sin((t + i * 3) * 0.9), 61 - l * 10, 2, Color.fromRGBO(255, 220, 110, 1 - l));
        }
      case 'treasure':
        for (var i = 0; i < 3; i++) {
          final k = (t + i * 7) % 21;
          if (k > 6) continue;
          final x = 22.0 + ((i * 17 + (t ~/ 21) * 11) % 28), y = 26.0 + ((i * 5 + (t ~/ 21) * 3) % 8);
          final r = k < 3 ? k + 1.0 : 7.0 - k;
          final p = Paint()..color = const Color(0xFFFFF6C0);
          c.drawRect(Rect.fromLTWH(x - r, y, r * 2 + 1, 1), p);
          c.drawRect(Rect.fromLTWH(x, y - r, 1, r * 2 + 1), p);
        }
      case 'mushrooms':
        if (night) {
          for (final (x, y) in const [(30.0, 18.0), (52.0, 14.0), (16.0, 52.0), (66.0, 60.0)]) {
            _glow(c, Offset(x, y), 10 + 2 * math.sin(t * 0.25 + x), const Color(0x55FFE9A0));
          }
        }
      case 'sky_island':
        // 폭포 물줄기가 흘러내린다.
        for (var i = 0; i < 3; i++) {
          final l = _life(i, 12);
          _dot(c, 46.0 + i * 2, 50 + l * 38, 1, Color.fromRGBO(255, 255, 255, 0.9 - l * 0.6));
        }
      case 'aquarium':
        // 물고기는 그림 그대로 두고(사용자 12-19), 작은 거품만 가끔 오른다.
        for (var i = 0; i < 2; i++) {
          final l = _life(i, 26);
          _dot(c, 18.0 + i * 16, 34 - l * 22, 1, Color.fromRGBO(235, 250, 255, 0.85 - l * 0.6));
        }
      case 'grandfather_clock':
        // 추가 똑딱똑딱 흔들린다.
        final a = 0.35 * math.sin(t * 0.52);
        // 그림에 그려진 멈춘 추는 유리색으로 덮고 그 위에 흔들리는 추를 그린다.
        c.drawRect(front ? const Rect.fromLTWH(14, 53, 20, 27) : const Rect.fromLTWH(20, 50, 16, 27), Paint()..color = _clockGlass);
        final top = front ? const Offset(24, 54) : const Offset(28, 51);
        final bob = top + Offset(math.sin(a) * 17, math.cos(a) * 17);
        c.drawLine(top, bob, Paint()..color = const Color(0xFF8A6A2A)..strokeWidth = 1.5);
        c.drawCircle(bob, 4, Paint()..color = const Color(0xFFE8B83A));
        c.drawCircle(bob, 4, Paint()..color = const Color(0xFF6A4A1A)..style = PaintingStyle.stroke..strokeWidth = 1);
      case 'piano':
        for (var i = 0; i < 2; i++) {
          final l = _life(i, 34);
          final x = _base.width * (0.35 + i * 0.3) + 4 * math.sin((t + i * 9) * 0.2);
          final y = 8 - l * 24;
          final col = Color.fromRGBO(70, 50, 120, (1 - l) * 0.8);
          _dot(c, x, y, 3, col);
          c.drawRect(Rect.fromLTWH(x + 2, y - 6, 1, 6), Paint()..color = col);
        }
      case 'lava_lamp':
        // 유리 안 분홍 방울이 천천히 오르내리고, 밤엔 은은하게 빛난다.
        for (var i = 0; i < 3; i++) {
          final l = (math.sin((t + i * 23) * 0.07) + 1) / 2;
          final x = 10.0 + i * 5 + 2 * math.sin((t + i * 11) * 0.05);
          final y = 30 - l * 22;
          c.drawCircle(Offset(x, y), 2.5 + (i % 2), Paint()..color = const Color(0xFFFF4FA8));
          _dot(c, x - 1, y - 2, 1, const Color(0xFFFFB8DC));
        }
        _glow(c, const Offset(16, 20), night ? 30 : 16, Color.fromRGBO(255, 90, 180, night ? 0.45 : 0.18));
      case 'moon_lamp':
        if (night) {
          _glow(c, const Offset(17, 16), 34 + 2 * math.sin(t * 0.15), const Color(0x77FFE28A));
        } else {
          _glow(c, const Offset(17, 16), 14, const Color(0x22FFE28A));
        }
        // 달 위에 작은 반짝임이 가끔.
        final k = t % 40;
        if (k < 6) {
          final r = k < 3 ? k + 1.0 : 6.0 - k;
          final p = Paint()..color = const Color(0xFFFFFBE0);
          c.drawRect(Rect.fromLTWH(24 - r, 9, r * 2 + 1, 1), p);
          c.drawRect(Rect.fromLTWH(24, 9 - r, 1, r * 2 + 1), p);
        }
      case 'shower':
        // 물이 틀어졌다 잠겼다 한다: 물줄기 방울과 김.
        final on = (t % 160) < 100;
        if (on) {
          for (var i = 0; i < 6; i++) {
            final l = _life(i, 9);
            final x = 23.0 + (i % 3) * 3 + (i ~/ 3) * 1.5;
            _dot(c, x, 18 + l * 52, 1, Color.fromRGBO(255, 255, 255, 0.95 - l * 0.4));
          }
          for (var i = 0; i < 3; i++) {
            final l = _life(i, 40);
            c.drawCircle(Offset(19.0 + i * 8 + 4 * math.sin((t + i * 7) * 0.1), 60 - l * 40), 4 + l * 4,
                Paint()..color = Color.fromRGBO(255, 255, 255, 0.25 * (1 - l)));
          }
        }
      case 'fountain':
        // 꼭대기에서 물방울이 퐁퐁 떨어지고 물그릇에 물결이 반짝인다.
        for (var i = 0; i < 4; i++) {
          final l = _life(i, 14);
          final side = i.isEven ? -1.0 : 1.0;
          final x = 20 + side * l * 10;
          final y = 9 - 8 * l + 26 * l * l;
          _dot(c, x, y, 1, Color.fromRGBO(200, 240, 255, 1 - l * 0.5));
        }
        for (var i = 0; i < 2; i++) {
          final k = (t + i * 13) % 26;
          if (k > 8) continue;
          final x = 10.0 + ((i * 17 + (t ~/ 26) * 7) % 20), y = 26.0 + ((i * 3 + (t ~/ 26)) % 4);
          c.drawRect(Rect.fromLTWH(x, y, 3, 1), Paint()..color = const Color(0xCCFFFFFF));
        }
      case 'bread_oven':
        // 화덕 불이 일렁이고, 빵 위로 따끈한 김이 오른다.
        _glow(c, const Offset(22, 50), (night ? 22 : 14) + 3 * math.sin(t * 0.7), Color.fromRGBO(255, 150, 60, night ? 0.5 : 0.3));
        for (var i = 0; i < 3; i++) {
          final l = _life(i, 10);
          _dot(c, 18.0 + i * 4 + 2 * math.sin((t + i * 3) * 0.9), 52 - l * 8, 1, Color.fromRGBO(255, 220, 110, 1 - l));
        }
        for (var i = 0; i < 2; i++) {
          final l = _life(i, 46);
          final x = 16.0 + i * 16 + 3 * math.sin((t + i * 10) * 0.12);
          c.drawRect(Rect.fromLTWH(x, 6 - l * 16, 2, 4), Paint()..color = Color.fromRGBO(255, 255, 255, 0.55 * (1 - l)));
        }
      case 'carousel_box':
        // 오르골이 돌며 음표가 둥실, 지붕 불빛이 차례로 반짝인다.
        for (var i = 0; i < 2; i++) {
          final l = _life(i, 32);
          final x = 12.0 + i * 14 + 4 * math.sin((t + i * 9) * 0.2);
          final y = 4 - l * 22;
          final col = Color.fromRGBO(70, 50, 120, (1 - l) * 0.85);
          _dot(c, x, y, 3, col);
          c.drawRect(Rect.fromLTWH(x + 2, y - 6, 1, 6), Paint()..color = col);
        }
        for (var i = 0; i < 5; i++) {
          if ((t ~/ 4 + i) % 5 != 0) continue;
          _dot(c, 4.0 + i * 7.5, 21, 2, const Color(0xFFFFF4A0));
        }
    }
    c.restore();
  }

  /// 효과 좌표를 잡은 원본 그림 크기.
  Size get _base => switch (id) {
        'cauldron' => const Size(62, 73),
        'record' => const Size(50, 74),
        'lamp' => const Size(40, 114),
        'treasure' => const Size(69, 72),
        'mushrooms' => const Size(79, 96),
        'sky_island' => const Size(62, 93),
        'fireplace' => const Size(48, 81),
        'grandfather_clock' => const Size(47, 107),
        'aquarium' => const Size(54, 58),
        'piano' => const Size(90, 85),
        'lava_lamp' => const Size(32, 64),
        'moon_lamp' => const Size(34, 45),
        'shower' => const Size(54, 82),
        'fountain' => const Size(41, 50),
        'bread_oven' => const Size(49, 61),
        'carousel_box' => const Size(39, 48),
        _ => Size(w, h),
      };

  @override
  bool shouldRepaint(_FurnitureFx o) => o.t != t || o.night != night || o.w != w || o.h != h;
}

/// 문 바닥 위 그림자와 문턱. [across]면 옆문(가운데 세로 문턱), 아니면 위층 통로(양옆 그림자, 아래 문턱).
class _DoorSill extends CustomPainter {
  const _DoorSill({required this.across});
  final bool across;

  @override
  void paint(Canvas c, Size s) {
    const wood = Color(0xFFC08A55), dark = Color(0xFF5E3826), lite = Color(0xFFE2B07A);
    if (across) {
      final x = (s.width / 2 - 2).roundToDouble();
      c.drawRect(Rect.fromLTWH(x - 1, 0, 6, s.height), Paint()..color = dark);
      c.drawRect(Rect.fromLTWH(x, 0, 4, s.height), Paint()..color = wood);
      c.drawRect(Rect.fromLTWH(x, 0, 1, s.height), Paint()..color = lite);
      return;
    }
    // 통로 양옆 벽 그림자, 위쪽(멀리)은 조금 어둡게.
    for (final (x0, dir) in [(0.0, 1.0), (s.width, -1.0)]) {
      final r = Rect.fromLTWH(dir > 0 ? x0 : x0 - 6, 0, 6, s.height);
      c.drawRect(r, Paint()..shader = LinearGradient(
          begin: dir > 0 ? Alignment.centerLeft : Alignment.centerRight,
          end: dir > 0 ? Alignment.centerRight : Alignment.centerLeft,
          colors: const [Color(0x66000000), Color(0x00000000)]).createShader(r));
    }
    final top = Rect.fromLTWH(0, 0, s.width, houseTile * 1.5);
    c.drawRect(top, Paint()..shader = const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter,
        colors: [Color(0x55000000), Color(0x00000000)]).createShader(top));
    final y = s.height - 5;
    c.drawRect(Rect.fromLTWH(0, y - 1, s.width, 6), Paint()..color = dark);
    c.drawRect(Rect.fromLTWH(0, y, s.width, 4), Paint()..color = wood);
    c.drawRect(Rect.fromLTWH(0, y, s.width, 1), Paint()..color = lite);
  }

  @override
  bool shouldRepaint(_DoorSill o) => o.across != across;
}

/// 줄 장식 그림을 벽 폭에 맞게 여러 번 이어 그린다(마지막 조각이 잘리지 않게 조금씩 늘린다).
class _Garland extends StatelessWidget {
  const _Garland({required this.asset, required this.span, this.glow = false});
  final String asset;
  final double span;

  /// 밤에 꼬마전구 줄은 노랗게 은은히 빛난다(같은 그림을 흐리게 깔아서).
  final bool glow;

  @override
  Widget build(BuildContext context) {
    final n = math.max(1, (span / (houseGarlandH * 2.4)).round());
    final row = Stack(clipBehavior: Clip.none, children: [
      Transform.translate(
        offset: houseWallShadowOffset,
        child: Row(children: [for (var i = 0; i < n; i++) Expanded(child: ArtShadow(asset: asset, height: houseGarlandH))]),
      ),
      Row(children: [
        for (var i = 0; i < n; i++) Expanded(child: Image.asset(asset, fit: BoxFit.fill, height: houseGarlandH, filterQuality: FilterQuality.none)),
      ]),
    ]);
    if (!glow) return row;
    return Stack(clipBehavior: Clip.none, children: [
      Positioned.fill(
        child: Opacity(
          opacity: 0.85,
          child: ImageFiltered(
            imageFilter: ui.ImageFilter.blur(sigmaX: 5, sigmaY: 5, tileMode: TileMode.decal),
            child: ColorFiltered(colorFilter: const ColorFilter.mode(Color(0xFFFFD866), BlendMode.srcATop), child: row),
          ),
        ),
      ),
      row,
    ]);
  }
}

/// 벽 자리 표시: 빈 자리는 초록 바탕에 '+'(누르면 건다), 이미 걸린 것은 오른쪽 위 작은 '×'(누르면 뗀다).
class _HookMark extends CustomPainter {
  const _HookMark({required this.hung, required this.wide});
  final bool hung, wide;

  @override
  void paint(Canvas c, Size s) {
    final r = RRect.fromRectAndRadius(Offset.zero & s, Radius.circular(wide ? s.height / 2 : 10));
    if (hung) {
      final m = Offset(s.width - 5, 5);
      c.drawCircle(m, 8, Paint()..color = const Color(0xFF2A1E1C));
      c.drawCircle(m, 6.5, Paint()..color = const Color(0xFFFFFDF5));
      final p = Paint()..color = const Color(0xFFC8443A)..strokeWidth = 2..strokeCap = StrokeCap.round;
      c.drawLine(m - const Offset(2.6, 2.6), m + const Offset(2.6, 2.6), p);
      c.drawLine(m - const Offset(2.6, -2.6), m + const Offset(2.6, -2.6), p);
      return;
    }
    c.drawRRect(r, Paint()..color = const Color(0x557BC47F));
    _dashed(c, r, const Color(0xFFFFFFFF), 2);
    final m = Offset(s.width / 2, s.height / 2);
    final p = Paint()..color = const Color(0xFFFFFFFF)..strokeWidth = 3..strokeCap = StrokeCap.round;
    final k = wide ? 5.0 : 7.0;
    c.drawLine(m - Offset(k, 0), m + Offset(k, 0), p);
    c.drawLine(m - Offset(0, k), m + Offset(0, k), p);
  }

  void _dashed(Canvas c, RRect r, Color col, double w) {
    final path = Path()..addRRect(r.deflate(w / 2));
    final p = Paint()..color = col..style = PaintingStyle.stroke..strokeWidth = w;
    for (final m in path.computeMetrics()) {
      for (var d = 0.0; d < m.length; d += 9) {
        c.drawPath(m.extractPath(d, math.min(d + 5, m.length)), p);
      }
    }
  }

  @override
  bool shouldRepaint(_HookMark o) => o.hung != hung || o.wide != wide;
}
