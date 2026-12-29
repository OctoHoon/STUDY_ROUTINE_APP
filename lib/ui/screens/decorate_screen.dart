import 'dart:math' as math;
import '../../l10n/tr.dart';
import 'package:flutter/material.dart';
import '../keep_words.dart';

import '../sfx.dart';
import '../../data/app_controller.dart';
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
      _pages
          .animateToPage(_tabs.indexOf(t), duration: const Duration(milliseconds: 260), curve: Curves.easeOut)
          .whenComplete(() => _chipJump = false);
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final ctx = _chipKeys[t]?.currentContext;
      if (ctx != null) {
        Scrollable.ensureVisible(ctx, alignment: 0.5, duration: const Duration(milliseconds: 200));
      }
    });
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
        return GridView.count(
          crossAxisCount: 3,
          padding: const EdgeInsets.all(10),
          mainAxisSpacing: 8,
          crossAxisSpacing: 8,
          childAspectRatio: 0.78,
          children: [
            for (final f in furnitureCatalog.where((f) => f.tab == t && hasHouseArt(f.id))) _card(f),
          ],
        );
    }
  }
  String? _wallSel; // 고른 벽 장식
  HousePreview? _preview;

  /// 사기 전에 집에 놓아 보는 가구(12-23 사용자: 사기 전에 미리 보기). 집엔 반투명으로 보이고 끌어서 옮길 수 있다.
  String? _trying;
  bool _skinsCached = false;
  HousePlacement? _tryAt;

  /// 사기 전에 방에 발라 보는 벽지·바닥.
  HouseSkin? _trySkin;

  void _endTry() {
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
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(m), duration: const Duration(milliseconds: 1600)));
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

  /// 이 칸에 놓인 가구(가구 먼저, 키 큰 가구는 그림이 솟은 위 칸도, 없으면 러그).
  HousePlacement? _furnitureAt(int tx, int ty) {
    for (final p in c.state.house.reversed) {
      if (p.tiles.contains((tx, ty)) && !p.item.flat) return p;
    }
    for (final p in c.state.house.reversed) {
      if (p.item.flat) continue;
      if ([1, 2, 3].any((k) => p.tiles.contains((tx, ty + k)))) return p;
    }
    for (final p in c.state.house) {
      if (p.tiles.contains((tx, ty))) return p;
    }
    return null;
  }

  bool _dragStart(int tx, int ty) {
    if (_tryAt case final t?) {
      if (!t.tiles.contains((tx, ty)) && !(!t.item.flat && [1, 2, 3].any((k) => t.tiles.contains((tx, ty + k))))) return false;
      _grab = (tx - t.x, ty - t.y);
      return true;
    }
    final sel = _selected == null ? null : c.placementOf(_selected!);
    // 고른 가구를 잡았으면 그 가구, 아니면 손가락 밑 가구를 골라 끈다.
    HousePlacement? p;
    if (sel != null && (sel.tiles.contains((tx, ty)) || (!sel.item.flat && [1, 2, 3].any((k) => sel.tiles.contains((tx, ty + k)))))) {
      p = sel;
    } else {
      p = _furnitureAt(tx, ty);
    }
    if (p == null) return false;
    final grabbed = p;
    _grab = (tx - grabbed.x, ty - grabbed.y);
    setState(() {
      _selected = grabbed.key;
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
      await c.place(id!, p.x, p.y);
      SfxPlayer.play(Sfx.drop);
    } else if (!ok) {
      _snack(tr('빨간 칸과 겹쳐서 놓을 수 없어요. 원래 자리로 돌아갔어요.'));
    }
    if (mounted) setState(() => _preview = null);
  }

  /// 아직 안 놓은 가구를 고르면 지금 보고 있는 곳에서 가장 가까운 빈자리에 먼저 놓는다(그다음 끌어서 옮긴다).
  /// 놓을 자리 찾기(놓지는 않음). under = 그 자리에 깔려면 넣어 둘 러그. 자리가 없으면 null.
  ((int, int), List<HousePlacement>)? _findSpot(String id) {
    final center = _stageKey.currentState?.viewCenterTile ?? houseRoomById(startRoomId).middle;
    final map = c.houseMap;
    final tiles = [
      for (final r in houseRooms)
        if (c.roomOpen(r.id))
          for (var x = r.left; x <= r.right; x++)
            for (var y = r.floorTop; y <= r.floorBottom; y++) (x, y),
    ]..sort((a, b) => ((a.$1 - center.$1).abs() + (a.$2 - center.$2).abs()).compareTo((b.$1 - center.$1).abs() + (b.$2 - center.$2).abs()));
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
  Future<bool> _placeAt(String id, (int, int) at, List<HousePlacement> under) async {
    for (final o in under) {
      await c.putAway(o.key);
    }
    await c.place(id, at.$1, at.$2);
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
      final (w, h) = t.size;
      setState(() => _tryAt = t.copyWith(x: tx - (w - 1) ~/ 2, y: ty - (h - 1)));
      return;
    }
    final id = _selected;
    if (id == null) {
      // 고른 가구가 없으면 누른 칸의 가구를 고른다(가구 먼저, 없으면 러그).
      for (final p in c.state.house.reversed) {
        if (p.tiles.contains((tx, ty)) && !p.item.flat) {
          setState(() {
            _selected = p.key;
            _wallSel = null;
          });
          return;
        }
      }
      // 키 큰 가구(책장 등)는 그림이 위 칸까지 솟아 있어, 그 그림을 눌러도 고른다.
      for (final p in c.state.house.reversed) {
        if (p.item.flat) continue;
        if ([1, 2, 3].any((k) => p.tiles.contains((tx, ty + k)))) {
          setState(() {
            _selected = p.key;
            _wallSel = null;
          });
          return;
        }
      }
      for (final p in c.state.house) {
        if (p.tiles.contains((tx, ty))) {
          setState(() {
            _selected = p.key;
            _wallSel = null;
          });
          return;
        }
      }
      return;
    }
    final cur = c.placementOf(id);
    final (w, h) = HousePlacement.ofKey(id, x: 0, y: 0, rot: cur?.rot ?? houseDefaultRot(furnitureKeyParts(id).$1)).size;
    // 누른 칸이 가구 아래 가운데쯤 오도록 맞춘다.
    final px = tx - (w - 1) ~/ 2;
    final py = ty - (h - 1);
    final ok = await c.place(id, px, py);
    if (!ok) {
      final p = HousePlacement.ofKey(id, x: px, y: py, rot: cur?.rot ?? houseDefaultRot(furnitureKeyParts(id).$1));
      setState(() => _preview = HousePreview(p, false));
      Future.delayed(const Duration(milliseconds: 700), () {
        if (mounted) setState(() => _preview = null);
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
      setState(() {
        _themeRoom = id;
        _builtFocus = _themeFocus(r);
      });
      _snack(tr('{p0|이} 생겼어요! 가구를 놓아 보세요.', {'p0': r.name}));
    }
  }

  Widget _roomList() {
    final next = houseNextRoom(c.state.rooms);
    return ListView(padding: const EdgeInsets.all(10), children: [
      for (final id in [startRoomId, ...houseBuildOrder])
        if (houseRoomById(id) case final r)
          Card(
            key: Key('room-${r.id}'),
            color: const Color(0xFFFFFBF2),
            child: ListTile(
              leading: Icon(c.roomOpen(r.id) ? Icons.meeting_room : Icons.add_home_outlined, color: inkColor),
              title: Text(r.name),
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
      _tryAt = HousePlacement(itemId: f.id, x: spot?.$1.$1 ?? center.$1, y: spot?.$1.$2 ?? center.$2);
    });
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
    setState(() {
      _endTry();
      _selected = id;
    });
    if (!await _placeAt(id, (at.x, at.y), under)) _snack(tr('{p0|을} 샀어요! 끌어서 원하는 자리로 옮겨 보세요.', {'p0': f.name}));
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

  Widget _tryBar() {
    final f = furnitureById(_trying!)!;
    final enough = c.state.seeds >= f.price;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Row(children: [
        Expanded(
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(f.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700)),
            Text(enough ? tr('미리 놓아 봤어요 · 끌어서 옮겨 봐요') : tr('씨앗이 {p0}개 모자라요', {'p0': commas(f.price - c.state.seeds)}),
                maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 11, color: Color(0xFF8A7A6A))),
          ]),
        ),
        if (houseTurnCount(f.id) > 1)
          IconButton(
            key: const Key('tryRotate'),
            tooltip: tr('돌리기'),
            onPressed: _rotateTry,
            icon: const Icon(Icons.rotate_90_degrees_ccw, size: 20),
          ),
        TextButton(key: const Key('tryCancel'), onPressed: () => setState(_endTry), child: Text(tr('그만두기'))),
        FilledButton.icon(
          key: const Key('tryBuy'),
          style: FilledButton.styleFrom(visualDensity: VisualDensity.compact),
          onPressed: enough ? _buyTried : null,
          icon: Image.asset(seedIcon, width: 14, height: 14, filterQuality: FilterQuality.none, semanticLabel: tr('씨앗')),
          label: Text(tr('{p0} 사기', {'p0': commas(f.price)})),
        ),
      ]),
    );
  }

  Widget _trySkinBar() {
    final sk = _trySkin!;
    final room = houseRoomById(_themeRoom);
    final enough = c.state.seeds >= sk.price;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Row(children: [
        Expanded(
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(sk.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700)),
            Text(enough ? tr('{p0}에 미리 발라 봤어요', {'p0': room.name}) : tr('씨앗이 {p0}개 모자라요', {'p0': commas(sk.price - c.state.seeds)}),
                maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 11, color: Color(0xFF8A7A6A))),
          ]),
        ),
        TextButton(key: const Key('tryCancel'), onPressed: () => setState(_endTry), child: Text(tr('그만두기'))),
        FilledButton.icon(
          key: const Key('tryBuy'),
          style: FilledButton.styleFrom(visualDensity: VisualDensity.compact),
          onPressed: enough
              ? () async {
                  if (await c.buySkin(sk.id, floor: sk.floor, roomId: _themeRoom)) {
                    SfxPlayer.play(Sfx.buy);
                    setState(_endTry);
                    _snack(tr('{p0}에 {p1|을} 발랐어요!', {'p0': room.name, 'p1': sk.name}));
                  }
                }
              : null,
          icon: Image.asset(seedIcon, width: 14, height: 14, filterQuality: FilterQuality.none, semanticLabel: tr('씨앗')),
          label: Text(tr('{p0} 사기', {'p0': commas(sk.price)})),
        ),
      ]),
    );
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
            title: Text(tr('상점 · 꾸미기')),
            actions: [
              Padding(
                padding: const EdgeInsets.only(right: 12),
                child: CurrencyChip(icon: seedIcon, value: st.seeds, label: tr('씨앗')),
              ),
            ],
          ),
          body: Column(children: [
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
              onRoomTap: _tab == ShopTab.rooms ? _buyRoom : null,
              wideView: _tab == ShopTab.rooms,
              roomPrice: (id) => houseRoomById(id).price,
              roomThemes: _trySkin != null && !_trySkin!.floor ? {...st.roomThemes, _themeRoom: _trySkin!.id} : st.roomThemes,
              roomFloors: _trySkin != null && _trySkin!.floor ? {...st.roomFloors, _themeRoom: _trySkin!.id} : st.roomFloors,
              // 벽지를 고를 때 벽이 잘리지 않게 방 가운데보다 조금 위를 본다.
              focusTile: _tab == ShopTab.theme || _tab == ShopTab.wall ? _themeFocus(houseRoomById(_themeRoom)) : _builtFocus,
              wall: st.wall,
              motto: st.goal,
              // 다짐 액자는 자리가 하나라 고리 표시 없이 바로 바꿔 건다.
              wallPick: _tab == ShopTab.wall && _wallSel != null && c.ownsWall(wallItemById(_wallSel!)!) && !wallItemById(_wallSel!)!.motto,
              wallPickId: _wallSel,
              onWallMove: (from, to) async {
                if (await c.moveWall(from, to)) {
                  SfxPlayer.play(Sfx.drop);
                } else {
                  _snack(tr('그 칸엔 걸 수 없어요(다른 장식·문과 겹쳐요).'));
                }
              },
              // 탭 이름만 바뀌고 아래 목록은 그대로이던 것(12-24 점검) → 목록 장도 넘긴다.
              onWallItemTap: (id) {
                if (_tab != ShopTab.wall) _goTab(ShopTab.wall);
                setState(() {
                  _wallSel = id;
                  _selected = null;
                });
              },
              onWallSlotTap: (slot) async {
                final id = _wallSel;
                if (id == null) return;
                await c.hangWall(id, slot);
                SfxPlayer.play(Sfx.tap);
              },
            ),
            Container(height: 2, color: inkColor),
            SizedBox(
              // 간식·알 탭은 안내가 없으니 빈 줄을 남기지 않는다.
              height: (_tab == ShopTab.snack || _tab == ShopTab.egg) && sel == null ? 0 : 52,
              // 가구를 고르면 어느 탭이든 넣기·돌리기 막대(12-22 사용자: 벽 장식 탭에선 가구를 눌러도 안 됨).
              child: _trying != null
                  ? _tryBar()
                  : _trySkin != null
                  ? _trySkinBar()
                  : _tab == ShopTab.wall && sel == null
                  ? _wallBar()
                  : sel == null
                  ? Center(
                      child: Text(switch (_tab) {
                        ShopTab.rooms => tr('점선 자리를 눌러도 방을 붙일 수 있어요'),
                        ShopTab.theme => tr('방을 먼저 고르고 벽지·바닥을 골라요'),
                        ShopTab.snack || ShopTab.egg => '',
                        _ => tr('가구를 끌어서 옮겨요'),
                      },
                          style: const TextStyle(fontSize: 13, color: Color(0xFF8A7A6A))))
                  : Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      child: Row(children: [
                        Expanded(
                          // 좁은 화면에서 잘리지 않게 이름 아래 작은 안내 한 줄.
                          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text(sel.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700)),
                            Text(selPlaced == null ? tr('놓을 칸을 눌러요') : tr('끌어서 옮겨요'),
                                maxLines: 1, style: const TextStyle(fontSize: 11, color: Color(0xFF8A7A6A))),
                          ]),
                        ),
                        if (selPlaced != null) ...[
                          TextButton.icon(
                            key: const Key('rotateButton'),
                            onPressed: () async {
                              if (!await c.rotate(_selected!)) _snack(tr('돌릴 자리가 없어요.'));
                            },
                            icon: const Icon(Icons.rotate_90_degrees_ccw, size: 18),
                            label: Text(tr('돌리기')),
                          ),
                          TextButton.icon(
                            key: const Key('putAwayButton'),
                            onPressed: () async {
                              await c.putAway(_selected!);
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
                    ),
            ),
            // 큰 묶음 탭 4개(서랍 탭) + 그 묶음의 작은 탭.
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 4, 10, 0),
              child: SizedBox(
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
              ),
            ),
            if (_ShopGroup.of(_tab).tabs.length > 1)
              SizedBox(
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
              ),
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

  Widget _snackGrid() {
    final left = c.snacksLeftToday;
    return ListView(padding: const EdgeInsets.all(10), children: [
      Text(
          left > 0 ? tr('오늘 간식 {p0}번 더 줄 수 있어요', {'p0': left}) : tr('오늘 간식은 다 먹었어요. 내일 또 줘요!'),
          key: const Key('snackLeft'), style: const TextStyle(fontSize: 12, color: Color(0xFF8A7A6A))),
      const SizedBox(height: 8),
      GridView.count(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        crossAxisCount: 3,
        mainAxisSpacing: 8,
        crossAxisSpacing: 8,
        childAspectRatio: 0.78,
        children: [for (final s in snackCatalog) _snackCard(s, left > 0)],
      ),
    ]);
  }

  Widget _snackCard(Snack s, bool canEat) {
    if (s.free) canEat = c.freeSnackReady;
    final enough = c.state.seeds >= s.price;
    return GestureDetector(
      key: Key('snack-${s.id}'),
      onTap: () async {
        if (!canEat) return _snack(s.free ? tr('무료 간식은 내일 또 받을 수 있어요.') : tr('오늘 간식은 다 먹었어요.'));
        if (!enough) return _snack(tr('씨앗이 모자라요.'));
        final r = await c.feed(s.id);
        if (r != null && mounted) await showFeedDialog(context, c, r);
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
            Text(s.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12)),
            const SizedBox(height: 2),
            // 좁은 폰에서는 가격 줄이 넘치지 않게 줄여서 맞춘다.
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                if (s.free)
                  Text(c.freeSnackReady ? tr('무료') : tr('내일 또'), style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Color(0xFF3E8E46)))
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
    return ListView(padding: const EdgeInsets.all(10), children: [
      if (!open)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Text(keepWords(tr('새싹이가 꽃을 피우면 새 알을 살 수 있어요.')),
              key: const Key('eggNote'), style: const TextStyle(fontSize: 12, color: Color(0xFF8A7A6A))),
        ),
      GridView.count(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        crossAxisCount: 3,
        mainAxisSpacing: 8,
        crossAxisSpacing: 8,
        childAspectRatio: 0.7,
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
            Text(tr('키우기 {p0}', {'p0': sp.difficultyLabel}), style: const TextStyle(fontSize: 12, color: Colors.black54)),
            Text(sp == Species.sprout ? tr('금방 자라요') : tr('어른까지 {p0}', {'p0': c.growTimeLabel(sp)}),
                key: Key('eggTime-${sp.name}'),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 12, color: Colors.black54)),
            const SizedBox(height: 2),
            if (current)
              Text(tr('키우는 중'), style: TextStyle(fontSize: 12, color: Color(0xFF3E8E4A), fontWeight: FontWeight.bold))
            else if (owned)
              Text(tr('데려오기'), style: TextStyle(fontSize: 12, color: Color(0xFF3E6FB0), fontWeight: FontWeight.bold))
            else
              Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                Image.asset(seedIcon, width: 14, height: 14, filterQuality: FilterQuality.none, semanticLabel: tr('씨앗')),
                const SizedBox(width: 3),
                Text('${commas(sp.eggPrice)}', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
              ]),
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
    final open = [for (final r in houseRooms) if (c.roomOpen(r.id) && r.themeable) r];
    if (!c.roomOpen(_themeRoom)) _themeRoom = startRoomId;
    return ListView(
      padding: const EdgeInsets.all(10),
      children: [
        Wrap(spacing: 6, runSpacing: 6, children: [
          for (final r in open)
            ChoiceChip(
              key: Key('themeRoom-${r.id}'),
              label: Text(r.name),
              selected: _themeRoom == r.id,
              onSelected: (_) => setState(() => _themeRoom = r.id),
            ),
        ]),
        const SizedBox(height: 8),
        SegmentedButton<int>(
          key: const Key('skinMode'),
          showSelectedIcon: false,
          segments: [
            ButtonSegment(value: 1, label: Text(tr('벽지')), tooltip: tr('벽지')),
            ButtonSegment(value: 2, label: Text(tr('바닥')), tooltip: tr('바닥')),
          ],
          selected: {_skinMode},
          onSelectionChanged: (v) => setState(() => _skinMode = v.first),
        ),
        const SizedBox(height: 8),
        // 세트 상품은 뺐다(12-22 사용자: 벽지·바닥 따로면 충분).
        for (final sk in _skinMode == 2 ? houseFloors : houseWallpapers) _skinCard(sk),
      ],
    );
  }

  Widget _skinCard(HouseSkin sk) {
    final owned = c.ownsSkin(sk);
    final room = houseRoomById(_themeRoom);
    final using = (sk.floor ? c.floorOfRoom(_themeRoom) : c.themeOfRoom(_themeRoom)) == sk.id;
    // 기본 벽지·바닥 그림은 방마다 다르니 고른 방의 것을 보여 준다.
    final thumb = sk.id == 'basic' ? 'assets/house/themes/basic_${sk.floor ? 'floor' : 'wall'}_$_themeRoom.png' : sk.thumb;
    return Container(
      key: Key('skin-${sk.floor ? 'floor' : 'wall'}-${sk.id}'),
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        // 미리 발라 보는 카드는 노란 테두리.
        color: using ? const Color(0xFFFFF1B8) : const Color(0xFFFFFBF2),
        border: Border.all(
            color: _trySkin?.ownKey == sk.ownKey ? const Color(0xFFFFB000) : (using ? inkColor : const Color(0xFFEADFCB)),
            width: using || _trySkin?.ownKey == sk.ownKey ? 2.5 : 1),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: Image.asset(thumb, width: 120, height: sk.floor ? 60 : 80, fit: BoxFit.cover, filterQuality: FilterQuality.none),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(sk.name, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
            const SizedBox(height: 6),
            if (using)
              Text(tr('{p0}에 바름', {'p0': room.name}), style: const TextStyle(fontSize: 12, color: Color(0xFF3E8E4A), fontWeight: FontWeight.bold))
            else if (owned)
              OutlinedButton(
                key: Key('applySkin-${sk.ownKey}'),
                onPressed: () async {
                  await c.applySkin(sk.id, floor: sk.floor, roomId: _themeRoom);
                  SfxPlayer.play(Sfx.tap);
                },
                child: Text(tr('{p0}에 바르기', {'p0': room.name})),
              )
            else
              FilledButton.icon(
                key: Key('buySkin-${sk.ownKey}'),
                onPressed: () => _buySkin(sk),
                icon: Image.asset(seedIcon, width: 14, height: 14, filterQuality: FilterQuality.none, semanticLabel: tr('씨앗')),
                label: Text('${commas(sk.price)}'),
              ),
          ]),
        ),
      ]),
    );
  }

  /// 안 가진 벽지·바닥을 누르면 먼저 그 방에 발라 본다(사기 전 미리 보기).
  Future<void> _buySkin(HouseSkin sk) async {
    setState(() {
      _endTry();
      _trySkin = _trySkin?.ownKey == sk.ownKey ? null : sk;
    });
  }


  Widget _wallBar() {
    final w = _wallSel == null ? null : wallItemById(_wallSel!);
    if (w == null) {
      return Center(
          child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Text(keepWords(tr('장식을 고르고 초록 칸을 눌러 걸어요')),
                  textAlign: TextAlign.center, maxLines: 2, style: TextStyle(fontSize: 13, color: Color(0xFF8A7A6A)))));
    }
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
            Text(w.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
            Text(tr('{p0}/{p1}개 걸림', {'p0': hung, 'p1': n}),
                key: const Key('wallCount'), maxLines: 1, style: const TextStyle(fontSize: 11, color: Colors.black54)),
          ]),
        ),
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
              ? () async {
                  if (!await _confirmWallBuy(w, more: true)) return;
                  if (await c.buyWall(w.id)) {
                    SfxPlayer.play(Sfx.buy);
                    _snack(tr('{p0} 하나 더! 다른 벽에도 걸어 보세요.', {'p0': w.name}));
                  }
                }
              : null,
          label: Text(tr('더 사기 {p0}', {'p0': commas(w.price)})),
        ),
        if (hung > 0)
          TextButton(
            key: const Key('wallTakeDown'),
            onPressed: () => c.takeDownWall(w.id),
            child: Text(tr('떼기')),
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

  /// 벽 장식 사기 확인(처음 살 때와 '더 사기' 모두. 12-23 사용자: 더 사기가 묻지 않고 바로 사져서 별로).
  Future<bool> _confirmWallBuy(WallItem w, {bool more = false}) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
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

  Widget _wallGrid() => GridView.count(
        crossAxisCount: 3,
        padding: const EdgeInsets.all(10),
        mainAxisSpacing: 8,
        crossAxisSpacing: 8,
        childAspectRatio: 0.78,
        children: [
          for (final w in wallCatalog)
            Builder(builder: (context) {
              final owned = c.ownsWall(w);
              final hung = c.wallHungCount(w.id);
              final selected = _wallSel == w.id;
              return GestureDetector(
                key: Key('wallItem-${w.id}'),
                onTap: () async {
                  if (!owned) {
                    if (!await _confirmWallBuy(w)) return;
                    if (!await c.buyWall(w.id)) return;
                    SfxPlayer.play(Sfx.buy);
                    _snack(tr('{p0|을} 샀어요! 벽의 초록 칸을 눌러 걸어 보세요.', {'p0': w.name}));
                  }
                  if (w.motto) {
                    setState(() => _wallSel = w.id);
                    if (await c.setMottoFrame(w.id)) {
                      SfxPlayer.play(Sfx.tap);
                      _snack(tr('다짐 액자를 {p0|로} 바꿨어요.', {'p0': w.name}));
                    }
                    return;
                  }
                  setState(() => _wallSel = selected && owned ? null : w.id);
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
                    Text(w.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12)),
                    const SizedBox(height: 2),
                    if (owned)
                      Text(tr('{p0}개 · 벽에 {p1}', {'p0': c.wallCount(w.id), 'p1': hung}),
                          style: TextStyle(fontSize: 12, color: hung > 0 ? const Color(0xFF3E8E4A) : Colors.black54))
                    else
                      Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                        Image.asset(seedIcon, width: 14, height: 14, filterQuality: FilterQuality.none, semanticLabel: tr('씨앗')),
                        const SizedBox(width: 3),
                        Text('${commas(w.price)}', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                      ]),
                  ]),
                ),
              );
            }),
        ],
      );



  /// 여러 개 살 수 있는 가구 하나 더(확인 창 → 사서 빈자리에 놓고 고름).
  Future<void> _buyAnother(FurnitureItem f) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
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
    setState(() => _selected = k);
    if (!await _autoPlace(k)) _snack(tr('{p0|을} 하나 더 샀어요! 끌어서 원하는 자리로 옮겨 보세요.', {'p0': f.name}));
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
              Text(f.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12)),
              const SizedBox(height: 2),
              if (owned)
                Text(
                    count > 1
                        ? tr('{p0}개 · 집에 {p1}', {'p0': count, 'p1': placedN})
                        : (placedN > 0 ? tr('집에 있음') : tr('가지고 있음')),
                    style: TextStyle(fontSize: 12, color: placedN > 0 ? const Color(0xFF3E8E4A) : Colors.black54))
              else
                Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  Image.asset(seedIcon, width: 14, height: 14, filterQuality: FilterQuality.none, semanticLabel: tr('씨앗')),
                  const SizedBox(width: 3),
                  Text('${commas(f.price)}', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                ]),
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
              onTap: () => _buyAnother(f),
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
        decoration: BoxDecoration(
          color: selected ? const Color(0xFFFFFAF2) : const Color(0xFFF1E1BD),
          borderRadius: const BorderRadius.vertical(top: Radius.circular(12)),
          border: Border(top: side, left: side, right: side, bottom: selected ? BorderSide.none : side),
        ),
        child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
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
                      color: selected ? inkColor : const Color(0xFF8A7A6A),
                      fontWeight: selected ? FontWeight.w800 : FontWeight.w600)),
            ),
          ),
        ]),
      ),
    ));
  }
}

