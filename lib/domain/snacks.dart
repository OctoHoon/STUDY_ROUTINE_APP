import '../l10n/tr.dart';
/// 간식: 씨앗으로 사면 펫이 먹고 사라지며 햇살(경험치)을 준다.
/// 햇살은 쓴 씨앗의 약 1/3. 기록 시간이 성장의 중심이 되도록 하루 3번까지만.
class Snack {
  const Snack({required this.id, required String name, required this.price, this.freeSunshine = 0}) : koName = name;
  final String id;
  final String koName;
  String get name => tr(koName);
  final int price;

  /// 무료 간식이 주는 햇살(값을 매기지 않는 간식만).
  final int freeSunshine;
  bool get free => price == 0;

  int get sunshine => free ? freeSunshine : (price / 3).round();
  String get asset => 'assets/snacks/$id.png';
}

const snacksPerDay = 3;

/// 하루 한 번 공짜로 주는 간식(하루 3번 한도와 따로 센다).
const freeSnack = Snack(id: 'sprout_biscuit', name: '새싹 비스킷', price: 0, freeSunshine: 10);

const snackCatalog = <Snack>[
  freeSnack,
  Snack(id: 'cookie', name: '초코칩 쿠키', price: 60),
  Snack(id: 'milk', name: '딸기 우유', price: 90),
  Snack(id: 'fishbun', name: '붕어빵', price: 120),
  Snack(id: 'pudding', name: '커스터드 푸딩', price: 150),
  Snack(id: 'cake', name: '딸기 케이크', price: 240),
  Snack(id: 'melon', name: '수박 한 조각', price: 300),
];

Snack? snackById(String id) {
  for (final s in snackCatalog) {
    if (s.id == id) return s;
  }
  return null;
}
