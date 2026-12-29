import 'data/analytics.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:intl/date_symbol_data_local.dart';

import 'data/app_controller.dart';
import 'data/friend_sync.dart';
import 'data/storage.dart';
import 'ui/app.dart';
import 'ui/load_notice.dart';
import 'ui/music.dart';
// 웹 엔진은 읽어 주기 받는 쪽 모양이 달라 폰 앱에서만 쓴다.
import 'ui/plain_semantics_web.dart' if (dart.library.ffi) 'ui/plain_semantics.dart';
import 'ui/reminder.dart';

Future<void> main() async {
  HaruBinding.ensureInitialized();
  // 사용 기록·오류 수집: 기기에 최근 것을 남기고, 처리 못 한 오류를 모은다.
  Analytics.persist = true;
  Analytics.catchErrors();
  await _safely('analytics', Analytics.load);
  await _safely('dates', initializeDateFormatting);
  final controller = AppController(storage: PrefsStorage(), deviceLang: () => WidgetsBinding.instance.platformDispatcher.locale.languageCode);
  try {
    await controller.load();
  } catch (e, st) {
    // 저장소를 못 열었다. 빈 상태로 시작하면 멀쩡한 기록을 덮어쓰므로, 멈추고 다시 시도하게 한다.
    Analytics.error(e, st, fatal: true, where: 'load');
    controller.applyLang();
    runApp(const LoadErrorApp(retry: main));
    return;
  }
  // 시험용 탭: 주소 뒤에 ?test=1 을 붙여 열면 켜지고 ?test=0 이면 꺼진다.
  final t = Uri.base.queryParameters['test'];
  if (t == '1') await controller.setTestMode(true);
  if (t == '0') await controller.setTestMode(false);
  // 언어 시험: ?lang=en / ?lang=ko (저장된다), ?lang=auto 는 기기 언어로.
  final l = Uri.base.queryParameters['lang'];
  if (l != null) await controller.setLang(l == 'auto' ? null : l);
  FriendSync(controller, friendService);
  LicenseRegistry.addLicense(() async* {
    yield LicenseEntryWithLineBreaks(['Gowun Dodum (font)'], await rootBundle.loadString('assets/fonts/OFL.txt'));
  });
  // 소리를 못 켜도 앱은 열려야 한다.
  await _safely('music', MusicPlayer.setUp);
  runApp(HaruApp(controller: controller));
  // 알림은 상태를 보고 스스로 다시 건다. 실패해도 앱은 그대로.
  Reminder.attach(controller);
}

/// 없어도 앱을 쓸 수 있는 준비. 실패하거나 5초 넘게 걸리면 적어 두고 넘어간다.
Future<void> _safely(String where, Future<void> Function() f) async {
  try {
    await f().timeout(const Duration(seconds: 5));
  } catch (e, st) {
    Analytics.error(e, st, where: where);
  }
}
