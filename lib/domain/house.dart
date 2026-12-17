import 'dart:collection';
import 'dart:math' as math;
import 'dart:ui' show Offset, Rect, Size;

import 'furniture.dart';
import 'models.dart';

/// 리모델링 집(위에서 내려다본 네모 격자, 앞벽 없이 트인 방). 그림은 tools/house/compose.py 가 넓히기 단계마다
/// 만든 assets/house/house_<k>.png. 숫자는 compose.py 의 ROOMS·DOORS·ORDER 와 맞춘다: 칸 32px, 위 3칸은 벽지, 벽 1칸.
const houseTile = 32.0;
const houseCols = 42;
const houseRows = 38;
const houseW = houseCols * houseTile;
const houseH = houseRows * houseTile;

/// 방을 붙이는 순서(거실 다음). 앞의 방을 지어야 다음 방을 지을 수 있다. compose.py ORDER(+준비 중).
const houseBuildOrder = [4, 2, 1, 5, 0];

/// 지금 집이 몇 번 넓혀졌나(순서대로 지은 방 수). 그림 단계.
int houseStageOf(Set<int> open) {
  var k = 0;
  while (k < houseBuildOrder.length && open.contains(houseBuildOrder[k])) {
    k++;
  }
  return k;
}

/// 다음에 붙일 방(없으면 null). 준비 중인 방일 수도 있다.
HouseRoom? houseNextRoom(Set<int> open) {
  final k = houseStageOf(open);
  return k < houseBuildOrder.length ? houseRoomById(houseBuildOrder[k]) : null;
}

/// 그림이 있는 마지막 단계(준비 중인 방 전까지).
final int houseMaxArtStage = houseBuildOrder.where((id) => !houseRoomById(id).soon).length;

String houseAssetFor(Set<int> open) => 'assets/house/house_${math.min(houseStageOf(open), houseMaxArtStage)}.png';

/// 입체감 겹(벽 아래 그림자)·창문 햇빛. compose.py 가 단계마다 만든다.
String houseShadeFor(Set<int> open) => 'assets/house/shade_${math.min(houseStageOf(open), houseMaxArtStage)}.png';
String houseSunbeamFor(Set<int> open) => 'assets/house/sunbeam_${math.min(houseStageOf(open), houseMaxArtStage)}.png';

/// 집 겉모습(바깥 화면, 400×400). tools/house/compose_outside.py 가 단계마다 만든다.
String houseOutsideFor(Set<int> open) => 'assets/house/outside_${math.min(houseStageOf(open), houseMaxArtStage)}.png';
const houseOutsideSize = 400.0;

/// 바깥 그림 안 현관문 가운데(문 앞에서 집 안으로 들어간다).
const houseOutsideDoor = Offset(215, 262);

/// 창문 그림(앱이 바깥으로 난 벽에 얹는다).
const houseWindowAsset = 'assets/house/window.png';
const houseWindowSize = Size(62, 53);

/// 위쪽이 바깥인(위에 지은 방이 없는) 방의 창문: 벽 자리 id와 그림 왼쪽 위.
List<(String, Offset)> houseWindowsFor(Set<int> open) {
  final out = <(String, Offset)>[];
  for (final r in houseRooms) {
    if (!open.contains(r.id) || !r.themeable) continue;
    final above = houseRooms.any((o) => o.id != r.id && open.contains(o.id) && o.y + o.h == r.y - 1 && o.x < r.x + r.w && r.x < o.x + o.w);
    if (above) continue;
    final wins = r.w < 10 ? [r.w ~/ 2] : [r.w ~/ 4, r.w - r.w ~/ 4 - 1];
    for (final wx in wins) {
      out.add(('h${r.id}-${r.x + wx}', Offset((r.x + wx) * houseTile + houseTile / 2 - houseWindowSize.width / 2, r.y * houseTile + 14)));
    }
  }
  return out;
}

/// 방 테마(벽지·바닥) 그림: 집 전체 크기, 방 영역만 잘라 덮는다. tools/house/compose_themes.py.
String houseThemeAsset(String id) => 'assets/house/themes/$id.png';
String houseThemeThumb(String id) => 'assets/house/themes/${id}_thumb.png';

