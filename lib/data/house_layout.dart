import 'dart:convert';

import '../domain/house.dart';

/// 집 모습 한 장(꾸미기 '되돌리기'용): 가구 자리·벽 장식·방별 벽지·바닥. 가진 물건과 씨앗은 담지 않는다.
class HouseLayout {
  HouseLayout({
    required List<HousePlacement> house,
    required Map<String, String> wall,
    required Map<int, String> papers,
    required Map<int, String> floors,
  })  : house = [for (final p in house) p.copyWith()],
        wall = Map.of(wall),
        papers = Map.of(papers),
        floors = Map.of(floors);

  final List<HousePlacement> house;
  final Map<String, String> wall;
  final Map<int, String> papers, floors;

  late final String _sig = jsonEncode([
    (house.map((p) => jsonEncode(p.toJson())).toList()..sort()),
    ([for (final e in wall.entries) '${e.key}=${e.value}']..sort()),
    ([for (final e in papers.entries) '${e.key}=${e.value}']..sort()),
    ([for (final e in floors.entries) '${e.key}=${e.value}']..sort()),
  ]);

  bool same(HouseLayout o) => _sig == o._sig;
}
