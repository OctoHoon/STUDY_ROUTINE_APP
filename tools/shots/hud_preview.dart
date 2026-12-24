// 집 화면 표시 시안 캡처용 시작점: flutter build web -t tools/shots/hud_preview.dart (주소 ?hud=sign|calendar|pill&at=&lang=&seeds=)
import 'package:flutter/material.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:haru_sprout/data/app_controller.dart';
import 'package:haru_sprout/data/storage.dart';
import 'package:haru_sprout/domain/species.dart';
import 'package:haru_sprout/ui/app.dart';
import 'package:haru_sprout/ui/screens/home_screen.dart';
import 'package:haru_sprout/ui/widgets/home_hud.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting();
  final q = Uri.base.queryParameters;
  var now = DateTime.parse(q['at'] ?? '2026-12-24T14:46:00');
  final c = AppController(storage: MemoryStorage(), clock: () => now);
  await c.load();
  await c.setLang(q['lang'] ?? 'ko');
  await c.onboard(goal: '올해 자격증 합격', species: Species.cat, petName: '콩이');
  await c.setTutorialDone(true);
  await c.markEntered();
  await c.setSound(false);
  await c.setMusic(on: false);
  await c.debugSetPet(Species.cat, 2);
  await c.debugAddSeeds(int.parse(q['seeds'] ?? '1240') - c.state.seeds);
  final h = q['hud'];
  previewHud = h == null ? null : HudStyle.values.byName(h);
  runApp(HaruApp(controller: c));
}
