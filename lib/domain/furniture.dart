import '../l10n/tr.dart';
import 'dart:ui' show Offset, Rect;

import 'models.dart';

/// 방 그림(도트 픽셀) 크기와 바닥 칸.
const roomW = 480.0;
const roomH = 336.0;
const roomCols = 7;
const roomRows = 6;

/// 칸 (c, r) 바닥 마름모의 가운데(방 그림 좌표). 마름모는 가로 64, 세로 32.
Offset cellCenter(num c, num r) => Offset((c - r) * 32 + 224, (c + r - 2) * 16 + 160);

/// 가구가 펫에게 주는 쓰임.
enum FurnitureRole { study, exercise, bed, hobby, rug, decor }

enum ShopTab {
  rooms('집 넓히기'),
  theme('벽지·바닥'),
  wall('벽 장식'),
  snack('간식'),
  egg('알'),
  study('책상'),
  exercise('운동'),
  bed('침대'),
  hobby('취미'),
  decor('꾸미기'),
  living('생활');

  const ShopTab(this.koLabel);
  final String koLabel;
  String get label => tr(koLabel);
}

class FurnitureItem {
  const FurnitureItem({
    required this.id,
    required String name,
    required this.role,
    required this.price,
    required this.w,
    required this.h,
    this.lift = 0,
    this.theme,
    this.living = false,
  }) : koName = name;

  /// 욕실·부엌·온실 살림(상점 '생활' 칸).
  final bool living;

  /// 테마 가구면 테마 id(상점에서 묶어 보여 줌).
  final String? theme;

  final String id;
  final String koName;
  String get name => tr(koName);
  final FurnitureRole role;
  final int price; // 씨앗. 0이면 처음부터 가진 기본 가구.

  /// 돌리지 않았을 때 차지하는 칸(c 방향 w, r 방향 h).
  final int w, h;

  /// 그림 바닥을 마름모 아래 꼭짓점보다 얼마나 내려 그릴지(도트 픽셀).
  final double lift;

  String get asset => 'assets/furniture/$id.png';
  bool get flat => role == FurnitureRole.rug;

  ShopTab get tab => living
      ? ShopTab.living
      : switch (role) {
        FurnitureRole.study => ShopTab.study,
        FurnitureRole.exercise => ShopTab.exercise,
        FurnitureRole.bed => ShopTab.bed,
        FurnitureRole.hobby => ShopTab.hobby,
        FurnitureRole.rug || FurnitureRole.decor => ShopTab.decor,
      };
}

