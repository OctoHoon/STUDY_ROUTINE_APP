import 'dart:math' as math;
import '../../l10n/tr.dart';
import 'package:flutter/material.dart';
import '../keep_words.dart';
import '../widgets/fit_text.dart';

import '../sfx.dart';
import '../../data/app_controller.dart';
import '../../data/house_layout.dart';
import '../../domain/furniture.dart';
import '../../domain/wall.dart';
import '../../domain/snacks.dart';
import '../../domain/species.dart';
import 'egg_arrival.dart';
import 'feed_dialog.dart';
import '../widgets/currency.dart';
import '../widgets/pet_sprite.dart';
import '../../domain/house.dart';
import '../widgets/house_stage.dart';
import '../widgets/house_sizes.dart';

/// 방 꾸미기: 위에는 칸이 보이는 방, 아래에는 상점·내 가구.
/// 가구를 고르고 방의 칸을 누르면 그 칸에 놓인다(이미 놓인 가구면 옮겨진다).
class DecorateScreen extends StatefulWidget {
  const DecorateScreen({super.key, required this.controller, this.embedded = false, this.onGoHome});
  final AppController controller;

  /// 알이 도착한 뒤 '집으로 데려가기'를 누르면 집 탭으로 간다.
  final VoidCallback? onGoHome;

  /// 아래 탭(상점)으로 들어왔으면 뒤로 가기 없이 보여 준다.
  final bool embedded;

  @override
  State<DecorateScreen> createState() => _DecorateScreenState();
}

class _DecorateScreenState extends State<DecorateScreen> {
  /// 집으로 바뀌면서 벽지·벽 장식은 잠시 쉰다(새 집 그림으로 다시 만들 예정).
  static final _tabs = [for (final g in _ShopGroup.values) ...g.tabs]; // 넘기는 순서 = 묶음 순서
  ShopTab _tab = ShopTab.study;
  late final PageController _pages = PageController(initialPage: _tabs.indexOf(ShopTab.study));
  final Map<ShopTab, GlobalKey> _chipKeys = {for (final t in ShopTab.values) t: GlobalKey()};
  bool _chipJump = false; // 칩을 눌러 넘기는 중엔 중간 탭으로 바뀌지 않게
  String? _selected;

  /// 벽지·바닥을 바를 방.
  int _themeRoom = startRoomId;
  /// 방을 막 지었으면 화면을 그 방으로 옮겨 보여 준다.
  (int, int)? _builtFocus;

  /// 벽지 탭 안: 1 벽지, 2 바닥.
  int _skinMode = 1;

