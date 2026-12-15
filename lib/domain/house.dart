import 'dart:collection';
import 'dart:ui' show Offset, Rect;

import 'furniture.dart';
import 'models.dart';

/// 여러 방 집(위에서 내려다본 네모 격자). 그림은 tools/house/compose.py 가 만든 assets/house/house.png.
/// 숫자는 compose.py 와 맞춘다: 칸 16px, 방 3×2개, 방 안쪽 12×10칸(위 3칸 벽지 + 바닥 7칸), 벽 1칸.
const houseTile = 16.0;
const houseCols = 40;
const houseRows = 23;
const houseW = houseCols * houseTile;
const houseH = houseRows * houseTile;
const houseAsset = 'assets/house/house.png';

const _roomW = 12, _roomH = 10, _wallRows = 3;

/// 처음부터 열려 있는 방.
const startRoomId = 4;

class HouseRoom {
  const HouseRoom({required this.id, required this.name, required this.price, this.soon = false});
  final int id;
  final String name;
  final int price; // 씨앗. 0이면 처음부터.
  /// 아직 준비 중(업데이트로 열림).
  final bool soon;

  int get col => id % 3;
  int get row => id ~/ 3;

  /// 방 안쪽 왼쪽 위 칸(벽지 띠 포함).
  int get x => 1 + col * (_roomW + 1);
  int get y => 1 + row * (_roomH + 1);

  /// 바닥 칸 범위.
  int get floorTop => y + _wallRows;
  int get floorBottom => y + _roomH - 1;
  int get left => x;
  int get right => x + _roomW - 1;

  bool hasFloor(int tx, int ty) => tx >= left && tx <= right && ty >= floorTop && ty <= floorBottom;

  /// 방 전체(벽지 포함) 영역, 집 그림 좌표.
  Rect get rect => Rect.fromLTWH(x * houseTile, y * houseTile, _roomW * houseTile, _roomH * houseTile);

  /// 바닥 가운데 칸.
  (int, int) get middle => (x + _roomW ~/ 2, floorTop + 3);
}

const houseRooms = <HouseRoom>[
  HouseRoom(id: 0, name: '다락 서재', price: 0, soon: true),
  HouseRoom(id: 1, name: '공부방', price: 1500),
  HouseRoom(id: 2, name: '온실', price: 0, soon: true),
  HouseRoom(id: 3, name: '거실', price: 0, soon: true),
  HouseRoom(id: startRoomId, name: '침실', price: 0),
  HouseRoom(id: 5, name: '운동방', price: 2500),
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

final List<HouseDoor> houseDoors = () {
  final out = <HouseDoor>[];
  // 옆방 사이: 세로 벽에 2칸.
  for (var r = 0; r < 2; r++) {
    for (var c = 0; c < 2; c++) {
      final x = (c + 1) * (_roomW + 1);
      final y = 1 + r * (_roomH + 1) + _wallRows + 3;
      out.add(HouseDoor(r * 3 + c, r * 3 + c + 1, [(x, y), (x, y + 1)], [(x - 1, y), (x - 1, y + 1), (x + 1, y), (x + 1, y + 1)]));
    }
  }
  // 위아래 방 사이: 가로 벽 + 아래 방 벽지 띠를 지나는 2칸 폭 통로.
  for (var c = 0; c < 3; c++) {
    final x = 1 + c * (_roomW + 1) + _roomW ~/ 2 - 1;
    const y = _roomH + 1;
    out.add(HouseDoor(c, c + 3, [
      for (var k = 0; k <= _wallRows; k++) ...[(x, y + k), (x + 1, y + k)],
    ], [
      (x, y - 1), (x + 1, y - 1), (x, y + _wallRows + 1), (x + 1, y + _wallRows + 1),
    ]));
  }
  return out;
}();

/// 집 격자에서 가구가 차지하는 칸(가로, 세로). 그림은 아래쪽을 맞춰 위로 솟는다.
const houseFootprints = <String, (int, int)>{
  'desk_wood': (3, 1),
  'desk_pink': (2, 1),
  'desk_log': (3, 1),
  'desk_white': (3, 1),
  'treadmill': (3, 1),
  'bike': (2, 1),
  'yoga': (3, 1),
  'punchbag': (2, 1),
  'bed_quilt': (4, 2),
  'bed_cloud': (4, 2),
  'bed_basket': (2, 2),
  'bed_canopy': (3, 2),
  'bookshelf': (2, 1),
  'easel': (2, 1),
  'guitar': (1, 1),
  'record': (2, 1),
  'plant': (2, 1),
  'monstera': (2, 1),
  'rug_round': (3, 2),
  'lamp': (2, 1),
};

/// 집 그림(위에서 본 모습)이 있는 가구인가.
bool hasHouseArt(String id) => houseFootprints.containsKey(id);
String houseFurnitureAsset(String id) => 'assets/house/furniture/$id.png';

/// 잘 때 머리가 오는 곳(가구 그림 좌표)과, 이불 겹 그림이 있는 침대.
const houseBedHeads = <String, Offset>{
  'bed_quilt': Offset(14, 15),
  'bed_cloud': Offset(16, 15),
  'bed_canopy': Offset(10, 16),
  'bed_basket': Offset(16, 14),
};

/// 집에 놓인 가구 하나(칸 x, y = 차지하는 칸의 왼쪽 위).
class HousePlacement {
  HousePlacement({required this.itemId, required this.x, required this.y, this.flipped = false});
  final String itemId;
  int x, y;
  bool flipped;

  FurnitureItem get item => furnitureById(itemId)!;
  (int, int) get size => houseFootprints[itemId] ?? (1, 1);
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

  Map<String, dynamic> toJson() => {'id': itemId, 'x': x, 'y': y, if (flipped) 'f': true};
  static HousePlacement? fromJson(Map<String, dynamic> j) {
    final id = j['id'] as String;
    if (furnitureById(id) == null || !hasHouseArt(id)) return null;
    return HousePlacement(itemId: id, x: j['x'] as int, y: j['y'] as int, flipped: (j['f'] as bool?) ?? false);
  }
}

/// 처음 받는 집 배치(침실 하나에 공부·운동·잠 가구).
List<HousePlacement> starterHouse() => [
      HousePlacement(itemId: 'bookshelf', x: 14, y: 15),
      HousePlacement(itemId: 'desk_wood', x: 21, y: 15),
      HousePlacement(itemId: 'plant', x: 24, y: 15),
      HousePlacement(itemId: 'rug_round', x: 17, y: 17),
      HousePlacement(itemId: 'treadmill', x: 15, y: 20),
      HousePlacement(itemId: 'bed_quilt', x: 21, y: 20),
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