const furnitureCatalog = <FurnitureItem>[
  // 책상
  FurnitureItem(id: 'desk_wood', name: '나무 책상', role: FurnitureRole.study, price: 0, w: 1, h: 2),
  FurnitureItem(id: 'desk_pink', name: '분홍 하트 책상', role: FurnitureRole.study, price: 480, w: 1, h: 2),
  FurnitureItem(id: 'desk_log', name: '통나무 책상', role: FurnitureRole.study, price: 420, w: 1, h: 2),
  FurnitureItem(id: 'desk_white', name: '하얀 노트북 책상', role: FurnitureRole.study, price: 520, w: 1, h: 2),
  // 운동
  FurnitureItem(id: 'treadmill', name: '러닝머신', role: FurnitureRole.exercise, price: 0, w: 1, h: 2),
  FurnitureItem(id: 'bike', name: '민트 실내 자전거', role: FurnitureRole.exercise, price: 450, w: 1, h: 1),
  FurnitureItem(id: 'yoga', name: '요가 매트와 아령', role: FurnitureRole.exercise, price: 300, w: 1, h: 2),
  FurnitureItem(id: 'punchbag', name: '빨간 샌드백', role: FurnitureRole.exercise, price: 380, w: 1, h: 1),
  // 침대
  FurnitureItem(id: 'bed_quilt', name: '퀼트 침대', role: FurnitureRole.bed, price: 0, w: 2, h: 2),
  FurnitureItem(id: 'bed_cloud', name: '구름 침대', role: FurnitureRole.bed, price: 680, w: 2, h: 2),
  FurnitureItem(id: 'bed_basket', name: '폭신 바구니', role: FurnitureRole.bed, price: 350, w: 1, h: 2),
  FurnitureItem(id: 'bed_canopy', name: '분홍 캐노피 침대', role: FurnitureRole.bed, price: 820, w: 2, h: 2),
  // 취미
  FurnitureItem(id: 'bookshelf', name: '책장', role: FurnitureRole.hobby, price: 0, w: 1, h: 1),
  FurnitureItem(id: 'big_bookcase', name: '큰 두 칸 책장', role: FurnitureRole.hobby, price: 1100, w: 1, h: 1),
  FurnitureItem(id: 'easel', name: '이젤', role: FurnitureRole.hobby, price: 360, w: 1, h: 1),
  FurnitureItem(id: 'guitar', name: '통기타', role: FurnitureRole.hobby, price: 300, w: 1, h: 1),
  FurnitureItem(id: 'record', name: '레코드 플레이어', role: FurnitureRole.hobby, price: 400, w: 1, h: 1),
  FurnitureItem(id: 'piano', name: '나무 업라이트 피아노', role: FurnitureRole.hobby, price: 1500, w: 1, h: 1),
  // 꾸미기
  FurnitureItem(id: 'plant', name: '작은 화분', role: FurnitureRole.decor, price: 0, w: 1, h: 1),
  FurnitureItem(id: 'monstera', name: '몬스테라', role: FurnitureRole.decor, price: 220, w: 1, h: 1),
  FurnitureItem(id: 'rug_round', name: '동그란 러그', role: FurnitureRole.rug, price: 0, w: 2, h: 2),
  // 크기가 다른 러그(12-23 사용자: 가구 크기 다양하게, 카펫 큰 것). 그림은 tools/house/draw_rugs.py.
  FurnitureItem(id: 'rug_round_big', name: '큰 동그란 러그', role: FurnitureRole.rug, price: 700, w: 2, h: 2),
  FurnitureItem(id: 'rug_persian_big', name: '큰 무늬 카펫', role: FurnitureRole.rug, price: 900, w: 2, h: 2),
  FurnitureItem(id: 'rug_check_big', name: '큰 체크 러그', role: FurnitureRole.rug, price: 650, w: 2, h: 2),
  FurnitureItem(id: 'rug_runner', name: '긴 러너', role: FurnitureRole.rug, price: 350, w: 2, h: 2),
  FurnitureItem(id: 'rug_mat_small', name: '작은 발매트', role: FurnitureRole.rug, price: 120, w: 2, h: 2),
  FurnitureItem(id: 'lamp', name: '스탠드 조명', role: FurnitureRole.decor, price: 180, w: 1, h: 1),
  // 크기가 다른 가구(12-23 사용자: 가구 크기 다양하게). 큰 것·작은 것.
  FurnitureItem(id: 'big_tree', name: '큰 고무나무 화분', role: FurnitureRole.decor, price: 600, w: 1, h: 1),
  FurnitureItem(id: 'arc_lamp', name: '키다리 놋쇠 조명', role: FurnitureRole.decor, price: 400, w: 1, h: 1),
  FurnitureItem(id: 'stool', name: '작은 나무 의자', role: FurnitureRole.decor, price: 120, w: 1, h: 1),
  FurnitureItem(id: 'side_table', name: '꼬마 협탁', role: FurnitureRole.decor, price: 150, w: 1, h: 1),
  FurnitureItem(id: 'pet_cushion', name: '동그란 펫 방석', role: FurnitureRole.decor, price: 200, w: 1, h: 1),
  FurnitureItem(id: 'long_sofa', name: '긴 세 사람 소파', role: FurnitureRole.decor, price: 900, w: 1, h: 1, living: true),
  FurnitureItem(id: 'aquarium', name: '금붕어 어항', role: FurnitureRole.decor, price: 700, w: 1, h: 1),
  FurnitureItem(id: 'grandfather_clock', name: '똑딱 괘종시계', role: FurnitureRole.decor, price: 1000, w: 1, h: 1),
  FurnitureItem(id: 'globe', name: '지구본', role: FurnitureRole.decor, price: 350, w: 1, h: 1),
  FurnitureItem(id: 'cat_tower', name: '캣타워', role: FurnitureRole.decor, price: 800, w: 1, h: 1),
  // 생활(욕실·부엌·온실)
  FurnitureItem(id: 'bathtub', name: '거품 욕조', role: FurnitureRole.decor, price: 600, w: 1, h: 1, living: true),
  FurnitureItem(id: 'sink', name: '민트 세면대', role: FurnitureRole.decor, price: 350, w: 1, h: 1, living: true),
  FurnitureItem(id: 'towel_shelf', name: '알록달록 수건걸이', role: FurnitureRole.decor, price: 250, w: 1, h: 1, living: true),
  FurnitureItem(id: 'stove', name: '민트 레트로 오븐', role: FurnitureRole.decor, price: 500, w: 1, h: 1, living: true),
  FurnitureItem(id: 'fridge', name: '분홍 냉장고', role: FurnitureRole.decor, price: 550, w: 1, h: 1, living: true),
  FurnitureItem(id: 'counter', name: '주방 조리대', role: FurnitureRole.decor, price: 450, w: 1, h: 1, living: true),
  FurnitureItem(id: 'dining_table', name: '동그란 식탁', role: FurnitureRole.decor, price: 400, w: 1, h: 1, living: true),
  FurnitureItem(id: 'flower_shelf', name: '꽃 화분 선반', role: FurnitureRole.decor, price: 350, w: 1, h: 1, living: true),
  FurnitureItem(id: 'sunflower', name: '해바라기 화분', role: FurnitureRole.decor, price: 200, w: 1, h: 1, living: true),
  FurnitureItem(id: 'tomato', name: '토마토 화분', role: FurnitureRole.decor, price: 200, w: 1, h: 1, living: true),
  FurnitureItem(id: 'watering', name: '물뿌리개와 새싹', role: FurnitureRole.decor, price: 120, w: 1, h: 1, living: true),
  FurnitureItem(id: 'garden_bench', name: '정원 벤치', role: FurnitureRole.decor, price: 300, w: 1, h: 1, living: true),
  FurnitureItem(id: 'sofa', name: '폭신한 소파', role: FurnitureRole.decor, price: 600, w: 1, h: 1, living: true),
  FurnitureItem(id: 'coffee_table', name: '찻잔 탁자', role: FurnitureRole.decor, price: 300, w: 1, h: 1, living: true),
  FurnitureItem(id: 'beanbag', name: '말랑 빈백', role: FurnitureRole.decor, price: 300, w: 1, h: 1, living: true),
  FurnitureItem(id: 'wardrobe', name: '나무 옷장', role: FurnitureRole.decor, price: 500, w: 1, h: 1, living: true),
  FurnitureItem(id: 'fireplace', name: '장작 난로', role: FurnitureRole.decor, price: 900, w: 1, h: 1, living: true),
  // 12-19 새 가구
  FurnitureItem(id: 'rocking_chair', name: '흔들흔들 흔들의자', role: FurnitureRole.decor, price: 450, w: 1, h: 1, living: true),
  FurnitureItem(id: 'hammock', name: '무지개 해먹', role: FurnitureRole.decor, price: 700, w: 1, h: 1, living: true),
  FurnitureItem(id: 'bread_oven', name: '벽돌 빵 화덕', role: FurnitureRole.decor, price: 1100, w: 1, h: 1, living: true),
  FurnitureItem(id: 'shower', name: '유리 샤워 부스', role: FurnitureRole.decor, price: 900, w: 1, h: 1, living: true),
  FurnitureItem(id: 'toilet', name: '민트 변기', role: FurnitureRole.decor, price: 300, w: 1, h: 1, living: true),
  FurnitureItem(id: 'laundry', name: '빨래 바구니', role: FurnitureRole.decor, price: 150, w: 1, h: 1, living: true),
  FurnitureItem(id: 'vanity', name: '분홍 화장대', role: FurnitureRole.decor, price: 600, w: 1, h: 1, living: true),
  FurnitureItem(id: 'lava_lamp', name: '보글 라바 램프', role: FurnitureRole.decor, price: 400, w: 1, h: 1),
  FurnitureItem(id: 'moon_lamp', name: '보름달 무드등', role: FurnitureRole.decor, price: 450, w: 1, h: 1),
  FurnitureItem(id: 'balloons', name: '하트 풍선 다발', role: FurnitureRole.decor, price: 250, w: 1, h: 1),
  FurnitureItem(id: 'carousel_box', name: '회전목마 오르골', role: FurnitureRole.decor, price: 800, w: 1, h: 1),
  FurnitureItem(id: 'fountain', name: '작은 분수대', role: FurnitureRole.decor, price: 1200, w: 1, h: 1),
  FurnitureItem(id: 'cactus', name: '꽃 핀 선인장', role: FurnitureRole.decor, price: 180, w: 1, h: 1),
  FurnitureItem(id: 'bookcart', name: '책 수레', role: FurnitureRole.decor, price: 350, w: 1, h: 1),
  // 12-22 캐릭터 컨셉 벽지·바닥과 어울리는 가구(theme = 벽지·바닥 id)
  FurnitureItem(id: 'byeongpung', name: '매화 병풍', role: FurnitureRole.decor, price: 600, w: 1, h: 1, theme: 'hanok'),
  FurnitureItem(id: 'jagae', name: '자개장', role: FurnitureRole.decor, price: 900, w: 1, h: 1, theme: 'hanok', living: true),
  FurnitureItem(id: 'red_lantern', name: '빨간 초롱', role: FurnitureRole.decor, price: 300, w: 1, h: 1, theme: 'hanok'),
  FurnitureItem(id: 'telescope', name: '별 망원경', role: FurnitureRole.decor, price: 650, w: 1, h: 1, theme: 'galaxy'),
  FurnitureItem(id: 'planet_lamp', name: '토성 무드등', role: FurnitureRole.decor, price: 450, w: 1, h: 1, theme: 'galaxy'),
  FurnitureItem(id: 'star_beanbag', name: '별 빈백', role: FurnitureRole.decor, price: 350, w: 1, h: 1, theme: 'galaxy', living: true),
  FurnitureItem(id: 'lily_chair', name: '연꽃 의자', role: FurnitureRole.decor, price: 400, w: 1, h: 1, theme: 'pond', living: true),
  FurnitureItem(id: 'cattail_pot', name: '부들 돌화분', role: FurnitureRole.decor, price: 250, w: 1, h: 1, theme: 'pond'),
  FurnitureItem(id: 'pond_basin', name: '작은 연못', role: FurnitureRole.decor, price: 900, w: 1, h: 1, theme: 'pond'),
  FurnitureItem(id: 'jelly_lamp', name: '해파리 램프', role: FurnitureRole.decor, price: 450, w: 1, h: 1, theme: 'deepsea'),
  FurnitureItem(id: 'shell_chair', name: '조개 소파', role: FurnitureRole.decor, price: 700, w: 1, h: 1, theme: 'deepsea', living: true),
  FurnitureItem(id: 'coral_jar', name: '산호 유리병', role: FurnitureRole.decor, price: 350, w: 1, h: 1, theme: 'deepsea'),
  FurnitureItem(id: 'xmas_tree', name: '크리스마스 트리', role: FurnitureRole.decor, price: 800, w: 1, h: 1, theme: 'xmas'),
  FurnitureItem(id: 'gift_pile', name: '선물 상자 더미', role: FurnitureRole.decor, price: 300, w: 1, h: 1, theme: 'xmas'),
  FurnitureItem(id: 'igloo_lamp', name: '이글루 무드등', role: FurnitureRole.decor, price: 400, w: 1, h: 1, theme: 'igloo'),
  FurnitureItem(id: 'snowman_deco', name: '눈사람 인형', role: FurnitureRole.decor, price: 250, w: 1, h: 1, theme: 'igloo'),
  FurnitureItem(id: 'koi_bowl', name: '잉어 수반', role: FurnitureRole.decor, price: 500, w: 1, h: 1, theme: 'koi'),
  FurnitureItem(id: 'bamboo_pot', name: '대나무 화분', role: FurnitureRole.decor, price: 220, w: 1, h: 1, theme: 'koi'),
  // 농장 테마
  FurnitureItem(id: 'desk_farm', name: '농가 나무 책상', role: FurnitureRole.study, price: 450, w: 1, h: 2, theme: 'farm'),
  FurnitureItem(id: 'bed_farm', name: '농가 퀼트 침대', role: FurnitureRole.bed, price: 900, w: 2, h: 2, theme: 'farm'),
  FurnitureItem(id: 'hay', name: '건초 더미', role: FurnitureRole.decor, price: 250, w: 1, h: 2, theme: 'farm'),
  FurnitureItem(id: 'veg_basket', name: '채소 바구니', role: FurnitureRole.decor, price: 150, w: 1, h: 1, theme: 'farm'),
  // 마법사 테마
  FurnitureItem(id: 'desk_wizard', name: '수정 구슬 책상', role: FurnitureRole.study, price: 500, w: 1, h: 2, theme: 'wizard'),
  FurnitureItem(id: 'bed_wizard', name: '별밤 침대', role: FurnitureRole.bed, price: 700, w: 2, h: 2, theme: 'wizard'),
  FurnitureItem(id: 'cauldron', name: '보글보글 가마솥', role: FurnitureRole.hobby, price: 1200, w: 1, h: 1, theme: 'wizard'),
  FurnitureItem(id: 'rug_stars', name: '별과 달 러그', role: FurnitureRole.rug, price: 300, w: 2, h: 2, theme: 'wizard'),
  // 저택 테마
  FurnitureItem(id: 'desk_luxury', name: '앤티크 책상', role: FurnitureRole.study, price: 700, w: 1, h: 2, theme: 'luxury'),
  FurnitureItem(id: 'bed_luxury', name: '닫집 침대', role: FurnitureRole.bed, price: 1800, w: 1, h: 1, theme: 'luxury'),
  FurnitureItem(id: 'mirror_gold', name: '금빛 전신 거울', role: FurnitureRole.decor, price: 500, w: 1, h: 1, theme: 'luxury'),
  FurnitureItem(id: 'rug_red', name: '붉은 카펫', role: FurnitureRole.rug, price: 400, w: 2, h: 2, theme: 'luxury'),
  // 해변 테마
  FurnitureItem(id: 'desk_beach', name: '바닷가 나무 책상', role: FurnitureRole.study, price: 450, w: 1, h: 2, theme: 'beach'),
  FurnitureItem(id: 'bed_beach', name: '줄무늬 침대', role: FurnitureRole.bed, price: 800, w: 2, h: 2, theme: 'beach'),
  FurnitureItem(id: 'beach_umbrella', name: '줄무늬 선베드', role: FurnitureRole.decor, price: 350, w: 1, h: 1, theme: 'beach'),
  FurnitureItem(id: 'palm', name: '야자수 화분', role: FurnitureRole.decor, price: 300, w: 1, h: 1, theme: 'beach'),
  // 인어 왕국 테마
  FurnitureItem(id: 'desk_coral', name: '산호 책상', role: FurnitureRole.study, price: 650, w: 1, h: 2, theme: 'mermaid'),
  FurnitureItem(id: 'bed_clam', name: '진주조개 침대', role: FurnitureRole.bed, price: 1500, w: 2, h: 2, theme: 'mermaid'),
  FurnitureItem(id: 'treasure', name: '보물 상자', role: FurnitureRole.hobby, price: 1100, w: 1, h: 1, theme: 'mermaid'),
  FurnitureItem(id: 'rug_sea', name: '해초 조개 러그', role: FurnitureRole.rug, price: 400, w: 2, h: 2, theme: 'mermaid'),
  // 숲속 요정 나무집 테마
  FurnitureItem(id: 'desk_stump', name: '나무 그루터기 책상', role: FurnitureRole.study, price: 500, w: 1, h: 1, theme: 'forest'),
  FurnitureItem(id: 'bed_log', name: '통나무 이끼 침대', role: FurnitureRole.bed, price: 900, w: 2, h: 2, theme: 'forest'),
  FurnitureItem(id: 'mushrooms', name: '왕버섯 삼형제', role: FurnitureRole.decor, price: 500, w: 1, h: 1, theme: 'forest'),
  FurnitureItem(id: 'rug_moss', name: '이끼 꽃 러그', role: FurnitureRole.rug, price: 350, w: 2, h: 2, theme: 'forest'),
  // 하늘섬 테마
  FurnitureItem(id: 'desk_star', name: '별지도 책상', role: FurnitureRole.study, price: 800, w: 1, h: 2, theme: 'sky'),
  FurnitureItem(id: 'bed_wings', name: '날개 구름 침대', role: FurnitureRole.bed, price: 1600, w: 2, h: 2, theme: 'sky'),
  FurnitureItem(id: 'sky_island', name: '떠 있는 작은 섬', role: FurnitureRole.decor, price: 1300, w: 1, h: 1, theme: 'sky'),
  FurnitureItem(id: 'rug_rainbow', name: '무지개 구름 러그', role: FurnitureRole.rug, price: 450, w: 2, h: 2, theme: 'sky'),
];

