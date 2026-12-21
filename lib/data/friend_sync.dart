import 'dart:async';
import 'dart:convert';

import 'app_controller.dart';
import 'friend_service.dart';

/// 앱에서 쓰는 친구 연결 하나. Firebase가 붙기 전에는 기기 안 체험용 친구.
FriendService friendService = FakeFriendService();

/// 내 집 카드가 바뀌면(기록 시작·끝, 가구 옮기기 등) 잠시 모았다가 친구 서버에 올린다.
/// 친구 화면을 한 번 열어 연결된 뒤부터만 올린다(친구 기능을 안 쓰는 사람은 서버에 아무것도 안 간다).
class FriendSync {
  FriendSync(this.c, this.f) {
    c.addListener(_changed);
  }

  final AppController c;
  final FriendService f;
  Timer? _wait;
  String? _last;

  void _changed() {
    if (!f.ready) return;
    _wait?.cancel();
    _wait = Timer(const Duration(seconds: 2), push);
  }

  /// 지금 카드를 올린다(바뀐 게 없으면 건너뛴다. 올린 시각은 비교에서 뺀다).
  Future<void> push() async {
    final card = c.myHouseCard();
    if (card == null || !f.ready) return;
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
