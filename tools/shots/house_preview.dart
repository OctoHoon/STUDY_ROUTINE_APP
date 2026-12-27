// 집 화면 캡처용 시작점: flutter build web -t tools/shots/house_preview.dart
// 주소 ?at=2026-12-24T14:46:00&pet=cat&stage=2&house=[{"id":"bed_quilt","x":15,"y":18,"r":1}, ...] (칸·방향은 HousePlacement.toJson)
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:haru_sprout/data/app_controller.dart';
import 'package:haru_sprout/data/storage.dart';
import 'package:haru_sprout/domain/house.dart';
import 'package:haru_sprout/domain/species.dart';
import 'package:haru_sprout/ui/app.dart';
import 'package:intl/date_symbol_data_local.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting();
  final q = Uri.base.queryParameters;
  final now = DateTime.parse(q['at'] ?? '2026-12-24T14:46:00');
  final sp = Species.values.byName(q['pet'] ?? 'cat');
  final c = AppController(storage: MemoryStorage(), clock: () => now);
  await c.load();
  await c.onboard(goal: '올해 자격증 합격', species: sp, petName: '콩이');
  await c.setTutorialDone(true);
  await c.markEntered();
  await c.setSound(false);
  await c.setMusic(on: false);
  await c.debugSetPet(sp, int.parse(q['stage'] ?? '2'));
  if (q['house'] case final h?) {
    c.state.house
      ..clear()
      ..addAll([for (final j in jsonDecode(h) as List) HousePlacement.fromJson(j as Map<String, dynamic>)!]);
  }
  runApp(HaruApp(controller: c));
}
