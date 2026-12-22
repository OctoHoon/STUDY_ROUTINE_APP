import '../l10n/tr.dart';
/// 벽 장식(창문·액자·시계 등). 방 벽의 정해진 자리(슬롯)에 건다.
/// 그림은 오른쪽 벽 방향으로 그려져 있고, 왼쪽 벽에 걸면 좌우를 뒤집는다.
class WallItem {
  const WallItem({required this.id, required String name, required this.price, this.window = false, this.motto = false}) : koName = name;
  final String id;

  /// 가훈 액자: 가운데에 목표 글이 써지고, 누르면 가훈을 고친다.
  final bool motto;
  final String koName;
  String get name => tr(koName);
  final int price;

  /// 창문이면 유리로 바깥 하늘이 보인다(assets/wall/<id>_glass.png).
  final bool window;

  /// 옛 기울어진 방 그림(테스트용 RoomStage).
  String get isoAsset => 'assets/wall/$id.png';

  /// 위에서 본 집 벽에 거는 정면 그림.
  String get asset => 'assets/house/wall/$id.png';
  String get glassAsset => 'assets/wall/${id}_glass.png';
  String get ownKey => 'wall_$id';
}

const wallCatalog = <WallItem>[
  // 집에 처음부터 달린 창문. 방을 지을 때마다 바깥 벽에 달려 오고, 옮기거나 뗄 수 있다.
  WallItem(id: houseWindowId, name: '기본 창문', price: 100),
  WallItem(id: 'win_basic', name: '하얀 창문', price: 300, window: true),
  WallItem(id: 'win_farm', name: '체크 커튼 창문', price: 500, window: true),
  WallItem(id: 'win_beach', name: '조개 창문', price: 600, window: true),
  WallItem(id: 'win_forest', name: '나뭇가지 창문', price: 700, window: true),
  WallItem(id: 'win_wizard', name: '별 돌 창문', price: 800, window: true),
  WallItem(id: 'win_mermaid', name: '진주 둥근 창', price: 900, window: true),
  WallItem(id: 'win_sky', name: '구름 창문', price: 900, window: true),
  WallItem(id: 'win_luxury', name: '금장 창문', price: 1000, window: true),
  WallItem(id: 'motto_wood', name: '나무 다짐 액자', price: 100, motto: true),
  WallItem(id: 'motto_scroll', name: '다짐 족자', price: 500, motto: true),
  WallItem(id: 'motto_gold', name: '금테 다짐 액자', price: 700, motto: true),
  // 12-22 사용자: 다짐 액자 더 다양하게(캐릭터·테마 컨셉).
  WallItem(id: 'motto_chalk', name: '칠판 다짐', price: 400, motto: true),
  WallItem(id: 'motto_cork', name: '코르크 게시판', price: 350, motto: true),
  WallItem(id: 'motto_snow', name: '눈꽃 액자', price: 600, motto: true),
  WallItem(id: 'motto_star', name: '별밤 액자', price: 650, motto: true),
  WallItem(id: 'motto_lotus', name: '연잎 액자', price: 550, motto: true),
  WallItem(id: 'motto_sea', name: '조개 바다 액자', price: 600, motto: true),
  WallItem(id: 'motto_blossom', name: '벚꽃 액자', price: 550, motto: true),
  WallItem(id: 'motto_xmas', name: '호랑가시 액자', price: 600, motto: true),
  WallItem(id: 'dec_frame', name: '언덕 그림 액자', price: 200),
  WallItem(id: 'dec_clock', name: '나무 벽시계', price: 250),
  WallItem(id: 'dec_shelf', name: '작은 벽 선반', price: 300),
  WallItem(id: 'dec_lights', name: '별 꼬마전구 줄', price: 250),
  WallItem(id: 'dec_bunting', name: '알록달록 깃발 줄', price: 200),
  WallItem(id: 'dec_planter', name: '덩굴 벽 화분', price: 300),
  WallItem(id: 'dec_wreath', name: '열매 리스', price: 200),
  WallItem(id: 'dec_mirror', name: '금테 거울', price: 400),
];

WallItem? wallItemById(String id) {
  for (final w in wallCatalog) {
    if (w.id == id) return w;
  }
  return null;
}

/// 벽 자리: 방 그림(480x336) 위 64x64 그림의 왼쪽 위 좌표. left=왼쪽 벽(뒤집어 그림).
class WallSlot {
  const WallSlot(this.id, this.x, this.y, {required this.left});
  final String id;
  final double x, y;
  final bool left;
}

const wallSlots = <WallSlot>[
  WallSlot('L1', 170, 52, left: true),
  WallSlot('L2', 106, 84, left: true),
  WallSlot('L3', 42, 116, left: true),
  WallSlot('R1', 246, 52, left: false),
  WallSlot('R2', 310, 84, left: false),
];

/// 방마다 쓸 수 있는 자리(기본 방은 원래 창문이 있는 R1·L3 자리를 뺀다).
List<WallSlot> wallSlotsFor(String roomId) =>
    roomId == 'basic' ? wallSlots.where((s) => s.id != 'R1' && s.id != 'L3').toList() : wallSlots;

/// 처음부터 하나 가지고 있는 가훈 액자.
const freeMottoId = 'motto_wood';

/// 집에 딸려 오는 기본 창문.
const houseWindowId = 'win_house';

/// 가훈 액자를 처음 거는 자리(거실 창문 사이 벽).
const defaultMottoSlot = 'h6-motto';