/// 묶음 안의 작은 탭: 테두리 없이 글자만, 고른 것은 노란 바탕.
class _SubTab extends StatelessWidget {
  const _SubTab({required this.label, required this.selected, required this.onTap});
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
                color: selected ? inkColor : const Color(0xFF9A8A78),
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500)),
      ),
    ));
  }
}

(int, int) _themeFocus(HouseRoom r) => (r.x + r.w ~/ 2, r.y + r.h ~/ 2 - 1);

/// 살 수 있으면 확인 문구, 모자라면 얼마나 더 모아야 하는지(기록 1분 = 씨앗 1개).
String _priceLine(int price, int seeds) {
  if (seeds >= price) return tr('씨앗 {p0}개로 살까요?\n지금 가진 씨앗 {p1}개', {'p0': commas(price), 'p1': commas(seeds)});
  final need = price - seeds;
  final t = need < 60 ? tr('{p0}분', {'p0': need}) : (need % 60 == 0 ? tr('{p0}시간', {'p0': need ~/ 60}) : tr('{p0}시간 {p1}분', {'p0': need ~/ 60, 'p1': need % 60}));
  return tr('씨앗이 {p0}개 더 있어야 해요.\n{p1}쯤 더 기록하면 모여요.', {'p0': commas(need), 'p1': t});
}