  @override
  void initState() {
    super.initState();
    // 처음 열 때도 고른 탭(책상) 칩이 보이게.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final ctx = _chipKeys[_tab]?.currentContext;
      if (ctx != null && mounted) Scrollable.ensureVisible(ctx, alignment: 0.5);
    });
  }

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  void _goTab(ShopTab t, {bool animate = true}) {
    setState(() {
      // 다른 탭으로 가면 고른 것도 푼다(1-2 사용자: 가구를 놓고 집 꾸미기로 가면 가구 막대가 남아 방 선택이 안 보임).
      if (t != _tab) {
        _selected = null;
        _wallSel = null;
        _preview = null;
        _grab = null;
        // 방금 지은 방은 이미 비췄다. 남겨 두면 나중에 가구 탭으로 올 때마다 그 방으로 돌아갔다(1-2).
        _builtFocus = null;
        if (_viewedRoom() case final r?) _themeRoom = r;
      }
      _tab = t;
      _endTry();
    });
    // 벽지·바닥 그림은 미리 읽어 둔다(미리보기를 바꿀 때 깜빡이지 않게).
    if (t == ShopTab.theme && !_skinsCached) {
      _skinsCached = true;
      for (final sk in [...houseWallpapers, ...houseFloors]) {
        if (sk.id != 'basic') precacheImage(AssetImage(houseThemeAsset(sk.id)), context);
      }
    }
    if (animate && _pages.hasClients) {
      _chipJump = true;
      final jump = ++_jumpNo;
      _pages.animateToPage(_tabs.indexOf(t), duration: const Duration(milliseconds: 260), curve: Curves.easeOut).whenComplete(() {
        // 탭을 잇달아 누르면 앞 움직임은 끊긴다. 마지막 것만 끝으로 친다(1-2: 지나가는 탭이 골라졌음).
        if (jump != _jumpNo) return;
        _chipJump = false;
        // 넘어가는 도중에 손으로 잡아 멈췄으면 보이는 목록에 탭을 맞춘다.
        if (!mounted || !_pages.hasClients) return;
        final i = _pages.page?.round();
        if (i != null && _tabs[i] != _tab) _goTab(_tabs[i], animate: false);
      });
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final ctx = _chipKeys[t]?.currentContext;
      if (ctx != null) {
        Scrollable.ensureVisible(ctx, alignment: 0.5, duration: const Duration(milliseconds: 200));
      }
    });
  }

  int _jumpNo = 0;

  /// 지금 가까이 보고 있는 방(벽지를 바를 수 있는 방만).
  int? _viewedRoom() {
    final at = _stageKey.currentState?.viewCenterTile;
    if (at == null) return null;
    final r = _roomAround(at);
    return houseRoomById(r).themeable ? r : null;
  }

  /// 손가락으로 둘러보다 다른 방으로 가면 고른 방도 따라간다(1-2: 보이는 방과 벽지가 발리는 방이 달랐음).
  void _onLook() {
    final r = _viewedRoom();
    if (r != null && r != _themeRoom) setState(() => _themeRoom = r);
  }

  Widget _tabBody(ShopTab t) {
    switch (t) {
      case ShopTab.wall:
        return _wallGrid();
      case ShopTab.theme:
        return _themeList();
      case ShopTab.snack:
        return _snackGrid();
      case ShopTab.egg:
        return _eggGrid();
      case ShopTab.rooms:
        return _roomList();
      default:
        final list = [for (final f in furnitureCatalog) if (f.tab == t && hasHouseArt(f.id) && (!_ownedOnly || c.owns(f.id))) f];
        if (list.isEmpty) return _emptyOwned();
        return GridView.count(
          crossAxisCount: 3,
          padding: const EdgeInsets.all(10),
          mainAxisSpacing: 8,
          crossAxisSpacing: 8,
          childAspectRatio: _cardRatio(0.78, 36),
          children: [
            for (final f in list) _card(f),
          ],
        );
    }
  }
  String? _wallSel; // 고른 벽 장식

  /// 가진 것만 보기(물건이 150가지라 산 걸 다시 찾기 어려움, 12-29).
  bool _ownedOnly = false;

  /// 되돌리기용 이전 모습(가구·벽 장식·벽지·바닥). 방을 새로 지으면 비운다.
  final _undo = <HouseLayout>[];

  /// 집 모습을 바꾸는 일은 모두 여기를 거쳐, 바뀌었으면 앞 모습을 적어 둔다.
  Future<T> _edit<T>(Future<T> Function() change) async {
    final before = c.houseLayout();
    final r = await change();
    if (!before.same(c.houseLayout())) {
      _undo.add(before);
      if (_undo.length > 30) _undo.removeAt(0);
      if (mounted) setState(() {});
    }
    return r;
  }

  Future<void> _undoOnce() async {
    if (_undo.isEmpty) return;
    // 미리 보는 중이면 그것만 그만둔다(1-2: 앞서 한 일까지 같이 되돌아갔음).
    if (_trying != null || _trySkin != null || _tryWall != null) {
      SfxPlayer.play(Sfx.tap);
      return setState(_endTry);
    }
    final l = _undo.removeLast();
    await c.restoreHouseLayout(l);
    SfxPlayer.play(Sfx.tap);
    if (!mounted) return;
    setState(() {
      _endTry();
      _preview = null;
      // 되돌려서 집에서 빠진 가구는 고른 것도 푼다.
      if (_selected != null && c.placementOf(_selected!) == null) _selected = null;
    });
  }

  /// 이 방을 화면에 보여 준다(벽지·벽 장식도 이 방 기준).
  void _showRoom(int id) {
    if (!mounted) return;
    setState(() => _themeRoom = id);
    _stageKey.currentState?.lookAt(_themeFocus(houseRoomById(id)));
  }

  /// 고른 가구가 다른 방에 있으면 그 방으로 간다.
  void _showPlaced(HousePlacement p) {
    final r = c.houseMap.roomAt(p.x, p.y);
    if (r == null) return;
    final at = _stageKey.currentState?.viewCenterTile;
    if (at != null && at.$1 >= r.left && at.$1 <= r.right && at.$2 >= r.y && at.$2 <= r.floorBottom) return;
    _showRoom(r.id);
  }
  HousePreview? _preview;

  /// 사기 전에 집에 놓아 보는 가구(12-23 사용자: 사기 전에 미리 보기). 집엔 반투명으로 보이고 끌어서 옮길 수 있다.
  String? _trying;
  bool _skinsCached = false;
  HousePlacement? _tryAt;

  /// 사기 전에 방에 발라 보는 벽지·바닥.
  HouseSkin? _trySkin;

  /// 사기 전에 벽에 걸어 보는 장식과 그 자리.
  WallItem? _tryWall;
  String? _tryWallSlot;

  void _endTry() {
    _tryWall = null;
    _tryWallSlot = null;
    _trying = null;
    _tryAt = null;
    _trySkin = null;
  }

  /// 놓아 보는 자리가 괜찮나(러그는 다른 러그를 넣어 두고 깔 수 있어 바닥만 보면 된다).
  bool get _tryOk {
    final p = _tryAt;
    if (p == null) return false;
    if (p.item.flat) return p.tiles.every((t) => c.houseMap.isOpenFloor(t.$1, t.$2));
    return c.houseMap.canPlace(p);
  }

  AppController get c => widget.controller;

  void _snack(String m) {
    if (!mounted) return; // 사는 사이 다른 화면으로 갔을 때
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(keepWords(m)), duration: const Duration(milliseconds: 1600)));
  }

  /// 고른 가구와 겹칠 수 없는 칸: 다른 가구가 차지한 칸(러그는 러그끼리만)과 문 앞.
  Set<(int, int)>? _blockedTiles() {
    final id = _trying ?? _selected;
    if (id == null || (_trying == null && !c.owns(id)) || !hasHouseArt(furnitureKeyParts(id).$1)) return null;
    final flat = furnitureById(id)!.flat;
    // 러그를 놓아 볼 땐 밑의 러그는 사면 넣어 두니 막힌 칸이 없다.
    if (flat && _trying != null) return const {};
    final map = c.houseMap;
    return {
      for (final p in c.state.house)
        if (p.key != id && p.item.flat == flat) ...p.tiles,
      if (!flat)
        for (final t in map.doorFront)
          if (houseRooms.any((r) => c.roomOpen(r.id) && r.hasFloor(t.$1, t.$2))) t,
    };
  }

  final _stageKey = GlobalKey<HouseStageState>();

  /// 지은 방 벽 어딘가에 [id]를 하나 더 걸 수 있나.
  bool _anyWallFits(String id) => houseWallSlots.any((s) => c.roomOpen(s.room) && houseCanHang(c.state.wall, c.state.rooms, id, s.id));

  /// 끄는 가구와 손가락이 잡은 칸의 차이(가구 왼쪽 위 기준).
  (int, int)? _grab;

  /// 이 칸이 가구 그림에 닿나: 차지한 칸, 또는 그림이 위로 솟은 만큼(낮은 가구 위 빈 바닥은 아님).
  bool _hits(HousePlacement p, int tx, int ty) {
    if (p.tiles.contains((tx, ty))) return true;
    if (p.item.flat || tx < p.x || tx >= p.x + p.w) return false;
    final (_, ah) = houseFurnitureSizes[p.artId] ?? houseFurnitureSizes[p.itemId] ?? (houseTile.toInt(), houseTile.toInt());
    final top = p.y + p.h - (ah / houseTile - 0.35).ceil();
    return ty >= top && ty < p.y;
  }

  /// 이 칸에 놓인 가구(가구 먼저, 키 큰 가구는 그림이 솟은 위 칸도, 없으면 러그).
  HousePlacement? _furnitureAt(int tx, int ty) {
    final solid = [for (final p in c.state.house) if (!p.item.flat) p]..sort((a, b) => b.depth.compareTo(a.depth));
    return solid.where((p) => p.tiles.contains((tx, ty))).firstOrNull ??
        solid.where((p) => _hits(p, tx, ty)).firstOrNull ??
        c.state.house.where((p) => p.item.flat && p.tiles.contains((tx, ty))).firstOrNull;
  }

  bool _dragStart(int tx, int ty) {
    if (_tryAt case final t?) {
      if (!_hits(t, tx, ty)) return false;
      _grab = (tx - t.x, ty - t.y);
      return true;
    }
    if (_trySkin != null || _tryWall != null) return false; // 벽지·벽 장식을 미리 보는 동안은 둘러보기만
    final sel = _selected == null ? null : c.placementOf(_selected!);
    // 고른 가구를 잡았으면 그 가구, 아니면 손가락 밑 가구를 골라 끈다.
    HousePlacement? p;
    if (sel != null && _hits(sel, tx, ty)) {
      p = sel;
    } else {
      p = _furnitureAt(tx, ty);
    }
    if (p == null) return false;
    final grabbed = p;
    _grab = (tx - grabbed.x, ty - grabbed.y);
    setState(() {
      _selected = grabbed.key;
      _wallSel = null;
      _preview = HousePreview(grabbed, true);
    });
    return true;
  }

  Future<void> _dragTo(int tx, int ty, bool done) async {
    if (_tryAt case final t?) {
      final g = _grab;
      if (g == null) return;
      setState(() => _tryAt = t.copyWith(x: tx - g.$1, y: ty - g.$2));
      if (done) _grab = null;
      return;
    }
    final id = _selected, g = _grab;
    final cur = id == null ? null : c.placementOf(id);
    if (cur == null || g == null) return;
    final p = cur.copyWith(x: tx - g.$1, y: ty - g.$2);
    final ok = c.houseMap.canPlace(p, ignore: cur);
    if (!done) {
      setState(() => _preview = HousePreview(p, ok));
      return;
    }
    _grab = null;
    if (ok && (p.x != cur.x || p.y != cur.y)) {
      await _edit(() => c.place(id!, p.x, p.y));
      SfxPlayer.play(Sfx.drop);
    } else if (!ok) {
      _snack(tr('빨간 칸과 겹쳐서 놓을 수 없어요. 원래 자리로 돌아갔어요.'));
    }
    if (mounted) setState(() => _preview = null);
  }

  /// 이 칸이 든 방. 벽·문·집 밖이면 가장 가까운 방.
  int _roomAround((int, int) t) {
    var best = _themeRoom;
    var bd = 1 << 30;
    for (final r in houseRooms) {
      if (!c.roomOpen(r.id)) continue;
      final d = (t.$1 - t.$1.clamp(r.left, r.right)).abs() + (t.$2 - t.$2.clamp(r.y, r.floorBottom)).abs();
      if (d < bd) {
        best = r.id;
        bd = d;
      }
    }
    return best;
  }

  /// 아직 안 놓은 가구를 고르면 지금 보고 있는 곳에서 가장 가까운 빈자리에 먼저 놓는다(그다음 끌어서 옮긴다).
  /// 놓을 자리 찾기(놓지는 않음). under = 그 자리에 깔려면 넣어 둘 러그. 자리가 없으면 null.
  ((int, int), List<HousePlacement>)? _findSpot(String id) {
    final center = _stageKey.currentState?.viewCenterTile ?? houseRoomById(startRoomId).middle;
    final map = c.houseMap;
    // 보고 있는 방부터 찾는다. 옆방이 더 비어 있다고 화면 밖에 놓이면 안 보인다(12-29 점검).
    final here = _roomAround(center);
    int far((int, int) t) => map.roomAt(t.$1, t.$2)?.id == here ? 0 : 1;
    final tiles = [
      for (final r in houseRooms)
        if (c.roomOpen(r.id))
          for (var x = r.left; x <= r.right; x++)
            for (var y = r.floorTop; y <= r.floorBottom; y++) (x, y),
    ]..sort((a, b) {
        final f = far(a).compareTo(far(b));
        return f != 0 ? f : ((a.$1 - center.$1).abs() + (a.$2 - center.$2).abs()).compareTo((b.$1 - center.$1).abs() + (b.$2 - center.$2).abs());
      });
    // 먼저 다른 가구와 한 칸 띄운 자리(책상 앞 의자 자리 같은 쓰는 칸을 막지 않게), 없으면 아무 빈자리.
    // 가구 칸 + 그 앞 한 줄(펫이 서서 쓰는 자리, 책상 의자 자리).
    final solid = <(int, int)>{
      for (final q in c.state.house)
        if (!q.item.flat)
          for (final t in q.tiles) ...[t, (t.$1, t.$2 + 1)],
    };
    // 키 큰 그림(트리·병풍 등)은 위로 솟은 만큼도 다른 가구와 겹치지 않게 본다(12-22 점검: 트리가 책상을 가림).
    final base = furnitureKeyParts(id).$1;
    final (aw, ah) = houseFurnitureSizes[HousePlacement(itemId: base, x: 0, y: 0, rot: houseDefaultRot(base)).artId] ?? (24, 24);
    final up = (ah / houseTile).ceil();
    int crowd(HousePlacement p) => {
          for (final t in p.tiles)
            for (var dx = -1; dx <= 1; dx++)
              for (var dy = -math.max(1, up); dy <= 1; dy++) (t.$1 + dx, t.$2 + dy),
        }.where(solid.contains).length;
    // 띄울 자리가 없으면 다른 가구와 가장 덜 붙는 자리(가까운 순으로 같은 점수면 앞의 것).
    // 12-22 점검: 꽉 찬 방에서 새 책상이 원래 책상 바로 앞에 겹쳐 놓였음.
    (int, int)? best;
    var bestScore = 1 << 30;
    for (final (x, y) in tiles) {
      if (best != null && map.roomAt(best.$1, best.$2)?.id == here && far((x, y)) == 1) break;
      final p = HousePlacement.ofKey(id, x: x, y: y);
      if (!map.canPlace(p)) continue;
      final sc = crowd(p);
      if (sc < bestScore) {
        bestScore = sc;
        best = (x, y);
        if (sc == 0) break;
      }
    }
    if (best != null) return (best, const <HousePlacement>[]);
    // 러그는 다른 러그와만 겹칠 수 없다. 자리가 없으면 가장 적게 겹치는 자리의 러그를 넣어 두고 깐다
    // (12-23: 큰 카펫을 사면 방 가운데 동그란 러그 때문에 놓을 데가 없었음. 방엔 보통 러그 하나).
    if (furnitureById(id)!.flat) {
      List<HousePlacement>? under;
      (int, int)? at;
      for (final (x, y) in tiles) {
        final p = HousePlacement.ofKey(id, x: x, y: y);
        if (!p.tiles.every((t) => map.isOpenFloor(t.$1, t.$2))) continue;
        final mine = p.tiles.toSet();
        final hit = [for (final o in c.state.house) if (o.item.flat && o.key != id && o.tiles.any(mine.contains)) o];
        if (under == null || hit.length < under.length) {
          under = hit;
          at = (x, y);
          if (hit.length <= 1) break;
        }
      }
      if (at != null && under != null) return (at, under);
    }
    return null;
  }

  /// 아직 안 놓은 가구를 고르면 지금 보고 있는 곳에서 가장 가까운 빈자리에 먼저 놓는다(그다음 끌어서 옮긴다).
  /// 안내를 따로 띄웠으면 true.
  Future<bool> _autoPlace(String id) async {
    if (c.placementOf(id) != null || !hasHouseArt(furnitureKeyParts(id).$1)) return false;
    final spot = _findSpot(id);
    if (spot == null) {
      _snack(tr('놓을 빈자리가 없어요. 다른 가구를 넣고 다시 해 보세요.'));
      return true;
    }
    return _placeAt(id, spot.$1, spot.$2);
  }

  /// [under] 러그를 넣어 두고 (x, y)에 놓는다. 안내를 띄웠으면 true.
  Future<bool> _placeAt(String id, (int, int) at, List<HousePlacement> under, {int? rot}) async {
    await _edit(() async {
      for (final o in under) {
        await c.putAway(o.key);
      }
      await c.place(id, at.$1, at.$2, rot: rot);
    });
    SfxPlayer.play(Sfx.drop);
    if (under.isNotEmpty) {
      _snack(tr('{p0|은} 넣어 두고 깔았어요. 꾸미기 칸에서 언제든 다시 놓을 수 있어요.', {'p0': under.map((o) => o.item.name).join(', ')}));
      return true;
    }
    return false;
  }


  Future<void> _tapCell(int tx, int ty) async {
    // 놓아 보는 중이면 누른 칸으로 옮겨 본다.
    if (_tryAt case final t?) {
      if (_hits(t, tx, ty)) return; // 놓아 본 가구 자신을 누르면 그대로
      final (w, h) = t.size;
      setState(() => _tryAt = t.copyWith(x: tx - (w - 1) ~/ 2, y: ty - (h - 1)));
      return;
    }
    if (_trySkin != null || _tryWall != null) return;
    final id = _selected;
    final hit = _furnitureAt(tx, ty);
    if (id == null) {
      if (hit != null) {
        setState(() {
          _selected = hit.key;
          _wallSel = null;
        });
      }
      return;
    }
    // 이미 놓인 가구를 고른 채 다른 가구를 누르면 그 가구로 바꿔 고른다(12-29: 전에는 '놓을 수 없어요'만 떴음).
    // 고른 가구 자신을 누르면 그대로 둔다(누른 칸으로 조금씩 밀리지 않게). 러그 위에는 놓을 수 있다.
    final placed = c.placementOf(id);
    if (placed != null) {
      if (_hits(placed, tx, ty) && (hit == null || hit.key == id || placed.item.flat == false)) return;
      if (hit != null && hit.key != id && (!hit.item.flat || placed.item.flat)) {
        setState(() => _selected = hit.key);
        return;
      }
    }
    final cur = c.placementOf(id);
    final (w, h) = HousePlacement.ofKey(id, x: 0, y: 0, rot: cur?.rot ?? houseDefaultRot(furnitureKeyParts(id).$1)).size;
    // 누른 칸이 가구 아래 가운데쯤 오도록 맞춘다.
    final px = tx - (w - 1) ~/ 2;
    final py = ty - (h - 1);
    final ok = await _edit(() => c.place(id, px, py));
    if (!mounted) return;
    if (!ok && placed == null && hit != null) {
      // 놓을 자리가 없어 못 놓은 가구를 고른 채 다른 가구를 누르면 그 가구를 고른다
      // (1-2: '다른 가구를 넣고 다시 해 보세요'라면서 다른 가구가 안 골라졌음).
      setState(() => _selected = hit.key);
    } else if (!ok) {
      final p = HousePlacement.ofKey(id, x: px, y: py, rot: cur?.rot ?? houseDefaultRot(furnitureKeyParts(id).$1));
      final red = HousePreview(p, false);
      setState(() => _preview = red);
      Future.delayed(const Duration(milliseconds: 700), () {
        // 그사이 다른 가구를 끌기 시작했으면 그 모습은 그대로 둔다.
        if (mounted && identical(_preview, red)) setState(() => _preview = null);
      });
      final room = c.houseMap.roomAt(tx, ty);
      _snack(room != null && !c.roomOpen(room.id) ? tr('아직 안 연 방이에요.') : tr('여기엔 놓을 수 없어요.'));
    } else {
      SfxPlayer.play(Sfx.drop);
      setState(() => _preview = null);
    }
  }

  Future<void> _buyRoom(int id) async {
    final r = houseRoomById(id);
    if (r.soon || c.roomOpen(id) || houseNextRoom(c.state.rooms)?.id != id) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        scrollable: true, // 작은 폰·큰 글씨에서 넘치지 않게(1-2)
        title: Text(tr('{p0} 붙이기', {'p0': r.name})),
        content: Text(keepWords(c.state.seeds >= r.price ? tr('씨앗 {p0}개로 집 옆에 {p1|을} 새로 지을까요?\n지금 가진 씨앗 {p2}개', {'p0': commas(r.price), 'p1': r.name, 'p2': commas(c.state.seeds)}) : _priceLine(r.price, c.state.seeds))),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(tr('그만두기'))),
          FilledButton(
            key: const Key('confirmRoom'),
            onPressed: c.state.seeds >= r.price ? () => Navigator.pop(ctx, true) : null,
            child: Text(tr('짓기')),
          ),
        ],
      ),
    );
    if (ok != true) return;
    if (await c.buyRoom(id)) {
      SfxPlayer.play(Sfx.buy);
      if (!mounted) return;
      setState(() {
        _selected = null; // 새 문 앞 가구는 자리가 바뀌거나 넣어진다.
        _preview = null;
        _undo.clear(); // 새 문 자리로 벽·가구가 정리되어 옛 모습으로는 못 돌아간다.
        _themeRoom = id;
        _builtFocus = _themeFocus(r);
      });
      _snack(tr('{p0|이} 생겼어요! 가구를 놓아 보세요.', {'p0': r.name}));
    }
  }

  Widget _roomList() {
    final next = houseNextRoom(c.state.rooms);
    return ListView(padding: const EdgeInsets.all(10), children: [
      // 지을 수 있는 방이 맨 위에(12-29: 방이 늘수록 '짓기'가 아래로 밀렸음).
      for (final id in [if (next != null) next.id, for (final r in [startRoomId, ...houseBuildOrder]) if (r != next?.id) r])
        if (houseRoomById(id) case final r)
          Card(
            key: Key('room-${r.id}'),
            color: const Color(0xFFFFFBF2),
            child: ListTile(
              leading: Icon(c.roomOpen(r.id) ? Icons.meeting_room : Icons.add_home_outlined, color: inkColor),
              title: Text(r.name),
              onTap: c.roomOpen(r.id) ? () => _showRoom(r.id) : null,
              subtitle: Text(c.roomOpen(r.id)
                  ? tr('있어요')
                  : r.soon
                      ? tr('곧 지을 수 있어요')
                      : r.id == next?.id
                          ? tr('씨앗 {p0}', {'p0': commas(r.price)})
                          : tr('앞의 방을 먼저 지어요')),
              trailing: r.id == next?.id && !r.soon
                  ? FilledButton(onPressed: () => _buyRoom(r.id), child: Text(tr('짓기')))
                  : null,
            ),
          ),
    ]);
  }

  /// 안 가진 가구를 누르면 먼저 집에 놓아 본다(사기 전 미리 보기). 아래 막대에서 사기·그만두기.
  Future<void> _buy(FurnitureItem f) async {
    final spot = _findSpot(f.id);
    final center = _stageKey.currentState?.viewCenterTile ?? houseRoomById(startRoomId).middle;
    setState(() {
      _endTry();
      _selected = null;
      _wallSel = null;
      _trying = f.id;
      // 산 뒤 놓이는 방향과 같게(냉장고 등은 정면이 기본).
      _tryAt = HousePlacement(itemId: f.id, x: spot?.$1.$1 ?? center.$1, y: spot?.$1.$2 ?? center.$2, rot: houseDefaultRot(f.id));
    });
    // 이 방에 자리가 없어 옆방에 놓였으면 그 방을 보여 준다.
    if (_tryAt case final p?) _showPlaced(p);
  }

  /// 사는 중(사기 단추를 잇달아 누르면 벽 장식이 두 개 사졌음, 1-2).
  bool _buying = false;
  Future<void> _once(Future<void> Function() buy) async {
    if (_buying) return;
    _buying = true;
    try {
      await buy();
    } finally {
      _buying = false;
    }
  }

  Future<void> _buyTried() async {
    final id = _trying, at = _tryAt;
    if (id == null || at == null) return;
    final f = furnitureById(id)!;
    if (!_tryOk) return _snack(tr('빨간 칸과 겹쳐요. 다른 자리로 옮긴 뒤 사세요.'));
    final under = at.item.flat
        ? [for (final o in c.state.house) if (o.item.flat && o.tiles.any(at.tiles.toSet().contains)) o]
        : <HousePlacement>[];
    if (!await c.buy(id)) return;
    SfxPlayer.play(Sfx.buy);
    if (!mounted) return;
    setState(() {
      _endTry();
      _selected = id;
    });
    if (!await _placeAt(id, (at.x, at.y), under, rot: at.rot)) _snack(tr('{p0|을} 샀어요! 끌어서 원하는 자리로 옮겨 보세요.', {'p0': f.name}));
  }

  /// 놓아 보는 가구 돌리기(12-23 사용자: 미리보기에서도 돌리기). 아래 가운데를 기준으로, 맞는 방향을 찾는다.
  void _rotateTry() {
    final p = _tryAt;
    if (p == null) return;
    final n = houseTurnCount(p.itemId);
    final steps = houseFrontBackOnly(p.itemId) ? const [2] : [for (var k = 1; k < n; k++) k];
    HousePlacement? first;
    for (final k in steps) {
      final t = p.copyWith(rot: (p.rot + k) % n);
      final cand = t.copyWith(x: (p.x + p.w / 2 - t.w / 2).round(), y: p.y + p.h - t.h);
      first ??= cand;
      final ok = cand.item.flat ? cand.tiles.every((q) => c.houseMap.isOpenFloor(q.$1, q.$2)) : c.houseMap.canPlace(cand);
      if (ok) return setState(() => _tryAt = cand);
    }
    // 맞는 방향이 없어도 돌린 모습은 보여 준다(빨간 칸으로).
    if (first != null) setState(() => _tryAt = first);
  }

  /// 사기 전 미리 보기 막대(가구·벽지·바닥·벽 장식이 같이 씀): 이름 + 안내, 그만두기, 값 붙은 사기 단추.
  Widget _tryBarOf({required String name, required String note, required int price, required Future<void> Function() onBuy, VoidCallback? onRotate}) {
    final enough = c.state.seeds >= price;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Row(children: [
        Expanded(
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            FittedBox(fit: BoxFit.scaleDown, child: Text(name, maxLines: 1, style: const TextStyle(fontWeight: FontWeight.w700))),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(enough ? note : tr('씨앗이 {p0}개 모자라요', {'p0': commas(price - c.state.seeds)}),
                  maxLines: 1, style: const TextStyle(fontSize: 11, color: Color(0xFF6F6152))),
            ),
          ]),
        ),
        if (onRotate != null)
          IconButton(
            key: const Key('tryRotate'),
            tooltip: tr('돌리기'),
            visualDensity: VisualDensity.compact,
            onPressed: onRotate,
            icon: const Icon(Icons.rotate_90_degrees_ccw, size: 20),
          ),
        TextButton(key: const Key('tryCancel'), style: TextButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 8)), onPressed: () => setState(_endTry), child: Text(tr('그만두기'))),
        FilledButton.icon(
          key: const Key('tryBuy'),
          style: FilledButton.styleFrom(visualDensity: VisualDensity.compact),
          onPressed: enough ? () => _once(onBuy) : null,
          icon: Image.asset(seedIcon, width: 14, height: 14, filterQuality: FilterQuality.none, semanticLabel: tr('씨앗')),
          label: Text(tr('{p0} 사기', {'p0': commas(price)})),
        ),
      ]),
    );
  }

  Widget _tryBar() {
    final f = furnitureById(_trying!)!;
    return _tryBarOf(name: f.name, note: tr('끌어서 옮겨 봐요'), price: f.price, onBuy: _buyTried, onRotate: houseTurnCount(f.id) > 1 ? _rotateTry : null);
  }

  Widget _trySkinBar() {
    final sk = _trySkin!;
    final room = houseRoomById(_themeRoom);
    return _tryBarOf(
      name: sk.name,
      note: tr('{p0}에 미리 발라 봤어요', {'p0': room.name}),
      price: sk.price,
      onBuy: () async {
        if (await _edit(() => c.buySkin(sk.id, floor: sk.floor, roomId: _themeRoom))) {
          SfxPlayer.play(Sfx.buy);
          if (!mounted) return;
          setState(_endTry);
          _snack(tr('{p0}에 {p1|을} 발랐어요!', {'p0': room.name, 'p1': sk.name}));
        }
      },
    );
  }

  Widget _tryWallBar() {
    final w = _tryWall!;
    return _tryBarOf(
      name: w.name,
      note: w.motto || houseGarlandItems.contains(w.id) ? tr('미리 걸어 봤어요') : tr('초록 칸을 누르면 옮겨 걸려요'),
      price: w.price,
      onBuy: _buyTriedWall,
    );
  }

  /// 걸어 보는 자리: 지금 보는 방의 빈 벽 먼저, 없으면 다른 장식과 바꿔 걸 자리.
  String? _findWallSlot(WallItem w) {
    if (w.motto) return mottoSlotId;
    final wall = c.state.wall, rooms = c.state.rooms;
    bool free(HouseWallSlot s) => !wall.containsKey(s.id) && houseCanHang(wall, rooms, w.id, s.id);
    bool swap(HouseWallSlot s) =>
        wall.containsKey(s.id) &&
        !(wallItemById(wall[s.id]!)?.motto ?? true) &&
        houseCanHang(Map.of(wall)..remove(s.id), rooms, w.id, s.id);
    final open = [for (final s in houseWallSlots) if (rooms.contains(s.room) && s.id != mottoSlotId) s];
    final here = [for (final s in open) if (s.room == _themeRoom) s], other = [for (final s in open) if (s.room != _themeRoom) s];
    for (final (list, ok) in [(here, free), (other, free), (here, swap), (other, swap)]) {
      final hit = list.where(ok).firstOrNull;
      if (hit != null) return hit.id;
    }
    return null;
  }

  /// 안 가진 벽 장식을 누르면 먼저 벽에 걸어 본다(가구·벽지와 같은 방식, 12-29).
  Future<void> _startTryWall(WallItem w) async {
    final slot = _findWallSlot(w);
    if (slot == null) return _snack(tr('벽에 빈 칸이 모자라요. 걸린 장식을 끌어서 옮기거나 떼 보세요.'));
    setState(() {
      _endTry();
      _selected = null;
      _wallSel = null;
      _tryWall = w;
      _tryWallSlot = slot;
    });
    final room = houseWallSlotById(slot)!.room;
    if (room != _themeRoom) _showRoom(room);
  }

  /// 걸어 보는 장식이 이 자리에 맞나. 그 자리에 걸린 것은 바꿔 걸면 되고, 다짐 액자는 못 바꾼다.
  bool _tryWallFits(String slot) {
    final wall = c.state.wall;
    if (wallItemById(wall[slot] ?? '')?.motto ?? false) return false;
    return houseCanHang(Map.of(wall)..remove(slot), c.state.rooms, _tryWall!.id, slot);
  }

  void _moveTryWall(String slot) {
    if (slot == _tryWallSlot) return;
    if (_tryWallFits(slot)) {
      setState(() => _tryWallSlot = slot);
    } else {
      _snack(tr('그 칸엔 걸 수 없어요(다른 장식·문과 겹쳐요).'));
    }
  }

  Future<void> _buyTriedWall() async {
    final w = _tryWall, slot = _tryWallSlot;
    if (w == null || slot == null) return;
    if (!await c.buyWall(w.id)) return;
    SfxPlayer.play(Sfx.buy);
    await _edit(() async {
      if (w.motto) return c.setMottoFrame(w.id);
      if (c.state.wall.containsKey(slot)) return c.replaceWall(w.id, slot);
      await c.hangWall(w.id, slot);
      return true;
    });
    if (!mounted) return;
    setState(() {
      _endTry();
      _wallSel = w.id;
    });
    _snack(tr('{p0|을} 벽에 걸었어요!', {'p0': w.name}));
  }

  /// 화면에 보일 벽: 걸어 보는 장식이 있으면 그 자리에 걸린 모습.
  Map<String, String> get _shownWall {
    final w = _tryWall, slot = _tryWallSlot;
    return w == null || slot == null ? c.state.wall : {...c.state.wall, slot: w.id};
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: c,
      builder: (context, _) {
        final st = c.state;
        final sel = _selected == null ? null : furnitureById(_selected!);
        final selPlaced = sel == null ? null : c.placementOf(_selected!);
        return Scaffold(
          appBar: AppBar(
            automaticallyImplyLeading: !widget.embedded,
            title: FitText(tr('상점 · 꾸미기'), alignment: Alignment.centerLeft),
            actions: [
              Padding(
                padding: const EdgeInsets.only(right: 12),
                child: CurrencyChip(icon: seedIcon, value: st.seeds, label: tr('씨앗')),
              ),
            ],
          ),
          body: Column(children: [
            Stack(children: [
            HouseStage(
              key: _stageKey,
              // 간식·알 탭은 집을 고칠 일이 없어 집을 줄이고 목록을 넓게(12-22 점검).
              heightFactor: _tab == ShopTab.snack || _tab == ShopTab.egg ? 0.5 : 0.8,
              species: st.species!,
              stage: c.stage,
              placements: st.house,
              rooms: st.rooms,
              showPet: false,
              edit: true,
              selected: _selected,
              preview: _tryAt != null ? HousePreview(_tryAt!, _tryOk) : _preview,
              // 빨간 칸(다른 가구가 차지한 칸·문 앞)은 끄는 동안·놓아 보는 동안만 보여 준다.
              blockedTiles: _preview != null || _tryAt != null ? _blockedTiles() : null,
              onTileTap: _tapCell,
              onItemDragStart: _dragStart,
              onItemDrag: _dragTo,
              onLook: _onLook,
              // 창문 앞에 놓인 키 큰 가구를 누르면 창문이 아니라 가구(벽 장식 탭에서는 벽 장식 먼저).
              furnitureFirst: _tab == ShopTab.wall ? null : (x, y) => !(_furnitureAt(x, y)?.item.flat ?? true),
              onRoomTap: _tab == ShopTab.rooms ? _buyRoom : null,
              wideView: _tab == ShopTab.rooms,
              roomPrice: (id) => houseRoomById(id).price,
              roomThemes: _trySkin != null && !_trySkin!.floor ? {...st.roomThemes, _themeRoom: _trySkin!.id} : st.roomThemes,
              roomFloors: _trySkin != null && _trySkin!.floor ? {...st.roomFloors, _themeRoom: _trySkin!.id} : st.roomFloors,
              // 벽지를 고를 때 벽이 잘리지 않게 방 가운데보다 조금 위를 본다.
              focusTile: _tab == ShopTab.theme || _tab == ShopTab.wall ? _themeFocus(houseRoomById(_themeRoom)) : _builtFocus,
              wall: _shownWall,
              motto: st.goal,
              // 전체 보기에서 방을 누르면 그 방으로(가구를 고른 중이면 그 방에 놓는다).
              onPickRoom: _selected == null && _trying == null && _tryWall == null && _wallSel == null ? _showRoom : null,
              // 다짐 액자는 자리가 하나라 고리 표시 없이 바로 바꿔 건다.
              wallPick: _tab == ShopTab.wall &&
                  ((_tryWall != null && !_tryWall!.motto) ||
                      (_wallSel != null && c.ownsWall(wallItemById(_wallSel!)!) && !wallItemById(_wallSel!)!.motto)),
              wallPickId: _tryWall?.id ?? _wallSel,
              wallTrySlot: _tryWallSlot,
              onWallMove: (from, to) async {
                // 걸어 보는 것만 옮긴다(1-2: 못 거는 칸에 놓으면 그 밑에 걸려 있던 장식이 옮겨졌음).
                if (_tryWall != null) return _moveTryWall(to);
                if (await _edit(() => c.moveWall(from, to))) {
                  SfxPlayer.play(Sfx.drop);
                } else {
                  _snack(tr('그 칸엔 걸 수 없어요(다른 장식·문과 겹쳐요).'));
                }
              },
              // 탭 이름만 바뀌고 아래 목록은 그대로이던 것(12-24 점검) → 목록 장도 넘긴다.
              onWallItemTap: _tapWallItem,
              onWallSlotTap: (slot) async {
                if (_tryWall != null) return _moveTryWall(slot);
                final id = _wallSel;
                if (id == null) return;
                await _edit(() => c.hangWall(id, slot));
                SfxPlayer.play(Sfx.tap);
              },
            ),
            if (_undo.isNotEmpty && _tab != ShopTab.snack && _tab != ShopTab.egg)
              Positioned(
                left: 8,
                bottom: 8,
                child: Tooltip(
                  message: tr('되돌리기'),
                  child: Material(
                    color: const Color(0xFFFFFDF5),
                    shape: const CircleBorder(side: BorderSide(color: inkColor, width: 2)),
                    child: InkWell(
                      key: const Key('houseUndo'),
                      customBorder: const CircleBorder(),
                      onTap: _undoOnce,
                      child: const Padding(padding: EdgeInsets.all(7), child: Icon(Icons.undo, size: 20, color: inkColor)),
                    ),
                  ),
                ),
              ),
            ]),
            Container(height: 2, color: inkColor),
            // 높이가 정해진 막대·탭은 글씨를 1.3배까지만 키운다(그보다 크면 글자가 잘렸음, 12-29). 아래 목록은 그대로 커진다.
            MediaQuery.withClampedTextScaling(maxScaleFactor: 1.3, child: SizedBox(
              // 간식·알 탭은 안내가 없으니 빈 줄을 남기지 않는다.
              height: (_tab == ShopTab.snack || _tab == ShopTab.egg) && sel == null ? 0 : 52,
              // 가구를 고르면 어느 탭이든 넣기·돌리기 막대(12-22 사용자: 벽 장식 탭에선 가구를 눌러도 안 됨).
              child: _trying != null
                  ? _tryBar()
                  : _trySkin != null
                  ? _trySkinBar()
                  : _tryWall != null
                  ? _tryWallBar()
                  : _tab == ShopTab.wall && sel == null && _wallSel != null
                  ? _wallBar()
                  : sel == null
                  ? _idleBar()
                  : Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      child: Row(children: [
                        Expanded(
                          // 좁은 화면에서 잘리지 않게 이름 아래 작은 안내 한 줄.
                          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                            FitText(sel.name, alignment: Alignment.centerLeft, style: const TextStyle(fontWeight: FontWeight.w700)),
                            FitText(selPlaced == null ? tr('놓을 칸을 눌러요') : tr('끌어서 옮겨요'),
                                alignment: Alignment.centerLeft, style: const TextStyle(fontSize: 11, color: Color(0xFF6F6152))),
                          ]),
                        ),
                        _barButtons([
                        if (selPlaced != null) ...[
                          TextButton.icon(
                            key: const Key('rotateButton'),
                            onPressed: () async {
                              if (!await _edit(() => c.rotate(_selected!))) _snack(tr('돌릴 자리가 없어요.'));
                            },
                            icon: const Icon(Icons.rotate_90_degrees_ccw, size: 18),
                            label: Text(tr('돌리기')),
                          ),
                          TextButton.icon(
                            key: const Key('putAwayButton'),
                            onPressed: () async {
                              await _edit(() => c.putAway(_selected!));
                              setState(() => _selected = null);
                            },
                            icon: const Icon(Icons.inventory_2_outlined, size: 18),
                            label: Text(tr('넣기')),
                          ),
                        ],
                        FilledButton.icon(
                          key: const Key('placeDone'),
                          style: FilledButton.styleFrom(visualDensity: VisualDensity.compact),
                          onPressed: () => setState(() => _selected = null),
                          icon: const Icon(Icons.check, size: 18),
                          label: Text(tr('완료')),
                        ),
                        ]),
                      ]),
                    ),
            )),
            // 큰 묶음 탭 4개(서랍 탭) + 그 묶음의 작은 탭.
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 4, 10, 0),
              child: MediaQuery.withClampedTextScaling(maxScaleFactor: 1.3, child: SizedBox(
                height: 58,
                child: Stack(children: [
                  // 탭 아래 선반 윗선
                  const Positioned(left: -10, right: -10, bottom: 0, child: SizedBox(height: 2, child: ColoredBox(color: inkColor))),
                  Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                    for (final g in _ShopGroup.values)
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 2.5),
                          child: _GroupTab(
                            key: Key('shopGroup-${g.name}'),
                            group: g,
                            selected: _ShopGroup.of(_tab) == g,
                            onTap: () {
                              if (_ShopGroup.of(_tab) != g) _goTab(g.tabs.first);
                            },
                          ),
                        ),
                      ),
                  ]),
                ]),
              )),
            ),
            if (_ShopGroup.of(_tab).tabs.length > 1)
              MediaQuery.withClampedTextScaling(maxScaleFactor: 1.3, child: SizedBox(
                height: 40,
                // 탭을 모두 만들어 두어야 고른 탭으로 스크롤해 보여 줄 수 있다(ListView는 화면 밖 탭을 안 만듦).
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.fromLTRB(10, 6, 10, 0),
                  child: Row(children: [
                    for (final t in _ShopGroup.of(_tab).tabs)
                      Padding(
                        key: _chipKeys[t],
                        padding: const EdgeInsets.only(right: 4),
                        child: _SubTab(label: t.label, selected: _tab == t, onTap: () => _goTab(t)),
                      ),
                  ]),
                ),
              )),
            Expanded(
              child: PageView(
                key: const ValueKey('shopPager'),
                controller: _pages,
                onPageChanged: (i) {
                  if (!_chipJump && _tab != _tabs[i]) _goTab(_tabs[i], animate: false);
                },
                children: [for (final t in _tabs) _tabBody(t)],
              ),
            ),
          ]),
        );
      },
    );
  }

  /// 세 칸 카드의 가로세로 비율. 글자를 키우면 글([text]은 보통 크기일 때 글 높이)이 커진 만큼 카드도 길어진다.
  double _cardRatio(double ratio, double text) {
    final w = (MediaQuery.sizeOf(context).width - 36) / 3;
    return w / (w / ratio + text * math.max(0, MediaQuery.textScalerOf(context).scale(10) / 10 - 1));
  }

  Widget _snackGrid() {
    final left = c.snacksLeftToday;
    return ListView(padding: const EdgeInsets.all(10), children: [
      Text(
          left > 0 ? tr('오늘 간식 {p0}번 더 줄 수 있어요', {'p0': left}) : tr('오늘 간식은 다 먹었어요. 내일 또 줘요!'),
          key: const Key('snackLeft'), style: const TextStyle(fontSize: 12, color: Color(0xFF6F6152))),
      const SizedBox(height: 8),
      GridView.count(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        crossAxisCount: 3,
        mainAxisSpacing: 8,
        crossAxisSpacing: 8,
        childAspectRatio: _cardRatio(0.78, 36),
        children: [for (final s in snackCatalog) _snackCard(s, left > 0)],
      ),
    ]);
  }

  bool _feeding = false;

  Widget _snackCard(Snack s, bool canEat) {
    if (s.free) canEat = c.freeSnackReady;
    final enough = c.state.seeds >= s.price;
    return GestureDetector(
      key: Key('snack-${s.id}'),
      onTap: () async {
        if (!canEat) return _snack(s.free ? tr('무료 간식은 내일 또 받을 수 있어요.') : tr('오늘 간식은 다 먹었어요.'));
        if (!enough) return _snack(tr('씨앗이 모자라요.'));
        // 먹는 창이 뜨기 전에 또 누르면 간식을 두 번 사던 것(1-2 점검).
        if (_feeding) return;
        _feeding = true;
        try {
          final r = await c.feed(s.id);
          if (r != null && mounted) await showFeedDialog(context, c, r);
        } finally {
          _feeding = false;
        }
      },
      child: Opacity(
        opacity: canEat && enough ? 1 : 0.5,
        child: Container(
          decoration: BoxDecoration(
            color: s.free ? const Color(0xFFEAF7E4) : const Color(0xFFFFFBF2),
            border: Border.all(color: s.free ? const Color(0xFF7BC47F) : const Color(0xFFEADFCB), width: s.free ? 2 : 1),
            borderRadius: BorderRadius.circular(12),
          ),
          padding: const EdgeInsets.all(6),
          child: Column(children: [
            Expanded(child: Center(child: PixelImage(s.asset, size: 64))),
            FitText(s.name, style: const TextStyle(fontSize: 12)),
            const SizedBox(height: 2),
            // 좁은 폰에서는 가격 줄이 넘치지 않게 줄여서 맞춘다.
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                if (s.free)
                  Text(c.freeSnackReady ? tr('무료') : tr('내일 또'), style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Color(0xFF2F7A38)))
                else ...[
                  Image.asset(seedIcon, width: 14, height: 14, filterQuality: FilterQuality.none, semanticLabel: tr('씨앗')),
                  Text(' ${commas(s.price)}', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                ],
                const SizedBox(width: 6),
                Image.asset(sunIcon, width: 14, height: 14, filterQuality: FilterQuality.none, semanticLabel: tr('햇살')),
                Text(' +${s.sunshine}', style: const TextStyle(fontSize: 12)),
              ]),
            ),
          ]),
        ),
      ),
    );
  }

  Widget _eggGrid() {
    final open = c.eggShopOpen;
    // 장기 알은 그림을 다시 정할 때까지 상점에서 숨긴다(12-15 사용자: 그림이 맘에 안 듦).
    final list = [Species.sprout, ...Species.values.where((s) => s != Species.sprout && s.inShop)];
    // 글씨를 키우면 칸도 그만큼 길게(설명이 네 줄이라 칸 밖으로 넘쳤음, 1-2).
    final scale = math.max(1.0, MediaQuery.textScalerOf(context).scale(12) / 12);
    final eggW = (MediaQuery.sizeOf(context).width - 36) / 3;
    return ListView(padding: const EdgeInsets.all(10), children: [
      if (!open)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Text(keepWords(tr('새싹이가 꽃을 피우면 새 알을 살 수 있어요.')),
              key: const Key('eggNote'), style: const TextStyle(fontSize: 12, color: Color(0xFF6F6152))),
        ),
      GridView.count(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        crossAxisCount: 3,
        mainAxisSpacing: 8,
        crossAxisSpacing: 8,
        childAspectRatio: eggW / (eggW / 0.7 + 88 * (scale - 1)),
        children: [for (final sp in list) _eggCard(sp, open)],
      ),
    ]);
  }

  Widget _eggCard(Species sp, bool open) {
    final owned = c.ownsEgg(sp);
    final current = c.state.species == sp;
    final best = c.dexStage(sp);
    final stage = current ? c.stage : (owned ? (best ?? 0) : 0);
    final canBuy = open && !owned;
    return GestureDetector(
      key: Key('egg-${sp.name}'),
      onTap: () {
        if (current) return;
        if (owned) {
          _switchPet(sp);
        } else if (!open) {
          _snack(tr('새싹이가 꽃을 피우면 열려요.'));
        } else {
          _buyEgg(sp);
        }
      },
      child: Opacity(
        opacity: owned || canBuy ? 1 : 0.5,
        child: Container(
          decoration: BoxDecoration(
            color: current ? const Color(0xFFFFF1B8) : const Color(0xFFFFFBF2),
            border: Border.all(color: current ? inkColor : const Color(0xFFEADFCB), width: current ? 2 : 1),
            borderRadius: BorderRadius.circular(12),
          ),
          padding: const EdgeInsets.all(6),
          child: Column(children: [
            Expanded(child: Center(child: PetSprite(species: sp, stage: stage, size: 64))),
            Text(sp.label, maxLines: 1, overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
            // 큰 글씨에서 '키우…'처럼 잘리지 않게 줄여 맞춘다(1-2).
            FittedBox(fit: BoxFit.scaleDown, child: Text(tr('키우기 {p0}', {'p0': sp.difficultyLabel}), maxLines: 1, style: const TextStyle(fontSize: 12, color: Colors.black54))),
            FittedBox(fit: BoxFit.scaleDown, child: Text(sp == Species.sprout ? tr('금방 자라요') : tr('어른까지 {p0}', {'p0': c.growTimeLabel(sp)}),
                key: Key('eggTime-${sp.name}'),
                maxLines: 1,
                style: const TextStyle(fontSize: 12, color: Colors.black54))),
            const SizedBox(height: 2),
            if (current)
              FittedBox(fit: BoxFit.scaleDown, child: Text(tr('키우는 중'), maxLines: 1, style: const TextStyle(fontSize: 12, color: Color(0xFF2F7A38), fontWeight: FontWeight.bold)))
            else if (owned)
              FittedBox(fit: BoxFit.scaleDown, child: Text(tr('데려오기'), maxLines: 1, style: const TextStyle(fontSize: 12, color: Color(0xFF3E6FB0), fontWeight: FontWeight.bold)))
            else
              _price(sp.eggPrice),
          ]),
        ),
      ),
    );
  }

  Future<void> _buyEgg(Species sp) async {
    final cur = c.state.petName ?? tr('지금 펫');
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        scrollable: true, // 작은 폰·큰 글씨에서 넘치지 않게(1-2)
        title: Text(tr('{p0} 알', {'p0': sp.label})),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          PetSprite(species: sp, stage: 0, size: 112),
          const SizedBox(height: 8),
          // 12-22 점검: 설명은 한 줄로(사용자: 불필요한 설명이 많다).
          Text(tr('키우기 {p0} · 어른까지 {p1}', {'p0': sp.difficultyLabel, 'p1': c.growTimeLabel(sp)}),
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 12, color: Colors.black54)),
          const SizedBox(height: 8),
          Text(keepWords(c.state.seeds >= sp.eggPrice ? tr('씨앗 {p0}개로 살까요?\n{p1|은} 쉬러 가요. 언제든 다시 데려올 수 있어요.', {'p0': commas(sp.eggPrice), 'p1': cur}) : _priceLine(sp.eggPrice, c.state.seeds)),
              textAlign: TextAlign.center),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(tr('그만두기'))),
          FilledButton(
            key: const Key('confirmBuy'),
            onPressed: c.state.seeds >= sp.eggPrice ? () => Navigator.pop(ctx, true) : null,
            child: Text(tr('사기')),
          ),
        ],
      ),
    );
    if (ok != true) return;
    final leaving = c.state.petName;
    if (await c.buyEgg(sp)) {
      SfxPlayer.play(Sfx.buy);
      if (!mounted) return;
      // 풍선 배달 장면 → 이름 짓기
      final name = await showEggArrival(context, species: sp, leaving: leaving);
      if (name != null) await c.renamePet(name);
      _snack(tr('{p0|이} 집에 왔어요! 기록하면 곧 깨어나요.', {'p0': name ?? sp.defaultPetName}));
      widget.onGoHome?.call();
    }
  }

  Future<void> _switchPet(Species sp) async {
    final back = (c.state.parked[sp.name]?['name'] as String?) ?? sp.defaultPetName;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        scrollable: true, // 작은 폰·큰 글씨에서 넘치지 않게(1-2)
        title: Text(tr('{p0} 데려오기', {'p0': back})),
        content: Text(keepWords(tr('{p0|은} 쉬러 가고 {p1|을} 다시 키워요. 자란 만큼 그대로 이어져요.', {'p0': c.state.petName ?? tr('지금 펫'), 'p1': back}))),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(tr('그만두기'))),
          FilledButton(
            key: const Key('confirmSwitch'),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(tr('데려오기')),
          ),
        ],
      ),
    );
    if (ok == true && await c.switchPet(sp)) {
      SfxPlayer.play(Sfx.tap);
      _snack(tr('{p0|이} 돌아왔어요!', {'p0': back}));
      widget.onGoHome?.call();
    }
  }

  Widget _themeList() {
    if (!c.roomOpen(_themeRoom)) _themeRoom = startRoomId;
    // 세트 상품은 뺐다(12-22 사용자: 벽지·바닥 따로면 충분).
    final list = [for (final sk in _skinMode == 2 ? houseFloors : houseWallpapers) if (!_ownedOnly || c.ownsSkin(sk)) sk];
    return CustomScrollView(slivers: [
      SliverPadding(
        padding: const EdgeInsets.fromLTRB(10, 8, 10, 0),
        sliver: SliverToBoxAdapter(
          child: SegmentedButton<int>(
            key: const Key('skinMode'),
            showSelectedIcon: false,
            style: const ButtonStyle(visualDensity: VisualDensity(vertical: -3), tapTargetSize: MaterialTapTargetSize.shrinkWrap),
            segments: [
              ButtonSegment(value: 1, label: Text(tr('벽지'))),
              ButtonSegment(value: 2, label: Text(tr('바닥'))),
            ],
            selected: {_skinMode},
            onSelectionChanged: (v) => setState(() => _skinMode = v.first),
          ),
        ),
      ),
      SliverPadding(
        padding: const EdgeInsets.all(10),
        sliver: SliverGrid.count(
          crossAxisCount: 2,
          mainAxisSpacing: 8,
          crossAxisSpacing: 8,
          childAspectRatio: 1.32,
          children: [for (final sk in list) _skinCard(sk)],
        ),
      ),
    ]);
  }

  /// 벽지·바닥 칸: 안 가졌으면 눌러서 발라 보고, 가졌으면 눌러서 바로 바른다(12-29: 한 줄에 하나라 스물몇 가지를 한참 내려야 했음).
  Widget _skinCard(HouseSkin sk) {
    final owned = c.ownsSkin(sk);
    final using = (sk.floor ? c.floorOfRoom(_themeRoom) : c.themeOfRoom(_themeRoom)) == sk.id;
    final trying = _trySkin?.ownKey == sk.ownKey;
    // 기본 벽지·바닥 그림은 방마다 다르니 고른 방의 것을 보여 준다.
    final thumb = sk.id == 'basic' ? 'assets/house/themes/basic_${sk.floor ? 'floor' : 'wall'}_$_themeRoom.png' : sk.thumb;
    return GestureDetector(
      key: Key('skin-${sk.floor ? 'floor' : 'wall'}-${sk.id}'),
      onTap: () async {
        setState(() {
          _selected = null;
          _wallSel = null;
        });
        if (!owned) return _buySkin(sk);
        setState(_endTry);
        if (using) return;
        await _edit(() => c.applySkin(sk.id, floor: sk.floor, roomId: _themeRoom));
        SfxPlayer.play(Sfx.tap);
      },
      child: Container(
        padding: const EdgeInsets.all(6),
        decoration: BoxDecoration(
          // 미리 발라 보는 칸은 노란 테두리.
          color: using ? const Color(0xFFFFF1B8) : const Color(0xFFFFFBF2),
          border: Border.all(color: trying ? const Color(0xFFFFB000) : (using ? inkColor : const Color(0xFFEADFCB)), width: using || trying ? 2.5 : 1),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(children: [
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: Image.asset(thumb, width: double.infinity, fit: BoxFit.cover, filterQuality: FilterQuality.none),
            ),
          ),
          const SizedBox(height: 4),
          _cardName(sk.name),
          const SizedBox(height: 1),
          if (using)
            FittedBox(fit: BoxFit.scaleDown, child: Text(tr('발라져 있음'), maxLines: 1, style: const TextStyle(fontSize: 12, color: Color(0xFF2F7A38), fontWeight: FontWeight.bold)))
          else if (owned)
            FittedBox(fit: BoxFit.scaleDown, child: Text(tr('가지고 있음'), maxLines: 1, style: const TextStyle(fontSize: 12, color: Colors.black54)))
          else
            _price(sk.price),
        ]),
      ),
    );
  }

  /// 안 가진 벽지·바닥을 누르면 먼저 그 방에 발라 본다(사기 전 미리 보기).
  Future<void> _buySkin(HouseSkin sk) async {
    setState(() {
      _endTry();
      _trySkin = _trySkin?.ownKey == sk.ownKey ? null : sk;
    });
  }


  /// 벽에 걸린 장식을 눌렀을 때. 걸 장식을 고른 중이고 남은 게 있으면 그 자리에 바꿔 걸고, 아니면 누른 장식을 고른다.
  Future<void> _tapWallItem(String id, String slot) async {
    if (_trying != null || _trySkin != null) return; // 미리 보던 것이 창문을 스쳐 눌렀다고 사라지지 않게(1-2)
    if (_tryWall case final w?) {
      if (!w.motto) _moveTryWall(slot);
      return;
    }
    final cur = _tab == ShopTab.wall ? _wallSel : null;
    if (cur != null && cur != id && c.wallHungCount(cur) < c.wallCount(cur) && await _edit(() => c.replaceWall(cur, slot))) {
      SfxPlayer.play(Sfx.drop);
      _snack(tr('{p0|을} 떼고 바꿔 걸었어요.', {'p0': wallItemById(id)!.name}));
      return;
    }
    // 탭 이름만 바뀌고 아래 목록은 그대로이던 것(12-24 점검) → 목록 장도 넘긴다.
    if (_tab != ShopTab.wall) _goTab(ShopTab.wall);
    if (!mounted) return;
    setState(() {
      _wallSel = id;
      _selected = null;
      // 누른 장식이 걸린 방을 본다(1-2: 다른 방으로 화면이 돌아갔음).
      if (houseWallSlotById(slot)?.room case final r?) _themeRoom = r;
    });
  }

  /// 아무것도 안 고른 때의 막대: 방이 여럿이면 방 고르기, 하나면 짧은 안내. 오른쪽엔 '가진 것만'.
  Widget _idleBar() {
    if (_tab == ShopTab.snack || _tab == ShopTab.egg) return const SizedBox();
    final rooms = [for (final r in houseRooms) if (c.roomOpen(r.id) && r.themeable) r];
    if (!c.roomOpen(_themeRoom)) _themeRoom = startRoomId;
    final hint = switch (_tab) {
      ShopTab.rooms => houseNextRoom(c.state.rooms) == null ? tr('방을 모두 지었어요') : tr('점선 자리를 눌러도 방을 붙일 수 있어요'),
      ShopTab.theme => tr('누르면 방에 발라 볼 수 있어요'),
      ShopTab.wall => tr('누르면 벽에 걸어 볼 수 있어요'),
      _ => tr('가구를 끌어서 옮겨요'),
    };
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10),
      child: Row(children: [
        Expanded(
          child: _tab == ShopTab.rooms || rooms.length < 2
              ? Text(hint, textAlign: _tab == ShopTab.rooms ? TextAlign.center : TextAlign.left, maxLines: 2, style: const TextStyle(fontSize: 13, color: Color(0xFF6F6152)))
              : _RoomChips(rooms: rooms, selected: _themeRoom, onPick: _showRoom),
        ),
        if (_tab != ShopTab.rooms) ...[
          const SizedBox(width: 6),
          _OwnedToggle(on: _ownedOnly, onTap: () => setState(() => _ownedOnly = !_ownedOnly)),
        ],
      ]),
    );
  }

  /// '가진 것만'인데 이 칸에 가진 게 없을 때.
  Widget _emptyOwned() => Center(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Text(tr('이 칸엔 아직 가진 게 없어요'), key: const Key('ownedEmpty'), style: const TextStyle(fontSize: 13, color: Color(0xFF6F6152))),
        ),
      );

  /// 물건 값. 지금 씨앗으로 못 사면 흐리게(눌러서 미리 보는 건 된다).
  Widget _price(int price) => Opacity(
        opacity: c.state.seeds >= price ? 1 : 0.45,
        // 큰 글씨에서 다섯 자리 값이 칸을 넘치지 않게 줄여 맞춘다(1-2).
        child: FittedBox(fit: BoxFit.scaleDown, child: Row(mainAxisSize: MainAxisSize.min, children: [
          Image.asset(seedIcon, width: 14, height: 14, filterQuality: FilterQuality.none, semanticLabel: tr('씨앗')),
          const SizedBox(width: 3),
          Text(commas(price), style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
        ])),
      );

  /// 칸 아래 이름: 긴 이름은 잘리지 않게 조금 줄인다.
  Widget _cardName(String name) =>
      FittedBox(fit: BoxFit.scaleDown, child: Text(name, maxLines: 1, style: const TextStyle(fontSize: 12)));

  Widget _wallBar() {
    final w = wallItemById(_wallSel!)!;
    final n = c.wallCount(w.id), hung = c.wallHungCount(w.id);
    if (w.motto) {
      // 다짐 액자는 자리가 하나라 더 사기·옮기기 대신 '바꿔 걸기'만.
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8),
        child: Row(children: [
          Expanded(
            child: Text(hung > 0 ? tr('{p0} · 걸려 있어요', {'p0': w.name}) : tr('{p0} · 액자 자리를 눌러 바꿔 걸어요', {'p0': w.name}),
                key: const Key('wallCount'), maxLines: 2, style: const TextStyle(fontSize: 13)),
          ),
          FilledButton.icon(
            key: const Key('wallDone'),
            style: FilledButton.styleFrom(visualDensity: VisualDensity.compact),
            onPressed: () => setState(() => _wallSel = null),
            icon: const Icon(Icons.check, size: 18),
            label: Text(tr('완료')),
          ),
        ]),
      );
    }
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: Row(children: [
        Expanded(
          // 이름과 개수를 두 줄로(12-22 점검: 한 줄이면 단추 셋 옆에서 잘림).
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            FitText(w.name, alignment: Alignment.centerLeft, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
            FitText(tr('{p0}/{p1}개 걸림', {'p0': hung, 'p1': n}),
                key: const Key('wallCount'), alignment: Alignment.centerLeft, style: const TextStyle(fontSize: 11, color: Colors.black54)),
          ]),
        ),
        // 단추 셋이 좁은 폰·큰 글씨에서 넘치면 함께 조금 줄인다(1-2).
        ConstrainedBox(constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width - 16 - 72), child: FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerRight, child: Row(mainAxisSize: MainAxisSize.min, children: [
        // 눈에 잘 띄게 테두리 단추 + 씨앗 그림(12-23 사용자: 더 사기가 잘 안 보임).
        OutlinedButton.icon(
          key: const Key('wallBuyMore'),
          style: OutlinedButton.styleFrom(
              visualDensity: VisualDensity.compact,
              padding: const EdgeInsets.symmetric(horizontal: 10),
              side: const BorderSide(color: inkColor, width: 1.5),
              foregroundColor: inkColor),
          icon: const Icon(Icons.add, size: 16),
          onPressed: c.state.seeds >= w.price
              ? () => _once(() async {
                  if (!await _confirmWallBuy(w, more: true)) return;
                  if (await c.buyWall(w.id)) {
                    SfxPlayer.play(Sfx.buy);
                    _snack(tr('{p0} 하나 더! 다른 벽에도 걸어 보세요.', {'p0': w.name}));
                  }
                })
              : null,
          label: Text(tr('더 사기 {p0}', {'p0': commas(w.price)})),
        ),
        if (hung > 0)
          TextButton(
            key: const Key('wallTakeDown'),
            onPressed: () => _edit(() => c.takeDownWall(w.id)),
            child: Text(hung > 1 ? tr('모두 떼기') : tr('떼기')),
          ),
        FilledButton.icon(
          key: const Key('wallDone'),
          style: FilledButton.styleFrom(visualDensity: VisualDensity.compact),
          onPressed: () => setState(() => _wallSel = null),
          icon: const Icon(Icons.check, size: 18),
          label: Text(tr('완료')),
        ),
        ]))),
      ]),
    );
  }

  /// 막대 오른쪽 단추들. 영어·큰 글씨로 길어지면 이름 자리는 남기고 단추를 통째로 줄인다.
  Widget _barButtons(List<Widget> children) => ConstrainedBox(
        constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width - 24 - 84),
        child: FittedBox(fit: BoxFit.scaleDown, child: Row(mainAxisSize: MainAxisSize.min, children: children)),
      );

  /// 벽 장식 사기 확인(처음 살 때와 '더 사기' 모두. 12-23 사용자: 더 사기가 묻지 않고 바로 사져서 별로).
  Future<bool> _confirmWallBuy(WallItem w, {bool more = false}) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        scrollable: true, // 작은 폰·큰 글씨에서 넘치지 않게(1-2)
        title: Text(more ? tr('{p0} 하나 더', {'p0': w.name}) : w.name),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          PixelImage(w.asset, size: 120),
          const SizedBox(height: 8),
          Text(_priceLine(w.price, c.state.seeds) +
              (w.window ? tr('\n창문으로는 시간 따라 바뀌는 하늘이 보여요.') : '')),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(tr('그만두기'))),
          FilledButton(
            key: const Key('confirmBuy'),
            onPressed: c.state.seeds >= w.price ? () => Navigator.pop(ctx, true) : null,
            child: Text(tr('사기')),
          ),
        ],
      ),
    );
    return ok == true;
  }

  Widget _wallGrid() {
    final list = [for (final w in wallCatalog) if (!_ownedOnly || c.ownsWall(w)) w];
    return GridView.count(
        crossAxisCount: 3,
        padding: const EdgeInsets.all(10),
        mainAxisSpacing: 8,
        crossAxisSpacing: 8,
        childAspectRatio: _cardRatio(0.78, 36),
        children: [
          for (final w in list)
            Builder(builder: (context) {
              final owned = c.ownsWall(w);
              final hung = c.wallHungCount(w.id);
              final selected = _wallSel == w.id || _tryWall?.id == w.id;
              return GestureDetector(
                key: Key('wallItem-${w.id}'),
                onTap: () async {
                  if (!owned) return _tryWall?.id == w.id ? setState(_endTry) : _startTryWall(w);
                  setState(() {
                    _endTry();
                    _selected = null;
                  });
                  if (w.motto) {
                    setState(() => _wallSel = w.id);
                    if (await _edit(() => c.setMottoFrame(w.id))) {
                      SfxPlayer.play(Sfx.tap);
                      _snack(tr('다짐 액자를 {p0|로} 바꿨어요.', {'p0': w.name}));
                    }
                    return;
                  }
                  setState(() => _wallSel = selected ? null : w.id);
                  // 다른 방에 걸려 있으면 그 방 벽을 보여 준다.
                  if (_wallSel == w.id && hung > 0 && hung >= c.wallCount(w.id)) {
                    final rooms = {for (final e in c.state.wall.entries) if (e.value == w.id) houseWallSlotById(e.key)?.room};
                    if (rooms.whereType<int>().firstOrNull case final r? when !rooms.contains(_themeRoom)) _showRoom(r);
                  }
                  if (_wallSel == w.id && c.wallHungCount(w.id) < c.wallCount(w.id) && !_anyWallFits(w.id)) {
                    _snack(tr('벽에 빈 칸이 모자라요. 걸린 장식을 끌어서 옮기거나 떼 보세요.'));
                  }
                },
                child: Container(
                  decoration: BoxDecoration(
                    color: selected ? const Color(0xFFFFF1B8) : const Color(0xFFFFFBF2),
                    border: Border.all(color: selected ? inkColor : const Color(0xFFEADFCB), width: selected ? 2 : 1),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  padding: const EdgeInsets.all(6),
                  child: Column(children: [
                    Expanded(child: Center(child: PixelImage(w.asset, size: 76))),
                    _cardName(w.name),
                    const SizedBox(height: 2),
                    if (owned)
                      // 영어·좁은 폰에서 두 줄로 넘어가지 않게 줄여 맞춘다(12-29).
                      FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(tr('{p0}개 · 벽에 {p1}', {'p0': c.wallCount(w.id), 'p1': hung}),
                              style: TextStyle(fontSize: 12, color: hung > 0 ? const Color(0xFF2F7A38) : Colors.black54)))
                    else
                      _price(w.price),
                  ]),
                ),
              );
            }),
        ],
      );
  }



  /// 여러 개 살 수 있는 가구 하나 더(확인 창 → 사서 빈자리에 놓고 고름).
  Future<void> _buyAnother(FurnitureItem f) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        scrollable: true, // 작은 폰·큰 글씨에서 넘치지 않게(1-2)
        title: Text(tr('{p0} 하나 더', {'p0': f.name})),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          PixelImage(houseShopAsset(f.id), size: 112),
          const SizedBox(height: 8),
          Text(tr('지금 {p0}개 가지고 있어요.', {'p0': c.furnitureCount(f.id)}), style: const TextStyle(fontSize: 12, color: Colors.black54)),
          Text(_priceLine(furnitureCopyPrice(f), c.state.seeds), textAlign: TextAlign.center),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(tr('그만두기'))),
          FilledButton(
            key: const Key('confirmBuy'),
            onPressed: c.state.seeds >= furnitureCopyPrice(f) ? () => Navigator.pop(ctx, true) : null,
            child: Text(tr('사기')),
          ),
        ],
      ),
    );
    if (ok != true) return;
    final k = await c.buyAnother(f.id);
    if (k == null) return;
    SfxPlayer.play(Sfx.buy);
    if (!mounted) return;
    setState(() {
      _endTry();
      _wallSel = null;
      _selected = k;
    });
    final told = await _autoPlace(k);
    // 보던 방이 꽉 차 옆방에 놓였으면 그 방을 보여 준다.
    if (c.placementOf(k) case final p?) _showPlaced(p);
    if (!told) _snack(tr('{p0|을} 하나 더 샀어요! 끌어서 원하는 자리로 옮겨 보세요.', {'p0': f.name}));
  }

  Widget _card(FurnitureItem f) {
    final owned = c.owns(f.id);
    final multi = owned && furnitureMulti(f.id);
    final count = owned ? c.furnitureCount(f.id) : 0;
    final placedN = [for (final p in c.state.house) if (p.itemId == f.id) p].length;
    final selected = _selected != null && furnitureKeyParts(_selected!).$1 == f.id;
    return GestureDetector(
      key: Key('item-${f.id}'),
      onTap: () async {
        if (!owned) return _trying == f.id ? setState(_endTry) : _buy(f);
        setState(_endTry);
        if (selected) return setState(() => _selected = null);
        // 안 놓은 것이 있으면 그걸 꺼내 놓고, 다 놓였으면 첫 개를 고른다.
        final k = c.spareFurnitureKey(f.id) ?? f.id;
        setState(() => _selected = k);
        await _autoPlace(k);
        if (c.placementOf(k) case final p?) _showPlaced(p);
      },
      child: Stack(children: [
        Positioned.fill(
          child: Container(
            decoration: BoxDecoration(
              color: selected ? const Color(0xFFFFF1B8) : const Color(0xFFFFFBF2),
              border: Border.all(color: selected ? inkColor : const Color(0xFFEADFCB), width: selected ? 2 : 1),
              borderRadius: BorderRadius.circular(12),
            ),
            padding: const EdgeInsets.all(6),
            child: Column(children: [
              Expanded(child: Center(child: PixelImage(houseShopAsset(f.id), size: 76))),
              _cardName(f.name),
              const SizedBox(height: 2),
              if (owned)
                FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                    count > 1
                        ? tr('{p0}개 · 집에 {p1}', {'p0': count, 'p1': placedN})
                        : (placedN > 0 ? tr('집에 있음') : tr('가지고 있음')),
                    style: TextStyle(fontSize: 12, color: placedN > 0 ? const Color(0xFF2F7A38) : Colors.black54)))
              else
                _price(f.price),
            ]),
          ),
        ),
        // 여러 개 살 수 있는 가구는 가진 뒤 오른쪽 위에 '+' 단추(12-23 사용자: 여러 개 사기).
        if (multi && count < furnitureMaxCopies)
          Positioned(
            top: 4,
            right: 4,
            child: GestureDetector(
              key: Key('more-${f.id}'),
              onTap: () => _once(() => _buyAnother(f)),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: const Color(0xFFFFC533),
                  border: Border.all(color: inkColor, width: 1.5),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  const Icon(Icons.add, size: 12, color: inkColor),
                  Text(tr('더 사기'), style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: inkColor)),
                ]),
              ),
            ),
          ),
      ]),
    );
  }

}