const _wallRows = 3;

/// 현관 계단(거실 트인 앞면 가운데 2칸). 처음 들어올 때 여기로 들어온다. compose.py FRONT.
const houseFrontDoor = (18, 25);

/// 처음부터 열려 있는 방(거실).
const startRoomId = 6;

/// 예전 집에만 있던 방(앞마당·온실). 리모델링 때 정리한다.
const oldYardRoomId = 7, oldGreenhouseId = 3;

class HouseRoom {
  const HouseRoom({
    required this.id,
    required this.name,
    required this.price,
    required this.x,
    required this.y,
    required this.w,
    required this.h,
    this.soon = false,
    this.wall = _wallRows,
    this.cut,
  });
  final int id;
  final String name;
  final int price; // 씨앗. 0이면 처음부터.
  /// 아직 준비 중(업데이트로 열림).
  final bool soon;

  /// 방 안쪽 왼쪽 위 칸(벽지 띠 포함)과 크기(칸).
  final int x, y, w, h;

  /// 벽지 띠 높이(칸). 앞마당은 0.
  final int wall;

  /// 바닥에서 빠지는 자리(앞마당 안 온실): x, y, 가로, 세로.
  final (int, int, int, int)? cut;

  bool get outdoor => wall == 0;

  /// 벽지·바닥 테마를 바를 수 있는 방(앞마당·온실 제외).
  bool get themeable => !outdoor && id != 3;

  /// 바닥 칸 범위.
  int get floorTop => y + wall;
  int get floorBottom => y + h - 1;
  int get left => x;
  int get right => x + w - 1;

  bool hasFloor(int tx, int ty) {
    if (tx < left || tx > right || ty < floorTop || ty > floorBottom) return false;
    if (cut case (final cx, final cy, final cw, final ch)) {
      if (tx >= cx && tx < cx + cw && ty >= cy && ty < cy + ch) return false;
    }
    return true;
  }

  /// 방 전체(벽지 포함) 영역, 집 그림 좌표.
  Rect get rect => Rect.fromLTWH(x * houseTile, y * houseTile, w * houseTile, h * houseTile);

  /// 바닥 가운데 칸.
  (int, int) get middle => (x + w ~/ 2, floorTop + (h - wall) ~/ 2);

  /// 바닥 칸 수.
  int get floorTiles => w * (h - wall);
}

/// 거실은 그대로, 오른쪽 침실 → 왼쪽 부엌 → 위 공부방 순으로 붙는다(운동방·욕실은 준비 중).
const houseRooms = <HouseRoom>[
  HouseRoom(id: startRoomId, name: '거실', price: 0, x: 13, y: 14, w: 12, h: 11),
  HouseRoom(id: 4, name: '침실', price: 1000, x: 26, y: 14, w: 9, h: 11),
  HouseRoom(id: 2, name: '부엌', price: 2000, x: 3, y: 14, w: 9, h: 11),
  HouseRoom(id: 1, name: '공부방', price: 3000, x: 13, y: 2, w: 12, h: 11),
  HouseRoom(id: 5, name: '운동방', price: 4000, x: 3, y: 3, w: 9, h: 10, soon: true),
  HouseRoom(id: 0, name: '욕실', price: 4000, x: 26, y: 6, w: 9, h: 7, soon: true),
];

HouseRoom houseRoomById(int id) => houseRooms.firstWhere((r) => r.id == id);

/// 문(이어진 두 방과 지나가는 칸들).
class HouseDoor {
  const HouseDoor(this.a, this.b, this.tiles, this.front);
  final int a, b;
  final List<(int, int)> tiles;

  /// 문 앞 바닥 칸(가구를 못 놓음).
  final List<(int, int)> front;
}

HouseDoor _door(int a, int b, int x, int y, int w, int h) {
  final tiles = [
    for (var i = 0; i < w; i++)
      for (var j = 0; j < h; j++) (x + i, y + j),
  ];
  final front = w == 1
      ? [for (var j = 0; j < h; j++) ...[(x - 1, y + j), (x + 1, y + j)]]
      : [for (var i = 0; i < w; i++) ...[(x + i, y - 1), (x + i, y + h)]];
  return HouseDoor(a, b, tiles, front);
}