/// 방 테마(벽지·바닥 세트).
class RoomTheme {
  const RoomTheme({required this.id, required String name, required this.price, required this.asset}) : koName = name;
  final String id;
  final String koName;
  String get name => tr(koName);
  final int price; // 0이면 기본.
  final String asset;
  String get ownKey => 'theme_$id';
}

const roomThemes = <RoomTheme>[
  RoomTheme(id: 'basic', name: '기본 집', price: 0, asset: 'assets/rooms/room_base.png'),
  RoomTheme(id: 'farm', name: '농장 오두막', price: 2000, asset: 'assets/rooms/room_farm.png'),
  RoomTheme(id: 'wizard', name: '마법사의 탑', price: 3000, asset: 'assets/rooms/room_wizard.png'),
  RoomTheme(id: 'luxury', name: '럭셔리 저택', price: 4500, asset: 'assets/rooms/room_luxury.png'),
  RoomTheme(id: 'beach', name: '바닷가 집', price: 2500, asset: 'assets/rooms/room_beach.png'),
  RoomTheme(id: 'forest', name: '숲속 요정 나무집', price: 3000, asset: 'assets/rooms/room_forest.png'),
  RoomTheme(id: 'mermaid', name: '인어 왕국', price: 4000, asset: 'assets/rooms/room_mermaid.png'),
  RoomTheme(id: 'sky', name: '하늘섬', price: 5000, asset: 'assets/rooms/room_sky.png'),
  // 새 집(위에서 본 집) 전용 테마: 벽지·바닥만 있음.
  RoomTheme(id: 'candy', name: '달콤 과자집', price: 3500, asset: 'assets/house/themes/candy.png'),
  RoomTheme(id: 'snow', name: '눈꽃 오두막', price: 3000, asset: 'assets/house/themes/snow.png'),
  RoomTheme(id: 'blossom', name: '벚꽃 정원', price: 3500, asset: 'assets/house/themes/blossom.png'),
  RoomTheme(id: 'arcade', name: '반짝 오락실', price: 4000, asset: 'assets/house/themes/arcade.png'),
];