/// 상점 큰 묶음: 가구 / 집 꾸미기 / 간식 / 알. 아이콘은 앱 안의 도트 그림.
enum _ShopGroup {
  furniture('가구', 'assets/furniture/desk_wood.png', [ShopTab.study, ShopTab.exercise, ShopTab.bed, ShopTab.hobby, ShopTab.decor, ShopTab.living]),
  house('집 꾸미기', 'assets/house/wall/win_basic.png', [ShopTab.rooms, ShopTab.theme, ShopTab.wall]),
  snack('간식', 'assets/snacks/cookie.png', [ShopTab.snack]),
  egg('알', 'assets/pets/cat/stage1.png', [ShopTab.egg]);

  const _ShopGroup(this.koLabel, this.icon, this.tabs);
  final String koLabel;
  String get label => tr(koLabel);
  final String icon;
  final List<ShopTab> tabs;

  static _ShopGroup of(ShopTab t) => values.firstWhere((g) => g.tabs.contains(t));
}

/// 서랍 탭: 고른 탭은 아래 선반과 이어지고(바닥선 없음) 조금 솟아 있다.
class _GroupTab extends StatelessWidget {
  const _GroupTab({super.key, required this.group, required this.selected, required this.onTap});
  final _ShopGroup group;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    const side = BorderSide(color: inkColor, width: 2);
    return Semantics(button: true, selected: selected, child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        curve: Curves.easeOut,
        height: selected ? 58 : 50,
        // 테두리는 한 번에 바꾼다(아래 선만 없는 둥근 테두리는 서서히 바뀌는 동안 그릴 수 없어 오류가 났음, 12-29).
        child: DecoratedBox(
          decoration: BoxDecoration(
          color: selected ? const Color(0xFFFFFAF2) : const Color(0xFFF1E1BD),
          borderRadius: const BorderRadius.vertical(top: Radius.circular(12)),
          border: Border(top: side, left: side, right: side, bottom: selected ? BorderSide.none : side),
        ),
        child: Padding(padding: const EdgeInsets.symmetric(horizontal: 4), child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          Opacity(
            opacity: selected ? 1 : 0.75,
            child: Image.asset(group.icon, width: 24, height: 24, fit: BoxFit.contain, filterQuality: FilterQuality.none, excludeFromSemantics: true),
          ),
          const SizedBox(width: 3),
          Flexible(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(group.label,
                  style: TextStyle(
                      fontSize: 13,
                      color: selected ? inkColor : const Color(0xFF6F6152),
                      fontWeight: selected ? FontWeight.w800 : FontWeight.w600)),
            ),
          ),
        ])),
        ),
      ),
    ));
  }
}