/// compose.py DOORS 와 같게.
final List<HouseDoor> houseDoors = [
  _door(startRoomId, 4, 25, 20, 1, 2),
  _door(2, startRoomId, 12, 20, 1, 2),
  _door(1, startRoomId, 23, 13, 2, 1 + _wallRows),
  _door(5, 1, 12, 9, 1, 2),
  _door(1, 0, 25, 9, 1, 2),
  // 현관 계단: 거실에서 밖으로 나가는 칸(들어오는 장면에만 지나감).
  _door(startRoomId, startRoomId, houseFrontDoor.$1, houseFrontDoor.$2, 2, 1),
];

/// 집 격자에서 가구가 차지하는 칸(가로, 세로). 그림은 아래쪽을 맞춰 위로 솟는다.
const houseFootprints = <String, (int, int)>{
  'desk_wood': (3, 1),
  'desk_pink': (3, 1),
  'desk_log': (3, 1),
  'desk_white': (3, 1),
  'treadmill': (3, 1),
  'bike': (2, 1),
  'yoga': (3, 1),
  'punchbag': (2, 1),
  'bed_quilt': (4, 2),
  'bed_cloud': (4, 2),
  'bed_basket': (3, 2),
  'bed_canopy': (4, 2),
  'bookshelf': (2, 1),
  'easel': (2, 1),
  'guitar': (2, 1),
  'record': (2, 1),
  'plant': (2, 1),
  'monstera': (3, 1),
  'rug_round': (3, 2),
  'lamp': (1, 1),
  'desk_farm': (3, 1),
  'desk_wizard': (3, 1),
  'desk_luxury': (3, 1),
  'desk_beach': (3, 1),
  'desk_coral': (3, 1),
  'desk_stump': (3, 1),
  'desk_star': (3, 1),
  'bed_farm': (3, 2),
  'bed_wizard': (4, 2),
  'bed_luxury': (4, 2),
  'bed_beach': (4, 2),
  'bed_clam': (4, 2),
  'bed_log': (4, 2),
  'bed_wings': (4, 2),
  'hay': (2, 1),
  'veg_basket': (2, 1),
  'cauldron': (2, 1),
  'mirror_gold': (1, 1),
  'beach_umbrella': (2, 1),
  'palm': (2, 1),
  'treasure': (2, 1),
  'mushrooms': (2, 1),
  'sky_island': (2, 1),
  'rug_stars': (3, 2),
  'rug_red': (3, 2),
  'rug_sea': (3, 2),
  'rug_moss': (3, 2),
  'rug_rainbow': (3, 2),
  'bathtub': (4, 2),
  'sink': (2, 1),
  'towel_shelf': (2, 1),
  'stove': (2, 1),
  'fridge': (2, 1),
  'counter': (3, 1),
  'dining_table': (3, 2),
  'flower_shelf': (2, 1),
  'sunflower': (2, 1),
  'tomato': (2, 1),
  'watering': (2, 1),
  'garden_bench': (3, 1),
};

/// 집 그림(위에서 본 모습)이 있는 가구인가.
bool hasHouseArt(String id) => houseFootprints.containsKey(id);
String houseFurnitureAsset(String id) => 'assets/house/furniture/$id.png';

/// 잘 때 머리가 오는 곳(가구 그림 좌표)과, 이불 겹 그림이 있는 침대.
const houseBedHeads = <String, Offset>{
  'bed_quilt': Offset(18, 42),
  'bed_cloud': Offset(32, 40),
  'bed_canopy': Offset(22, 46),
  'bed_basket': Offset(48, 56),
  'bed_farm': Offset(15, 38),
  'bed_wizard': Offset(17, 44),
  'bed_luxury': Offset(18, 44),
  'bed_beach': Offset(17, 40),
  'bed_clam': Offset(16, 44),
  'bed_log': Offset(18, 39),
  'bed_wings': Offset(18, 44),
};

/// 집에 놓인 가구 하나(칸 x, y = 차지하는 칸의 왼쪽 위).
/// 가구 방향 종류.
enum HouseTurn {
  /// 앞·옆·뒤·옆(거울) 그림이 있는 가구(책상·책장 등).
  four,