RoomTheme roomThemeById(String? id) =>
    roomThemes.firstWhere((t) => t.id == id, orElse: () => roomThemes.first);

/// 따로 파는 벽지·바닥 한 가지(12-19). 테마 세트를 산 사람은 그 테마의 벽지·바닥을 둘 다 가진다.
class HouseSkin {
  const HouseSkin({required this.id, required String name, required this.price, required this.floor}) : koName = name;
  final String id;
  final String koName;
  String get name => tr(koName);
  final int price; // 0이면 기본.
  final bool floor; // true 바닥, false 벽지.
  String get ownKey => floor ? 'floor_$id' : 'paper_$id';

  /// 상점 카드 그림(벽지는 6×4칸, 바닥은 6×3칸).
  String get thumb => 'assets/house/themes/${id}_${floor ? 'floor' : 'wall'}.png';
}

int _part(int setPrice, double k) => ((setPrice * k) / 50).round() * 50;

final List<HouseSkin> houseWallpapers = [
  for (final t in roomThemes)
    HouseSkin(id: t.id, name: t.id == 'basic' ? '기본 벽지' : '${t.koName} 벽지', price: _part(t.price, 0.6), floor: false),
  const HouseSkin(id: 'wp_mint_tile', name: '민트 타일 벽', price: 900, floor: false),
  const HouseSkin(id: 'wp_pink_tile', name: '분홍 타일 벽', price: 900, floor: false),
  const HouseSkin(id: 'wp_sky_hex', name: '하늘 비늘 타일 벽', price: 1000, floor: false),
  const HouseSkin(id: 'wp_brick', name: '빨간 벽돌 벽', price: 1200, floor: false),
  const HouseSkin(id: 'wp_wood', name: '나무 판자 벽', price: 1000, floor: false),
  const HouseSkin(id: 'wp_berry', name: '딸기 무늬 벽지', price: 1100, floor: false),
  const HouseSkin(id: 'wp_lemon', name: '레몬 물방울 벽지', price: 900, floor: false),
  const HouseSkin(id: 'wp_lilac', name: '라일락 줄무늬 벽지', price: 900, floor: false),
  // 12-22 캐릭터 컨셉 벽지(사용자: 눈 컨셉처럼 캐릭터와 어울리게).
  const HouseSkin(id: 'hanok', name: '한지 창살 벽', price: 1100, floor: false),
  const HouseSkin(id: 'galaxy', name: '은하수 벽지', price: 1300, floor: false),
  const HouseSkin(id: 'pond', name: '연못 연잎 벽지', price: 1000, floor: false),
  const HouseSkin(id: 'deepsea', name: '바닷속 해파리 벽지', price: 1200, floor: false),
  const HouseSkin(id: 'xmas', name: '호랑가시 줄무늬 벽지', price: 1000, floor: false),
  const HouseSkin(id: 'igloo', name: '얼음 벽돌 벽', price: 1100, floor: false),
  const HouseSkin(id: 'koi', name: '물결 무늬 벽지', price: 1100, floor: false),
];

