import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';

import 'analytics.dart';
import 'app_controller.dart';
import 'friend_service.dart';

/// 앱에서 쓰는 친구 연결 하나. Firebase가 붙기 전에는 기기 안 체험용 친구.
FriendService friendService = FakeFriendService();

/// 친구 단추를 보일지. 진짜 서버가 붙기 전에는 웹 시험판과 개발 중에만 보인다:
/// 연습용 친구가 든 채 스토어에 내면 미완성 기능으로 심사에서 막힌다(애플 심사 지침 2.1).
bool get friendsAvailable => !friendService.demo || kIsWeb || kDebugMode;

/// 내 집 카드가 바뀌면(기록 시작·끝, 가구 옮기기 등) 잠시 모았다가 친구 서버에 올린다.
/// 친구 기능을 시작한 사람만 올린다(안 쓰는 사람은 서버에 아무것도 안 간다). 한 번 시작했으면 앱을 켤 때마다
/// 이어서 연결한다. 그러지 않으면 친구 화면을 열기 전까지 친구에게 예전 모습이 보인다.
class FriendSync {
  FriendSync(this.c, this.f) {
    c.addListener(_changed);
    if (c.friendsOn && friendsAvailable) _resume();
  }

  final AppController c;
  final FriendService f;
  Timer? _wait;
  String? _last;

  Future<void> _resume() async {
    try {
      await f.start();
      await push();
    } catch (e, st) {
      Analytics.error(e, st, where: 'friends'); // 친구 화면을 열면 다시 연결한다
    }
  }

  void _changed() {
    if (!f.ready || !c.friendsOn) {
      _wait?.cancel();
      _last = null; // 그만두었다 다시 시작하면 처음부터 올린다
      return;
    }
    _wait?.cancel();
    _wait = Timer(const Duration(seconds: 2), push);
  }

  /// 지금 카드를 올린다(바뀐 게 없으면 건너뛴다. 올린 시각은 비교에서 뺀다).
  Future<void> push() async {
    final card = c.myHouseCard();
    if (card == null || !f.ready || !c.friendsOn) return;
    final j = card.toJson()..remove('u');
    final s = jsonEncode(j);
    if (s == _last) return;
    _last = s;
    try {
      await f.publish(card);
    } catch (_) {
      _last = null; // 다음 변화 때 다시 시도
    }
  }

  void dispose() {
    _wait?.cancel();
    c.removeListener(_changed);
  }
}
