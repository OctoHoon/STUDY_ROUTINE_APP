// 상점·꾸미기 화면 점검용 시작점: flutter build web -t tools/shots/shop_preview.dart
// 주소: ?at=&pet=cat&stage=2&seeds=5000&rooms=6,4,2&own=all|id,id&house=[...]&wall={"h6-14":"win_farm"}&themes={"6":"farm"}&floors={"6":"farm"}&lang=ko&ts=1.5(글씨 크기)
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:haru_sprout/data/app_controller.dart';
import 'package:haru_sprout/data/storage.dart';
import 'package:haru_sprout/domain/furniture.dart';
import 'package:haru_sprout/domain/house.dart';
import 'package:haru_sprout/domain/species.dart';
import 'package:haru_sprout/domain/wall.dart';
import 'package:haru_sprout/ui/app.dart';
import 'package:intl/date_symbol_data_local.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting();
  final q = Uri.base.queryParameters;
  final now = DateTime.parse(q['at'] ?? '2026-12-22T14:46:00');
  final sp = Species.values.byName(q['pet'] ?? 'cat');
  final c = AppController(storage: MemoryStorage(), clock: () => now);
  await c.load();
  await c.setLang(q['lang'] ?? 'ko');
  await c.onboard(goal: '올해 자격증 합격', species: sp, petName: '콩이');
  await c.setTutorialDone(true);
  await c.markEntered();
  await c.setSound(false);
  await c.setMusic(on: false);
  await c.debugSetPet(sp, int.parse(q['stage'] ?? '2'));
  await c.debugAddSeeds(99999);
  final st = c.state;
  // 방은 정식으로 지어 창문 등 딸린 처리까지 거친다.
  final want = {for (final r in (q['rooms'] ?? '6').split(',')) int.parse(r)};
  for (final id in houseBuildOrder) {
    if (want.contains(id)) await c.buyRoom(id);
  }
  if (q['own'] case final o?) {
    final ids = o == 'all' ? [for (final f in furnitureCatalog) f.id] : o.split(',');
    st.owned.addAll(ids);
    if (o == 'all') {
      for (final w in wallCatalog) {
        st.wallOwned[w.id] = 3;
      }
      st.owned.addAll([for (final s in [...houseWallpapers, ...houseFloors]) s.ownKey]);
    }
  }
  if (q['house'] case final h?) {
    st.house
      ..clear()
      ..addAll([for (final j in jsonDecode(h) as List) HousePlacement.fromJson(j as Map<String, dynamic>)!]);
  }
  if (q['wall'] case final w?) {
    st.wall
      ..clear()
      ..addAll((jsonDecode(w) as Map).cast<String, String>());
  }
  if (q['themes'] case final t?) (jsonDecode(t) as Map).forEach((k, v) => st.roomThemes[int.parse(k as String)] = v as String);
  if (q['floors'] case final t?) (jsonDecode(t) as Map).forEach((k, v) => st.roomFloors[int.parse(k as String)] = v as String);
  await c.setHouseCam(q['cam'] ?? 'room');
  await c.debugAddSeeds(int.parse(q['seeds'] ?? '5000') - st.seeds);
  final ts = double.parse(q['ts'] ?? '1');
  runApp(Builder(
      builder: (x) => MediaQuery(
          data: MediaQueryData.fromView(View.of(x)).copyWith(textScaler: ts == 1 ? null : TextScaler.linear(ts)), child: HaruApp(controller: c))));
  SemanticsBinding.instance.ensureSemantics(); // 자동 점검이 글자로 단추를 찾게
}