  /// 위에서 본 납작한 그림을 90도씩 돌리는 가구(러그·요가 매트).
  quarter,

  /// 침대: 그대로·세로(머리가 위)·거울.
  bed,

  /// 좌우 뒤집기만(운동 기구·화분 등).
  flip,
}

/// 옆·뒷모습 그림이 있는 가구.
const houseTurnFour = {'desk_wood', 'desk_pink', 'desk_log', 'desk_white', 'desk_beach', 'desk_coral', 'desk_luxury', 'desk_farm', 'desk_wizard', 'desk_star', 'bookshelf', 'easel'};

/// 옆으로 돌렸을 때 차지하는 칸(가로, 세로).
const houseSideFootprints = <String, (int, int)>{
  'desk_wood': (1, 2),
  'desk_pink': (1, 2),
  'desk_log': (1, 2),
  'desk_white': (1, 2),
  'desk_beach': (1, 2),
  'desk_coral': (1, 2),
  'desk_luxury': (1, 2),
  'desk_farm': (1, 2),
  'desk_wizard': (1, 2),
  'desk_star': (1, 2),
  'bookshelf': (1, 2),
  'easel': (1, 2),
};

/// 책상은 앞·뒤로만 돌린다(옆으로 앉은 공부 모습이 없어서, 12-17 사용자 결정).
bool houseFrontBackOnly(String id) => id.startsWith('desk_') && houseTurnFour.contains(id);

HouseTurn houseTurnOf(String id) {
  if (houseTurnFour.contains(id)) return HouseTurn.four;
  if (id.startsWith('bed_')) return HouseTurn.bed;
  if (id == 'yoga' || id.startsWith('rug_')) return HouseTurn.quarter;
  return HouseTurn.flip;
}

/// 방향 가짓수.
int houseTurnCount(String id) => switch (houseTurnOf(id)) {
      HouseTurn.four => 4,
      HouseTurn.quarter => 4,
      HouseTurn.bed => 3,
      HouseTurn.flip => 2,
    };

/// 집에 놓인 가구 하나(칸 x, y = 차지하는 칸의 왼쪽 위). [rot]은 방향 번호(종류마다 뜻이 다름).
class HousePlacement {
  HousePlacement({required this.itemId, required this.x, required this.y, int rot = 0, bool flipped = false})
      : rot = flipped && rot == 0 ? _mirrorRot(itemId) : rot;
  final String itemId;
  int x, y;
  int rot;

  static int _mirrorRot(String id) => switch (houseTurnOf(id)) {
        HouseTurn.four => 3,
        HouseTurn.bed => 2,
        HouseTurn.flip => 1,
        HouseTurn.quarter => 2,
      };

  HouseTurn get turn => houseTurnOf(itemId);

  /// 좌우 거울 그림인가.
  bool get flipped => switch (turn) {
        HouseTurn.four => rot == 3,
        HouseTurn.bed => rot == 2,
        HouseTurn.flip => rot == 1,
        HouseTurn.quarter => false,
      };

  /// 그림을 시계 방향으로 몇 번 90도 돌리나(납작한 그림만).
  int get quarterTurns => switch (turn) {
        HouseTurn.quarter => rot,
        HouseTurn.bed => rot == 1 ? 1 : 0,
        _ => 0,
      };

  /// 옆모습(1·3) / 뒷모습(2).
  bool get side => turn == HouseTurn.four && rot.isOdd;
  bool get back => turn == HouseTurn.four && rot == 2;

  /// 쓸 그림 이름(가구 id, id_side, id_back).
  String get artId => side ? '${itemId}_side' : (back ? '${itemId}_back' : itemId);

  FurnitureItem get item => furnitureById(itemId)!;
  (int, int) get size {
    final (w, h) = houseFootprints[itemId] ?? (1, 1);
    if (side) return houseSideFootprints[itemId] ?? (h, w);
    if (quarterTurns.isOdd) return (h, w);
    return (w, h);
  }

  int get w => size.$1;
  int get h => size.$2;

  Iterable<(int, int)> get tiles sync* {
    for (var i = 0; i < w; i++) {
      for (var j = 0; j < h; j++) {
        yield (x + i, y + j);
      }
    }
  }