final List<HouseSkin> houseFloors = [
  for (final t in roomThemes)
    HouseSkin(id: t.id, name: t.id == 'basic' ? '기본 바닥' : '${t.koName} 바닥', price: _part(t.price, 0.5), floor: true),
  const HouseSkin(id: 'fl_herring', name: '헤링본 마루', price: 1200, floor: true),
  const HouseSkin(id: 'fl_bath_hex', name: '하얀 육각 타일', price: 1000, floor: true),
  const HouseSkin(id: 'fl_mosaic', name: '파란 모자이크 타일', price: 1100, floor: true),
  const HouseSkin(id: 'fl_diner', name: '흑백 체크 바닥', price: 1000, floor: true),
  const HouseSkin(id: 'fl_pink_carpet', name: '분홍 카펫', price: 900, floor: true),
  const HouseSkin(id: 'fl_grass', name: '잔디 카펫', price: 900, floor: true),
  const HouseSkin(id: 'hanok', name: '노란 장판', price: 900, floor: true),
  const HouseSkin(id: 'galaxy', name: '별빛 카펫', price: 1100, floor: true),
  const HouseSkin(id: 'pond', name: '이끼 돌바닥', price: 900, floor: true),
  const HouseSkin(id: 'deepsea', name: '모래 바닥', price: 900, floor: true),
  const HouseSkin(id: 'xmas', name: '타탄 체크 바닥', price: 900, floor: true),
  const HouseSkin(id: 'igloo', name: '얼음 바닥', price: 1000, floor: true),
  const HouseSkin(id: 'koi', name: '청자 타일', price: 1000, floor: true),
];

