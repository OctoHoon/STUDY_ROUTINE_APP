import '../l10n/tr.dart';
import 'dart:collection';
import 'dart:math' as math;
import 'dart:ui' show Offset, Rect, Size;

import 'furniture.dart';
import 'models.dart';
import 'wall.dart';

/// 리모델링 집(위에서 내려다본 네모 격자, 앞벽 없이 트인 방). 그림은 tools/house/compose.py 가 넓히기 단계마다
/// 만든 assets/house/house_<k>.png. 숫자는 compose.py 의 ROOMS·DOORS·ORDER 와 맞춘다: 위 3칸은 벽지, 벽 1칸.
/// 바탕 그림은 칸 32px로 그려 두고 앱에서 칸 24px로 줄여 깐다(12-18): 펫·가구 그림은 그대로라 방에 비해 4/3배 커 보인다.
const houseTile = 24.0;
const houseCols = 46;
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
/// 창문 하나 몫 햇빛(tools/house/sunbeam_one.py). origin = 창문 가운데·바닥 시작점.
const houseSunbeamAsset = 'assets/house/sunbeam_one.png';
const houseSunbeamSize = Size(120, 140);
const houseSunbeamOrigin = Offset(30, 6);

/// 위에 지은 방이 없어 벽이 바깥으로 난 방(창문으로 햇빛이 든다).
Set<int> houseSunnyRooms(Set<int> open) => {
      for (final r in houseRooms)
        if (open.contains(r.id) && r.themeable &&
            !houseRooms.any((o) => o.id != r.id && open.contains(o.id) && o.y + o.h == r.y - 1 && o.x < r.x + r.w && r.x < o.x + o.w))
          r.id,
    };

/// 창문 그림(앱이 바깥으로 난 벽에 얹는다).
const houseWindowAsset = 'assets/house/window.png';
const houseWindowSize = Size(64, 54);

/// 위쪽이 바깥인(위에 지은 방이 없는) 방의 창문: 벽 자리 id와 그림 왼쪽 위.
List<(String, Offset)> houseWindowsFor(Set<int> open) {
  final out = <(String, Offset)>[];
  for (final r in houseRooms) {
    if (!open.contains(r.id) || !r.themeable) continue;
    final above = houseRooms.any((o) => o.id != r.id && open.contains(o.id) && o.y + o.h == r.y - 1 && o.x < r.x + r.w && r.x < o.x + o.w);
    if (above) continue;
    for (final c in houseWindowCols(r)) {
      final s = houseWallSlotById('h${r.id}-$c');
      if (s == null) continue;
      out.add((s.id, Offset(s.cx - houseWindowSize.width / 2, r.y * houseTile + 18)));
    }
  }
  return out;
}

/// 방의 창문 자리 칸(좁은 방 1개, 넓은 방 2개).
List<int> houseWindowCols(HouseRoom r) {
  final h = _plainHooks(r);
  if (h.isEmpty) return const [];
  return (h.length <= 2 ? h : [h.first, h.last]).map((c) => c.floor()).toList();
}

/// 방 테마(벽지·바닥) 그림: 집 전체 크기, 방 영역만 잘라 덮는다. tools/house/compose_themes.py.
String houseThemeAsset(String id) => 'assets/house/themes/$id.png';
String houseThemeThumb(String id) => 'assets/house/themes/${id}_thumb.png';

/// 벽 높이(칸). 12-19 펫·가구가 4/3배 커진 뒤 벽이 낮아 보여 3 → 4(바닥 줄은 그대로, 방을 위로 한 칸 키움).
const _wallRows = 4;

/// 벽 띠 높이(칸), 집 화면이 벽지·바닥을 나눠 그릴 때 쓴다.
const houseWallRows = _wallRows;

/// 현관 계단(거실 트인 앞면 가운데 2칸). 처음 들어올 때 여기로 들어온다. compose.py FRONT.
const houseFrontDoor = (20, 25);

/// 거실·공부방을 16칸으로 넓히기 전(12-18) 저장본의 가구·벽 장식 칸을 새 칸으로 옮길 때 더할 가로 칸 수.
int houseWidenShift(int x) => x >= 26 ? 4 : (x >= 13 ? 2 : 0);