  /// 그림 아래 가운데(집 그림 좌표).
  Offset get base => Offset((x + w / 2) * houseTile, (y + h) * houseTile);

  /// 앞뒤 순서(아래쪽일수록 앞).
  double get depth => base.dy + (item.flat ? -1000 : 0);

  HousePlacement copyWith({int? x, int? y, int? rot}) =>
      HousePlacement(itemId: itemId, x: x ?? this.x, y: y ?? this.y, rot: rot ?? this.rot);

  Map<String, dynamic> toJson() => {'id': itemId, 'x': x, 'y': y, if (rot != 0) 'r': rot};
  static HousePlacement? fromJson(Map<String, dynamic> j) {
    final id = j['id'] as String;
    if (furnitureById(id) == null || !hasHouseArt(id)) return null;
    var r = ((j['r'] as int?) ?? 0) % houseTurnCount(id);
    if (houseFrontBackOnly(id) && r.isOdd) r = 0;
    return HousePlacement(itemId: id, x: j['x'] as int, y: j['y'] as int, rot: r, flipped: (j['f'] as bool?) ?? false);
  }
}

/// 처음 받는 집 배치(거실 하나에 공부·운동·잠 가구).
List<HousePlacement> starterHouse() => [
      HousePlacement(itemId: 'bookshelf', x: 13, y: 17),
      // 화분은 아래 오른쪽: 위쪽 벽을 가훈 액자·트로피 자리로 비워 둔다.
      HousePlacement(itemId: 'plant', x: 23, y: 22),
      HousePlacement(itemId: 'desk_wood', x: 19, y: 17),
      HousePlacement(itemId: 'rug_round', x: 17, y: 20),
      HousePlacement(itemId: 'treadmill', x: 14, y: 23),
      HousePlacement(itemId: 'bed_quilt', x: 20, y: 23),
    ];

/// 집의 걸을 수 있는 칸과 가구 놓기 규칙.
class HouseMap {
  HouseMap(this.open, this.placements);
  final Set<int> open;
  final List<HousePlacement> placements;

  HouseRoom? roomAt(int tx, int ty) {
    for (final r in houseRooms) {
      if (r.hasFloor(tx, ty)) return r;
    }
    return null;
  }

  bool isOpenFloor(int tx, int ty) {
    final r = roomAt(tx, ty);
    return r != null && open.contains(r.id);
  }

  late final Set<(int, int)> doorTiles = {
    for (final d in houseDoors)
      if (open.contains(d.a) && open.contains(d.b)) ...d.tiles,
  };

  late final Set<(int, int)> doorFront = {
    for (final d in houseDoors) ...d.front,
  };

  late final Set<(int, int)> blocked = {
    for (final p in placements)
      if (!p.item.flat) ...p.tiles,
  };

  bool walkable(int tx, int ty) =>
      (isOpenFloor(tx, ty) || doorTiles.contains((tx, ty))) && !blocked.contains((tx, ty));

  /// 놓을 수 있는가: 열린 방 바닥, 문 앞이 아님, 같은 층(러그끼리·가구끼리) 겹치지 않음.
  bool canPlace(HousePlacement p, {HousePlacement? ignore}) {
    for (final (tx, ty) in p.tiles) {
      if (!isOpenFloor(tx, ty)) return false;
      if (!p.item.flat && doorFront.contains((tx, ty))) return false;
    }
    final mine = p.tiles.toSet();
    for (final o in placements) {
      if (identical(o, ignore) || identical(o, p) || o.itemId == p.itemId) continue;
      if (o.item.flat != p.item.flat) continue;
      if (o.tiles.any(mine.contains)) return false;
    }
    return true;
  }