HouseSkin? houseSkinById(String id, {required bool floor}) {
  for (final s in floor ? houseFloors : houseWallpapers) {
    if (s.id == id) return s;
  }
  return null;
}

/// 여러 개 살 수 있는 가구의 n번째 이름: 첫 개는 id 그대로, 둘째부터 'id#2'(가진 목록·놓인 가구에 같은 이름).
String furnitureKey(String id, int copy) => copy == 0 ? id : '$id#$copy';
(String, int) furnitureKeyParts(String key) {
  final i = key.indexOf('#');
  return i < 0 ? (key, 0) : (key.substring(0, i), int.tryParse(key.substring(i + 1)) ?? 0);
}

/// 여러 개 사기 좋은 가구(12-23 사용자 "여러 개 사는 게 적절한 건 여러 개"): 러그 전부와 화분·조명·의자·소품.
/// 책상·침대·운동 기구·욕실·부엌처럼 한 집에 하나면 되는 건 하나씩.
bool furnitureMulti(String id) {
  final f = furnitureById(id);
  if (f == null) return false;
  return f.role == FurnitureRole.rug || _multiItems.contains(f.id);
}

const _multiItems = {
  'plant', 'monstera', 'lamp', 'globe', 'flower_shelf', 'sunflower', 'tomato', 'watering', 'garden_bench', 'sofa',
  'coffee_table', 'beanbag', 'rocking_chair', 'laundry', 'lava_lamp', 'moon_lamp', 'balloons', 'cactus',
  'red_lantern', 'planet_lamp', 'star_beanbag', 'lily_chair', 'cattail_pot', 'jelly_lamp', 'shell_chair', 'coral_jar',
  'gift_pile', 'igloo_lamp', 'snowman_deco', 'bamboo_pot', 'hay', 'veg_basket', 'palm', 'mushrooms', 'towel_shelf',
  'big_tree', 'arc_lamp', 'stool', 'side_table', 'pet_cushion', 'long_sofa', 'big_bookcase',
};