/// 처음부터 열려 있는 방(거실).
const startRoomId = 6;

/// 침실(잘 침대를 고를 때 먼저 본다).
const houseBedroomId = 4;

/// 예전 집에만 있던 방(앞마당·온실). 리모델링 때 정리한다.
const oldYardRoomId = 7, oldGreenhouseId = 3;

class HouseRoom {
  const HouseRoom({
    required this.id,
    required String name,
    required this.price,
    required this.x,
    required this.y,
    required this.w,
    required this.h,
    this.soon = false,
    this.wall = _wallRows,
    this.cut,
  }) : koName = name;
  final int id;
  final String koName;
  String get name => tr(koName);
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
  // 방 이름은 쓰임 없이 자리로만(12-23 사용자: 방을 어떻게 쓸지는 자유, 욕실·침실 같은 이름 필요 없음).
  HouseRoom(id: startRoomId, name: '큰 방', price: 0, x: 13, y: 13, w: 16, h: 12),
  HouseRoom(id: 4, name: '오른쪽 방', price: 1000, x: 30, y: 13, w: 9, h: 12),
  HouseRoom(id: 2, name: '왼쪽 방', price: 2000, x: 3, y: 13, w: 9, h: 12),
  HouseRoom(id: 1, name: '위층 큰 방', price: 3000, x: 13, y: 1, w: 16, h: 11),
  HouseRoom(id: 5, name: '위층 왼쪽 방', price: 4000, x: 3, y: 1, w: 9, h: 11),
  HouseRoom(id: 0, name: '위층 오른쪽 방', price: 5000, x: 30, y: 1, w: 9, h: 11),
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
  _door(startRoomId, 4, 29, 20, 1, 2),
  _door(2, startRoomId, 12, 20, 1, 2),
  _door(1, startRoomId, 25, 12, 2, 1 + _wallRows),
  _door(5, 1, 12, 8, 1, 2),
  _door(1, 0, 29, 8, 1, 2),
  // 12-19 아래층과 위층을 잇는 문: 부엌 ↔ 운동방, 침실 ↔ 욕실.
  _door(5, 2, 9, 12, 2, 1 + _wallRows),
  _door(0, 4, 31, 12, 2, 1 + _wallRows),
  // 현관 계단: 거실에서 밖으로 나가는 칸(들어오는 장면에만 지나감).
  _door(startRoomId, startRoomId, houseFrontDoor.$1, houseFrontDoor.$2, 2, 1),
];

