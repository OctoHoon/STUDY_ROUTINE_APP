import 'package:flutter/material.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'data/app_controller.dart';
import 'data/friend_sync.dart';
import 'data/storage.dart';
import 'ui/app.dart';
import 'ui/music.dart';
import 'ui/reminder.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting('ko');
  final controller = AppController(storage: PrefsStorage());
  await controller.load();
  // 시험용 탭: 주소 뒤에 ?test=1 을 붙여 열면 켜지고 ?test=0 이면 꺼진다.
  final t = Uri.base.queryParameters['test'];
  if (t == '1') await controller.setTestMode(true);
  if (t == '0') await controller.setTestMode(false);
  FriendSync(controller, friendService);
  await MusicPlayer.setUp();
  runApp(HaruApp(controller: controller));
  final st = controller.state;
  if (st.onboarded) {
    // 매번 다시 걸어 둔다(시간대 변경·재설치 대비). 실패해도 앱은 그대로.
    Reminder.apply(on: st.reminderOn, minutes: st.reminderMinutes, petName: st.petName ?? '펫');
  }
}