/// 하나 더 살 때 값. 처음부터 주는 공짜 가구도 둘째부터는 값을 받는다.
int furnitureCopyPrice(FurnitureItem f) => f.price > 0 ? f.price : (_freeCopyPrice[f.id] ?? 150);
const _freeCopyPrice = {'plant': 120, 'rug_round': 250};

/// 한 번에 가질 수 있는 수.
const furnitureMaxCopies = 9;

FurnitureItem? furnitureById(String key) {
  final id = furnitureKeyParts(key).$1;
  for (final f in furnitureCatalog) {
    if (f.id == id) return f;
  }
  return null;
}

/// 방에 놓인 가구 하나.
class Placement {
  Placement({required this.itemId, required this.c, required this.r, this.flipped = false});

  final String itemId;
  int c, r;
  bool flipped;

  FurnitureItem get item => furnitureById(itemId)!;
  int get w => flipped ? item.h : item.w;
  int get h => flipped ? item.w : item.h;

  /// 차지하는 칸들.
  Iterable<(int, int)> get cells sync* {
    for (var i = 0; i < w; i++) {
      for (var j = 0; j < h; j++) {
        yield (c + i, r + j);
      }
    }
  }

  /// 그림을 세우는 기준: 가로는 바닥 마름모의 가운데, 세로는 아래 꼭짓점.
  Offset get base => Offset(
        (cellCenter(c, r + h - 1).dx + cellCenter(c + w - 1, r).dx) / 2,
        cellCenter(c + w - 1, r + h - 1).dy + 16,
      );