/// 집 격자(칸 24px)에서 가구가 차지하는 칸(가로, 세로). 그림은 아래쪽을 맞춰 위로 솟는다. 폭은 그림 폭/24를 반올림.
const houseFootprints = <String, (int, int)>{
  'desk_wood': (4, 1),
  'desk_pink': (4, 1),
  'desk_log': (4, 1),
  'desk_white': (4, 1),
  'treadmill': (4, 1),
  'bike': (3, 1),
  'yoga': (4, 1),
  'punchbag': (3, 1),
  'bed_quilt': (5, 3),
  'bed_cloud': (5, 3),
  'bed_basket': (4, 3),
  'bed_canopy': (5, 3),
  'bookshelf': (2, 1),
  'easel': (2, 1),
  'guitar': (2, 1),
  'record': (2, 1),
  'plant': (2, 1),
  'monstera': (4, 1),
  'rug_round': (4, 2),
  'lamp': (1, 1),
  'desk_farm': (4, 1),
  'desk_wizard': (4, 1),
  'desk_luxury': (4, 1),
  'desk_beach': (4, 1),
  'desk_coral': (4, 1),
  'desk_stump': (4, 1),
  'desk_star': (4, 1),
  'bed_farm': (4, 3),
  'bed_wizard': (5, 3),
  'bed_luxury': (5, 3),
  'bed_beach': (5, 3),
  'bed_clam': (4, 3),
  'bed_log': (5, 3),
  'bed_wings': (5, 3),
  'hay': (3, 1),
  'veg_basket': (3, 1),
  'cauldron': (3, 1),
  'mirror_gold': (1, 1),
  'beach_umbrella': (3, 1),
  'palm': (2, 1),
  'treasure': (3, 1),
  'mushrooms': (3, 1),
  'sky_island': (3, 1),
  'rug_stars': (5, 2),
  'rug_red': (4, 2),
  'rug_sea': (5, 2),
  'rug_moss': (5, 2),
  'rug_rainbow': (5, 2),
  'rug_round_big': (8, 4),
  'big_tree': (3, 1),
  'arc_lamp': (2, 1),
  'stool': (1, 1),
  'side_table': (1, 1),
  'pet_cushion': (2, 1),
  'long_sofa': (6, 1),
  'big_bookcase': (4, 1),
  'rug_persian_big': (8, 4),
  'rug_check_big': (7, 4),
  'rug_runner': (8, 1),
  'rug_mat_small': (2, 1),
  'bathtub': (5, 3),
  'sink': (3, 1),
  'towel_shelf': (3, 1),
  'stove': (2, 1),
  'fridge': (2, 1),
  'counter': (4, 1),
  'dining_table': (4, 3),
  'flower_shelf': (3, 1),
  'sunflower': (2, 1),
  'tomato': (2, 1),
  'watering': (3, 1),
  'garden_bench': (4, 1),
  // 12-18 새 가구
  'sofa': (4, 1),
  'coffee_table': (2, 1),
  'beanbag': (2, 1),
  'wardrobe': (2, 1),
  'fireplace': (2, 1),
  'piano': (4, 1),
  'aquarium': (2, 1),
  'grandfather_clock': (2, 1),
  'globe': (2, 1),
  'cat_tower': (2, 1),
  // 12-19 새 가구
  'rocking_chair': (2, 1),
  'hammock': (4, 1),
  'bread_oven': (2, 1),
  'shower': (3, 2),
  'toilet': (1, 1),
  'laundry': (2, 1),
  'vanity': (2, 1),
  'lava_lamp': (1, 1),
  'moon_lamp': (1, 1),
  'balloons': (2, 1),
  'carousel_box': (2, 1),
  'fountain': (2, 1),
  'cactus': (2, 1),
  // 12-22 컨셉 가구
  'byeongpung': (4, 1),
  'jagae': (3, 1),
  'red_lantern': (1, 1),
  'telescope': (2, 1),
  'planet_lamp': (2, 1),
  'star_beanbag': (2, 1),
  'lily_chair': (2, 1),
  'cattail_pot': (2, 1),
  'pond_basin': (4, 2),
  'jelly_lamp': (2, 1),
  'shell_chair': (2, 1),
  'coral_jar': (1, 1),
  'xmas_tree': (3, 1),
  'gift_pile': (2, 1),
  'igloo_lamp': (2, 1),
  'snowman_deco': (2, 1),
  'koi_bowl': (2, 1),
  'bamboo_pot': (2, 1),
  'bookcart': (2, 1),
};

/// 집 안 다른 가구·펫과 비교해 너무 큰 그림은 줄여 그린다(12-18 크기 점검).
const houseArtTweak = <String, double>{'big_tree': 1.5, 'arc_lamp': 1.5, 'stool': 0.9, 'pet_cushion': 1.3, 'long_sofa': 1.3, 'big_bookcase': 1.3, 'byeongpung': 1.4, 'jagae': 1.25, 'red_lantern': 1.2, 'telescope': 1.3, 'planet_lamp': 1.2, 'star_beanbag': 1.15, 'lily_chair': 1.15, 'cattail_pot': 1.1, 'pond_basin': 1.4, 'jelly_lamp': 1.3, 'shell_chair': 1.3, 'coral_jar': 1.2, 'xmas_tree': 1.3, 'gift_pile': 1.3, 'igloo_lamp': 1.2, 'snowman_deco': 1.15, 'koi_bowl': 1.2, 'bamboo_pot': 1.2,
    'guitar': 0.75, 'lamp': 0.8, 'mirror_gold': 0.85, 'shower': 1.25, 'toilet': 1.6, 'vanity': 1.45, 'wardrobe': 1.5, 'beach_umbrella': 1.6, 'bookcart': 1.5,
    // 정면 그림(_front)은 비스듬한 원래 그림과 크기를 맞춘다.
    'toilet_side': 1.75, 'toilet_back': 1.8, 'bookshelf_side': 0.88, 'easel_side': 1.2,
    'fridge_front': 1.04, 'stove_front': 1.35, 'wardrobe_front': 1.75, 'cat_tower_front': 1.24, 'grandfather_clock_front': 1.06};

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

  /// 비스듬한 그림 + 거울 + 정면 그림(id_front). 냉장고·오븐 등(12-20 사용자 요청).
  tilt,
}