/// 방 고르기 칩. 고른 방의 칩이 가려져 있으면 보이게 민다(방이 여럿이면 뒤쪽 칩이 화면 밖이었음, 1-2).
class _RoomChips extends StatefulWidget {
  const _RoomChips({required this.rooms, required this.selected, required this.onPick});
  final List<HouseRoom> rooms;
  final int selected;
  final void Function(int id) onPick;

  @override
  State<_RoomChips> createState() => _RoomChipsState();
}

class _RoomChipsState extends State<_RoomChips> {
  final _sel = GlobalKey();

  void _reveal() => WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_sel.currentContext case final ctx? when mounted) Scrollable.ensureVisible(ctx, alignment: 0.5, duration: const Duration(milliseconds: 200));
      });

  @override
  void initState() {
    super.initState();
    _reveal();
  }

  @override
  void didUpdateWidget(_RoomChips old) {
    super.didUpdateWidget(old);
    if (old.selected != widget.selected) _reveal();
  }

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(children: [
          for (final r in widget.rooms)
            Padding(
              key: r.id == widget.selected ? _sel : null,
              padding: const EdgeInsets.only(right: 4),
              child: _SubTab(key: Key('themeRoom-${r.id}'), label: r.name, selected: r.id == widget.selected, onTap: () => widget.onPick(r.id)),
            ),
        ]),
      );
}