  /// 칸 a에서 b까지 가는 길(칸 목록, a 제외). 못 가면 null.
  List<(int, int)>? path((int, int) a, (int, int) b) {
    if (a == b) return const [];
    final prev = <(int, int), (int, int)>{};
    final q = Queue<(int, int)>()..add(a);
    final seen = {a};
    while (q.isNotEmpty) {
      final c = q.removeFirst();
      for (final n in [(c.$1 + 1, c.$2), (c.$1 - 1, c.$2), (c.$1, c.$2 + 1), (c.$1, c.$2 - 1)]) {
        if (seen.contains(n)) continue;
        if (n != b && !walkable(n.$1, n.$2)) continue;
        seen.add(n);
        prev[n] = c;
        if (n == b) {
          final out = <(int, int)>[];
          var k = b;
          while (k != a) {
            out.add(k);
            k = prev[k]!;
          }
          return out.reversed.toList();
        }
        q.add(n);
      }
    }
    return null;
  }

  /// [p]에서 가장 가까운 걸을 수 있는 칸.
  (int, int) nearestWalkable((int, int) p) {
    (int, int)? best;
    var bd = 1 << 30;
    for (final r in houseRooms) {
      if (!open.contains(r.id)) continue;
      for (var x = r.left; x <= r.right; x++) {
        for (var y = r.floorTop; y <= r.floorBottom; y++) {
          if (!walkable(x, y)) continue;
          final d = (x - p.$1) * (x - p.$1) + (y - p.$2) * (y - p.$2);
          if (d < bd) {
            bd = d;
            best = (x, y);
          }
        }
      }
    }
    return best ?? houseRoomById(startRoomId).middle;
  }

  /// 걸을 수 있는 모든 칸.
  List<(int, int)> get freeTiles => [
        for (final r in houseRooms)
          if (open.contains(r.id))
            for (var x = r.left; x <= r.right; x++)
              for (var y = r.floorTop; y <= r.floorBottom; y++)
                if (walkable(x, y)) (x, y),
      ];

  HousePlacement? find(FurnitureRole role) {
    for (final p in placements) {
      if (p.item.role == role) return p;
    }
    return null;
  }
}

/// 칸 가운데 발 위치(집 그림 좌표).
Offset tileFeet((int, int) t) => Offset((t.$1 + 0.5) * houseTile, (t.$2 + 0.8) * houseTile);

/// 활동별로 펫이 찾아갈 가구 쓰임(방 하나일 때와 같음).
FurnitureRole houseRoleFor(TaskCategory c) => roleFor(c);


/// 벽에 거는 자리(방 벽지 띠 위, 그림 가운데 x와 위쪽 y). 원래 창문 자리와 그 사이 빈 벽.
class HouseWallSlot {
  const HouseWallSlot(this.id, this.room, this.cx, this.top);
  final String id;
  final int room;
  final double cx, top;
}

/// 벽 장식 그림 한 변(집 그림 좌표).
const houseWallArt = 56.0;

final List<HouseWallSlot> houseWallSlots = () {
  final out = <HouseWallSlot>[];
  for (final r in houseRooms) {
    if (!r.themeable) continue;
    final doorCols = {
      for (final d in houseDoors)
        for (final t in d.tiles)
          if (t.$2 >= r.y && t.$2 < r.floorTop && t.$1 >= r.left && t.$1 <= r.right) t.$1,
    };
    final wins = r.w < 10 ? [r.w ~/ 2] : [r.w ~/ 4, r.w - r.w ~/ 4 - 1];
    final cols = <int>[for (final wx in wins) r.x + wx];
    for (var k = r.left + 1; k <= r.right - 1; k++) {
      if (cols.any((c) => (c - k).abs() < 2)) continue;
      if (doorCols.any((c) => (c - k).abs() < 2)) continue;
      cols.add(k);
    }
    cols.sort();
    for (final k in cols) {
      out.add(HouseWallSlot('h${r.id}-$k', r.id, k * houseTile + houseTile / 2, r.y * houseTile + 12));
    }
  }
  // 거실 위쪽 벽 가훈 액자 자리(책장과 책상 사이).
  final lr = houseRooms.firstWhere((r) => r.id == startRoomId);
  out.add(HouseWallSlot(mottoSlotId, startRoomId, 17.0 * houseTile, lr.y * houseTile + 12));
  return out;
}();

/// 거실 가훈 액자 자리.
const mottoSlotId = 'h6-motto';

HouseWallSlot? houseWallSlotById(String id) {
  for (final s in houseWallSlots) {
    if (s.id == id) return s;
  }
  return null;
}