/// 비스듬하게 그려져 정면 그림을 따로 둔 가구.
// 캣타워는 정면 그림이 다른 가구처럼 보여 뺐다(12-21 점검, 좌우 뒤집기만).
const houseTiltItems = {'fridge', 'stove', 'wardrobe', 'grandfather_clock'};

/// 옆·뒷모습 그림이 있는 가구.
const houseTurnFour = {'desk_wood', 'desk_pink', 'desk_log', 'desk_white', 'desk_beach', 'desk_coral', 'desk_luxury', 'desk_farm', 'desk_wizard', 'desk_star', 'bookshelf', 'easel', ...houseTurnFourSince1220};

/// 12-20 앞·뒤(+옆) 그림을 새로 그린 가구. 예전 저장본의 뒤집기(rot 1)는 불러올 때 옮긴다.
const houseTurnFourSince1220 = {'sofa', 'garden_bench', 'rocking_chair', 'toilet'};

/// 옆모습이 어색해 앞·뒤로만 돌리는 가구(책상 말고).
const houseFrontBackItems = {'rocking_chair'};

/// 옆으로 돌렸을 때 차지하는 칸(가로, 세로).
const houseSideFootprints = <String, (int, int)>{
  'desk_wood': (2, 3),
  'desk_pink': (2, 3),
  'desk_log': (2, 3),
  'desk_white': (2, 3),
  'desk_beach': (2, 3),
  'desk_coral': (2, 3),
  'desk_luxury': (2, 3),
  'desk_farm': (2, 3),
  'desk_wizard': (2, 3),
  'desk_star': (2, 3),
  'bookshelf': (1, 3),
  'easel': (2, 3),
  'sofa': (2, 3),
  'garden_bench': (2, 4),
  'toilet': (2, 1),
};

/// 책상은 앞·뒤로만 돌린다(옆으로 앉은 공부 모습이 없어서, 12-17 사용자 결정).
bool houseFrontBackOnly(String id) => (id.startsWith('desk_') && houseTurnFour.contains(id)) || houseFrontBackItems.contains(id);

HouseTurn houseTurnOf(String id) {
  if (houseTurnFour.contains(id)) return HouseTurn.four;
  if (houseTiltItems.contains(id)) return HouseTurn.tilt;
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
      HouseTurn.tilt => 3,
    };

/// 집에 놓인 가구 하나(칸 x, y = 차지하는 칸의 왼쪽 위). [rot]은 방향 번호(종류마다 뜻이 다름).
class HousePlacement {
  HousePlacement({required this.itemId, required this.x, required this.y, int rot = 0, bool flipped = false, this.copy = 0})
      : rot = flipped && rot == 0 ? _mirrorRot(itemId) : rot;

  /// 같은 가구 여러 개 중 몇 번째인가(12-23 사용자: 여러 개 사기). 0이 첫 개.
  /// 놓인 가구를 가리키는 이름은 [key]('plant', 'plant#2' …). 그림·크기는 늘 [itemId]로 찾는다.
  factory HousePlacement.ofKey(String key, {required int x, required int y, int rot = 0}) {
    final (id, n) = furnitureKeyParts(key);
    return HousePlacement(itemId: id, x: x, y: y, rot: rot, copy: n);
  }

  final String itemId;
  final int copy;
  String get key => furnitureKey(itemId, copy);
  int x, y;
  int rot;

  static int _mirrorRot(String id) => switch (houseTurnOf(id)) {
        HouseTurn.four => 3,
        HouseTurn.bed => 2,
        HouseTurn.flip => 1,
        HouseTurn.quarter => 2,
        HouseTurn.tilt => 1,
      };

  HouseTurn get turn => houseTurnOf(itemId);