/// 묶음 안의 작은 탭: 테두리 없이 글자만, 고른 것은 노란 바탕.
class _SubTab extends StatelessWidget {
  const _SubTab({super.key, required this.label, required this.selected, required this.onTap});
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(button: true, selected: selected, child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 140),
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
        decoration: BoxDecoration(
          color: selected ? const Color(0xFFFFF1B8) : Colors.transparent,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: selected ? inkColor : Colors.transparent, width: 1.5),
        ),
        child: Text(label,
            style: TextStyle(
                fontSize: 14,
                color: selected ? inkColor : const Color(0xFF6F6152),
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500)),
      ),
    ));
  }
}

/// '가진 것만' 켜고 끄기.
class _OwnedToggle extends StatelessWidget {
  const _OwnedToggle({required this.on, required this.onTap});
  final bool on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => GestureDetector(
        key: const Key('ownedOnly'),
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.fromLTRB(7, 5, 10, 5),
          decoration: BoxDecoration(
            color: on ? const Color(0xFFFFF1B8) : const Color(0xFFFFFBF2),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: on ? inkColor : const Color(0xFFD9CBB2), width: 1.5),
          ),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(on ? Icons.check_box_rounded : Icons.check_box_outline_blank_rounded, size: 16, color: on ? inkColor : const Color(0xFF6F6152)),
            const SizedBox(width: 3),
            Text(tr('가진 것만'), style: TextStyle(fontSize: 12, color: on ? inkColor : const Color(0xFF7A6A5A), fontWeight: on ? FontWeight.w700 : FontWeight.w500)),
          ]),
        ),
      );
}

(int, int) _themeFocus(HouseRoom r) => (r.x + r.w ~/ 2, r.y + r.h ~/ 2 - 1);

/// 살 수 있으면 확인 문구, 모자라면 얼마나 더 모아야 하는지(기록 1분 = 씨앗 1개).
String _priceLine(int price, int seeds) {
  if (seeds >= price) return tr('씨앗 {p0}개로 살까요?\n지금 가진 씨앗 {p1}개', {'p0': commas(price), 'p1': commas(seeds)});
  final need = price - seeds;
  final t = need < 60 ? tr('{p0}분', {'p0': need}) : (need % 60 == 0 ? tr('{p0}시간', {'p0': need ~/ 60}) : tr('{p0}시간 {p1}분', {'p0': need ~/ 60, 'p1': need % 60}));
  return tr('씨앗이 {p0}개 더 있어야 해요.\n{p1}쯤 더 기록하면 모여요.', {'p0': commas(need), 'p1': t});
}
