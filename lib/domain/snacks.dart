/// 간식: 씨앗으로 사면 펫이 먹고 사라지며 햇살(경험치)을 준다.
/// 햇살은 쓴 씨앗의 약 1/3. 기록 시간이 성장의 중심이 되도록 하루 3번까지만.
class Snack {
  const Snack({required this.id, required this.name, required this.price});
  final String id;
  final String name;
  final int price;

  int get sunshine => (price / 3).round();
  String get asset => 'assets/snacks/$id.png';
}

const snacksPerDay = 3;

const snackCatalog = <Snack>[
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