  /// 좌우 거울 그림인가.
  bool get flipped => switch (turn) {
        HouseTurn.four => rot == 3,
        HouseTurn.bed => rot == 2,
        HouseTurn.flip => rot == 1,
        HouseTurn.tilt => rot == 1,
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
  String get artId => side ? '${itemId}_side' : (back ? '${itemId}_back' : (turn == HouseTurn.tilt && rot == 2 ? '${itemId}_front' : itemId));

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
      HousePlacement(itemId: itemId, x: x ?? this.x, y: y ?? this.y, rot: rot ?? this.rot, copy: copy);

  Map<String, dynamic> toJson() => {'id': itemId, 'x': x, 'y': y, if (rot != 0) 'r': rot, if (copy != 0) 'n': copy};
  static HousePlacement? fromJson(Map<String, dynamic> j) {
    final id = j['id'] as String;
    if (furnitureById(id) == null || !hasHouseArt(id)) return null;
    var r = ((j['r'] as int?) ?? 0) % houseTurnCount(id);
    if (houseFrontBackOnly(id) && r.isOdd) r = 0;
    return HousePlacement(itemId: id, x: j['x'] as int, y: j['y'] as int, rot: r, flipped: (j['f'] as bool?) ?? false, copy: (j['n'] as int?) ?? 0);
  }
}

/// 처음 받는 집 배치(거실 하나에 공부·운동·잠 가구).
List<HousePlacement> starterHouse() => [
      HousePlacement(itemId: 'bookshelf', x: 14, y: 17),
      // 다짐 액자(19칸)는 책장과 책상 사이 벽에. 25·26칸 맨 윗줄은 공부방 문 앞이라 비운다.
      HousePlacement(itemId: 'desk_wood', x: 21, y: 17),
      HousePlacement(itemId: 'plant', x: 27, y: 17),
      HousePlacement(itemId: 'rug_round', x: 18, y: 20),
      HousePlacement(itemId: 'treadmill', x: 14, y: 23),
      HousePlacement(itemId: 'bed_quilt', x: 23, y: 22),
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

  /// 지나다녀야 하는 문 앞 칸(양쪽 방을 다 지은 문만. 아직 안 지은 방 쪽 문 앞엔 가구를 놓아도 된다).
  late final Set<(int, int)> doorFront = {
    for (final d in houseDoors)
      if (open.contains(d.a) && open.contains(d.b)) ...d.front,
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
      if (identical(o, ignore) || identical(o, p) || o.key == p.key) continue;
      if (o.item.flat != p.item.flat) continue;
      if (o.tiles.any(mine.contains)) return false;
    }
    return true;
  }