  /// 바닥 마름모의 가운데.
  Offset get center => (cellCenter(c, r) + cellCenter(c + w - 1, r + h - 1)) / 2;

  /// 그리는 순서 기준: 뒤(위)에서 앞(아래)으로.
  double get depth => item.flat ? -1000 + base.dy : base.dy;

  /// 펫이 이 가구를 쓰러 서는 곳(방 그림 좌표, 발 위치).
  Offset get useSpot {
    switch (item.role) {
      case FurnitureRole.exercise:
      case FurnitureRole.bed:
      case FurnitureRole.rug:
        return center;
      case FurnitureRole.study:
      case FurnitureRole.hobby:
      case FurnitureRole.decor:
        // 돌리지 않은 가구는 앞면이 오른쪽 아래(+c), 돌리면 왼쪽 아래(+r)를 본다.
        final (fc, fr) = flipped ? (c + (w - 1) / 2, r + h) : (c + w, r + (h - 1) / 2);
        if (fc > roomCols - 1 || fr > roomRows - 1) return center;
        return cellCenter(fc, fr);
    }
  }

  Map<String, dynamic> toJson() => {'id': itemId, 'c': c, 'r': r, if (flipped) 'f': true};
  static Placement? fromJson(Map<String, dynamic> j) {
    final id = j['id'] as String;
    if (furnitureById(id) == null) return null;
    return Placement(itemId: id, c: j['c'] as int, r: j['r'] as int, flipped: (j['f'] as bool?) ?? false);
  }
}

/// 처음 받는 기본 배치(원래 공부방과 비슷하게).
List<Placement> starterLayout() => [
      Placement(itemId: 'bookshelf', c: 0, r: 1),
      Placement(itemId: 'desk_wood', c: 2, r: 0, flipped: true),
      Placement(itemId: 'rug_round', c: 0, r: 3),
      Placement(itemId: 'treadmill', c: 4, r: 1),
      Placement(itemId: 'bed_quilt', c: 4, r: 3),
      Placement(itemId: 'plant', c: 3, r: 5),
    ];

Set<String> starterOwned() => {
      for (final f in furnitureCatalog)
        if (f.price == 0) f.id,
    };

/// 놓을 수 있는지: 방 안이고, 바닥에 까는 러그끼리·가구끼리 겹치지 않아야 한다.
bool canPlace(List<Placement> all, Placement p, {Placement? ignore}) {
  for (final (cc, rr) in p.cells) {
    if (cc < 0 || rr < 0 || cc >= roomCols || rr >= roomRows) return false;
  }
  final mine = p.cells.toSet();
  for (final o in all) {
    if (identical(o, ignore) || identical(o, p)) continue;
    if (o.item.flat != p.item.flat) continue;
    if (o.cells.any(mine.contains)) return false;
  }
  return true;
}

/// 활동 분류마다 펫이 찾아갈 가구의 쓰임.
FurnitureRole roleFor(TaskCategory c) => switch (c) {
      TaskCategory.study => FurnitureRole.study,
      TaskCategory.exercise => FurnitureRole.exercise,
      TaskCategory.hobby || TaskCategory.life => FurnitureRole.hobby,
    };

/// 방 전체가 보이는 그림 영역(방 그림 좌표).
const roomRect = Rect.fromLTWH(0, 0, roomW, roomH);