  /// 칸 a에서 b까지 가는 길(칸 목록, a 제외). 못 가면 null.
  List<(int, int)>? path((int, int) a, (int, int) b, {Set<(int, int)> avoid = const {}}) {
    if (a == b) return const [];
    final prev = <(int, int), (int, int)>{};
    final q = Queue<(int, int)>()..add(a);
    final seen = {a};
    while (q.isNotEmpty) {
      final c = q.removeFirst();
      for (final n in [(c.$1 + 1, c.$2), (c.$1 - 1, c.$2), (c.$1, c.$2 + 1), (c.$1, c.$2 - 1)]) {
        if (seen.contains(n)) continue;
        if (n != b && (!walkable(n.$1, n.$2) || avoid.contains(n))) continue;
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

  /// 잘 침대: 침실에 있는 침대가 먼저, 그다음 나중에 놓은 침대.
  HousePlacement? bed() {
    final beds = [for (final p in placements) if (p.item.role == FurnitureRole.bed) p];
    if (beds.isEmpty) return null;
    for (final p in beds.reversed) {
      if (roomAt(p.x, p.y)?.id == houseBedroomId) return p;
    }
    return beds.last;
  }

  /// 활동할 가구 고르기. 같은 쓰임 가구가 여럿이면
  /// 1) 할 일 이름에 맞는 가구(예: '요가' → 요가 매트)가 있으면 그것들 중에서,
  /// 2) 이름에 맞는 가구가 없고 [seed]가 있으면 그중 아무거나(기록마다 다르게, 12-21 사용자 제안),
  /// 3) 아니면 펫이 지금 있는 자리에서 걸어서 가장 가까운 것, 같으면 나중에 놓은 것.
  HousePlacement? pick(FurnitureRole role, {String? title, (int, int)? from, int? seed}) {
    var cands = [for (final p in placements) if (p.item.role == role) p];
    if (cands.length <= 1) return cands.firstOrNull;
    final want = houseItemsForTitle(title);
    var hitTitle = false;
    if (want.isNotEmpty) {
      final hit = [for (final p in cands) if (want.contains(p.itemId)) p];
      if (hit.isNotEmpty) {
        cands = hit;
        hitTitle = true;
      }
    }
    // 같은 기록 동안엔 같은 가구(씨앗이 같으면 같은 답), 기록이 바뀌면 새로 뽑는다.
    if (!hitTitle && seed != null) return cands[math.Random(seed).nextInt(cands.length)];
    if (from == null) return cands.last;
    final start = walkable(from.$1, from.$2) ? from : nearestWalkable(from);
    HousePlacement? best;
    var bestD = 1 << 30;
    for (final p in cands) {
      var t = (p.x + p.w ~/ 2, p.y + p.h);
      if (!walkable(t.$1, t.$2)) t = nearestWalkable(t);
      final d = path(start, t)?.length ?? (1 << 20) + (t.$1 - start.$1).abs() + (t.$2 - start.$2).abs();
      if (d <= bestD) {
        best = p;
        bestD = d;
      }
    }
    return best;
  }
}

/// 할 일 이름에 든 말로 어울리는 가구 고르기(없으면 빈 집합).
Set<String> houseItemsForTitle(String? title) {
  if (title == null) return const {};
  final t = title.replaceAll(' ', '').toLowerCase();
  final out = <String>{};
  houseTitleWords.forEach((id, words) {
    if (words.any(t.contains)) out.add(id);
  });
  return out;
}

const houseTitleWords = <String, List<String>>{
  'treadmill': ['달리기', '러닝', '런닝', '조깅', '걷기', '산책', '마라톤', '뛰기', 'run', 'jog', 'walk', 'treadmill', 'marathon', 'cardio'],
  'bike': ['자전거', '사이클', '스피닝', '페달', 'bike', 'cycl', 'spin'],
  'yoga': ['요가', '스트레칭', '필라테스', '명상', '홈트', '아령', '덤벨', '근력', '플랭크', 'yoga', 'stretch', 'pilates', 'meditat', 'workout', 'plank', 'dumbbell', 'strength'],
  'punchbag': ['복싱', '권투', '샌드백', '킥복싱', '펀치', '격투', '태권도', '주짓수', 'boxing', 'punch', 'kick', 'martial', 'taekwondo', 'jiu'],
  'guitar': ['기타', '우쿨렐레', '악기', '노래', '작곡', '베이스', 'guitar', 'ukulele', 'singing', 'vocal', 'song', 'compos', 'bass'],
  'easel': ['그림', '드로잉', '스케치', '미술', '색칠', '수채화', '일러스트', '디자인', 'draw', 'sketch', 'paint', 'illustrat', 'design', 'color'],
  'record': ['음악', '감상', '듣기', '플레이리스트', 'music', 'listen', 'playlist', 'podcast'],
  'piano': ['피아노', '건반', '연주', '반주', 'piano', 'keyboard'],
  'bookshelf': ['독서', '책', '읽기', '소설', '필사', '신문', 'read', 'book', 'novel', 'newspaper'],
  'big_bookcase': ['독서', '책', '읽기', '소설', '필사', '신문', 'read', 'book', 'novel', 'newspaper'],
};

/// 칸 가운데 발 위치(집 그림 좌표).
Offset tileFeet((int, int) t) => Offset((t.$1 + 0.5) * houseTile, (t.$2 + 0.8) * houseTile);

/// 활동별로 펫이 찾아갈 가구 쓰임(방 하나일 때와 같음).
FurnitureRole houseRoleFor(TaskCategory c) => roleFor(c);


/// 벽에 거는 자리(방 벽지 띠 위, 그림 가운데 x와 위쪽 y). 원래 창문 자리와 그 사이 빈 벽.
class HouseWallSlot {
  const HouseWallSlot(this.id, this.room, this.cx, this.top, {this.span = 0});
  final String id;
  final int room;
  final double cx, top;

  /// 줄 장식 자리면 벽 폭(0이면 고리 하나에 거는 보통 자리).
  final double span;
  bool get garland => span > 0;
}

/// 벽 위쪽을 가로질러 거는 줄 장식(꼬마전구·깃발 줄). 벽 한 면을 꽉 채운다(12-20 사용자 요청).
const houseGarlandItems = {'dec_lights', 'dec_bunting'};

/// 줄 장식 높이(집 그림 좌표).
const houseGarlandH = 26.0;

/// 옆으로 긴 벽 장식 폭(예전 값, 이제 줄 장식은 벽 폭에 맞춘다).
const houseWallWide = <String, double>{};

/// 벽 고리 사이 최소 간격(창문 64 + 여유).
const _hookPitch = 72.0;

/// 방 벽 띠에서 문 칸으로 나뉜 구간(칸 번호 처음, 끝).
List<(int, int)> _wallSegments(HouseRoom r, {Set<int>? open}) {
  final doorCols = {
    for (final d in houseDoors)
      if (d.a != d.b && (open == null || (open.contains(d.a) && open.contains(d.b))))
        for (final t in d.tiles)
          if (t.$2 >= r.y && t.$2 < r.floorTop && t.$1 >= r.left && t.$1 <= r.right) t.$1,
  };
  final out = <(int, int)>[];
  int? start;
  for (var k = r.left + 1; k <= r.right; k++) {
    final ok = k <= r.right - 1 && !doorCols.contains(k);
    if (ok) {
      start ??= k;
    } else if (start != null) {
      out.add((start, k - 1));
      start = null;
    }
  }
  return out;
}

/// 벽 고리 위치(칸 단위 가운데 x). 구간마다 같은 간격으로 나눈다.
List<double> _wallHooks(HouseRoom r) => [
      for (final (a, b) in _wallSegments(r))
        if ((b - a + 1) * houseTile >= _hookPitch - 8)
          for (var i = 0, n = math.max(1, ((b - a + 1) * houseTile) ~/ _hookPitch); i < n; i++) a + (b - a + 1) * (i + 0.5) / n,
    ];

/// 거실 다짐 액자가 쓰는 고리(가운데에 가장 가까운 것).
double _mottoHook(HouseRoom r) {
  final hooks = _wallHooks(r);
  return hooks.reduce((x, y) => (x - 19.5).abs() <= (y - 19.5).abs() ? x : y);
}

List<double> _plainHooks(HouseRoom r) {
  final hooks = _wallHooks(r);
  if (r.id != startRoomId) return hooks;
  final m = _mottoHook(r);
  return [for (final h in hooks) if (h != m) h];
}

/// 벽 장식 그림 한 변(집 그림 좌표).
const houseWallArt = 52.0;

/// 다짐 액자 크기(벽지 띠 높이에 맞춤). 그림은 112×72로 짜서 줄여 그린다.
const houseMottoSize = Size(100, 64);

/// 벽 장식이 벽에서 차지하는 폭(가훈 액자는 넓다).
double houseWallWidth(String id) {
  final w = wallItemById(id);
  if (w == null) return houseWallArt;
  if (w.motto) return houseMottoSize.width;
  if (id == houseWindowId) return houseWindowSize.width;
  return houseWallArt;
}

/// 줄 장식 자리를 지금 집 모양에 맞춘 것. 아직 안 지은 방으로 갈 문 자리는 벽이라 옆 구간과 이어 벽 끝까지 채운다
/// (12-23 사용자: 깃발 줄이 벽보다 짧아 어색). 이어진 구간의 첫 자리만 쓰고 나머지는 null.
HouseWallSlot? houseGarlandSlot(HouseWallSlot s, Set<int> open) {
  if (!s.garland) return s;
  final r = houseRoomById(s.room);
  final a = int.parse(s.id.substring(s.id.lastIndexOf('-') + 1));
  for (final (x, y) in _wallSegments(r, open: open)) {
    if (a < x || a > y) continue;
    // 이어진 구간 안 첫 줄 자리만 쓴다(짧은 구간엔 줄 자리가 없어 첫 자리가 구간 시작이 아닐 수 있다.
    // 12-23 사용자: 오른쪽 방은 위층 짓기 전엔 깃발 줄이 안 걸림).
    final firstA = [
      for (final o in houseWallSlots)
        if (o.room == s.room && o.garland) int.parse(o.id.substring(o.id.lastIndexOf('-') + 1)),
    ].where((v) => v >= x && v <= y).reduce(math.min);
    if (a != firstA) return null;
    final x0 = x == r.left + 1 ? r.left : x, x1 = y == r.right - 1 ? r.right : y;
    return HouseWallSlot(s.id, s.room, (x0 + x1 + 1) / 2 * houseTile, s.top, span: (x1 - x0 + 1) * houseTile - 8);
  }
  return null;
}

/// [slot]에 [id]를 걸 수 있나: 방 벽 안에 들어가고, 문 통로를 가리지 않고, 다른 장식과 겹치지 않아야 한다.
bool houseCanHang(Map<String, String> wall, Set<int> open, String id, String slot) {
  final s = houseWallSlotById(slot);
  if (s == null || !open.contains(s.room)) return false;
  // 다른 장식이 걸린 자리는 먼저 떼야 한다.
  if (wall[slot] case final other? when other != id) return false;
  // 줄 장식은 줄 자리에만, 나머지는 고리에만.
  if (s.garland != houseGarlandItems.contains(id)) return false;
  if (s.garland) return houseGarlandSlot(s, open) != null;
  final r = houseRoomById(s.room);
  final half = houseWallWidth(id) / 2;
  final a = s.cx - half, b = s.cx + half;
  const gap = 4.0;
  if (a < r.left * houseTile + gap || b > (r.right + 1) * houseTile - gap) return false;
  for (final d in houseDoors) {
    // 아직 안 지은 방으로 갈 문은 벽이다(방을 지으면 그 자리 장식은 내려진다).
    if (!open.contains(d.a) || !open.contains(d.b)) continue;
    for (final t in d.tiles) {
      if (t.$2 < r.y || t.$2 >= r.floorTop || t.$1 < r.left || t.$1 > r.right) continue;
      if (a < (t.$1 + 1) * houseTile && b > t.$1 * houseTile) return false;
    }
  }
  for (final e in wall.entries) {
    if (e.key == slot) continue;
    final o = houseWallSlotById(e.key);
    if (o == null || o.room != s.room || o.garland) continue;
    final oh = houseWallWidth(e.value) / 2;
    if (a < o.cx + oh + 2 && b > o.cx - oh - 2) return false;
  }
  return true;
}

final List<HouseWallSlot> houseWallSlots = () {
  final out = <HouseWallSlot>[];
  for (final r in houseRooms) {
    if (!r.themeable) continue;
    // 고리: 벽 칸마다 하나(12-22 사용자: 눈에 보이는 빈 벽엔 다 걸 수 있게). 장식 폭만큼 칸을 차지하고,
    // 겹치거나 문·벽 끝에 걸리는지는 houseCanHang이 본다. id는 예전 고리('h방-칸 내림')와 같은 꼴이라 저장본이 그대로 맞는다.
    for (var col = r.left; col <= r.right; col++) {
      out.add(HouseWallSlot('h${r.id}-$col', r.id, (col + 0.5) * houseTile, r.y * houseTile + 16));
    }
    // 줄 장식: 벽 구간 하나를 꽉 채운다.
    for (final (a, b) in _wallSegments(r)) {
      if (b - a + 1 < 3) continue;
      // 방 끝 벽 칸까지 이어 벽 한 면을 꽉 채운다.
      final x0 = a == r.left + 1 ? r.left : a, x1 = b == r.right - 1 ? r.right : b;
      out.add(HouseWallSlot('g${r.id}-$a', r.id, (x0 + x1 + 1) / 2 * houseTile, r.y * houseTile + 3, span: (x1 - x0 + 1) * houseTile - 8));
    }
  }
  // 거실 위쪽 벽 다짐 액자 자리(가운데 고리).
  final lr = houseRooms.firstWhere((r) => r.id == startRoomId);
  out.add(HouseWallSlot(mottoSlotId, startRoomId, _mottoHook(lr) * houseTile, lr.y * houseTile + 16));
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
