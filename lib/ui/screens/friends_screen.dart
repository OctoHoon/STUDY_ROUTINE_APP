import '../../data/analytics.dart';
import '../../l10n/tr.dart';
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';

import '../../data/app_controller.dart';
import '../../data/friend_service.dart';
import '../../domain/friends.dart';
import '../keep_words.dart';
import '../sfx.dart';
import '../theme.dart';
import '../widgets/currency.dart' show inkColor;
import '../widgets/day_clock.dart';
import '../widgets/house_stage.dart';
import '../widgets/pet_sprite.dart';

/// 친구 화면을 연다(처음 열 때 서버에 연결한다).
Future<void> openFriends(BuildContext context, AppController c, FriendService f) =>
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => FriendsScreen(controller: c, friends: f)));

/// 친구: 내 코드·코드로 추가·받은 요청·친구 목록(지금 하는 일). 누르면 친구 집 구경.
class FriendsScreen extends StatefulWidget {
  const FriendsScreen({super.key, required this.controller, required this.friends});
  final AppController controller;
  final FriendService friends;

  @override
  State<FriendsScreen> createState() => _FriendsScreenState();
}

class _FriendsScreenState extends State<FriendsScreen> {
  final _code = TextEditingController();
  Timer? _tick;
  bool _busy = false;
  String? _error;

  FriendService get f => widget.friends;

  @override
  void initState() {
    super.initState();
    f.addListener(_changed);
    if (widget.controller.friendsOn) _connect();
    // '32분째'가 흘러가게 1분마다 다시 그린다.
    _tick = Timer.periodic(const Duration(minutes: 1), (_) => _changed());
  }

  Future<void> _connect() async {
    if (_error != null) setState(() => _error = null);
    try {
      await f.start();
      final card = widget.controller.myHouseCard();
      if (card != null) await f.publish(card);
    } catch (_) {
      if (mounted) setState(() => _error = tr('친구 서버에 연결하지 못했어요. 잠시 뒤 다시 열어 주세요.'));
    }
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    f.removeListener(_changed);
    _tick?.cancel();
    _code.dispose();
    super.dispose();
  }

  Future<void> _add() async {
    if (_busy) return;
    setState(() => _busy = true);
    FriendAddResult r;
    try {
      r = await f.request(_code.text);
    } catch (_) {
      r = FriendAddResult.error;
    }
    Analytics.log('friend_request', {'result': r.name});
    if (!mounted) return;
    setState(() => _busy = false);
    final msg = switch (r) {
      FriendAddResult.sent => tr('친구 요청을 보냈어요. 친구가 수락하면 집에 놀러 갈 수 있어요.'),
      FriendAddResult.friends => tr('이제 친구예요!'),
      FriendAddResult.self => tr('내 코드예요. 친구의 코드를 넣어 주세요.'),
      FriendAddResult.badCode => tr('코드는 여섯 글자예요. 다시 확인해 주세요.'),
      FriendAddResult.notFound => tr('그런 코드를 찾지 못했어요.'),
      FriendAddResult.already => tr('이미 친구이거나 요청을 보낸 사이예요.'),
      FriendAddResult.unavailable => tr('이 코드로는 친구를 맺을 수 없어요.'),
      FriendAddResult.error => tr('연결이 잠깐 끊겼어요. 다시 해 주세요.'),
    };
    if (r == FriendAddResult.sent || r == FriendAddResult.friends) {
      _code.clear();
      SfxPlayer.play(Sfx.tap);
    }
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(keepWords(msg))));
  }

  /// 서버에 부탁하는 일. 실패하면 멈추지 않고 알린다. 되었으면 true.
  Future<bool> _do(Future<void> Function() f) async {
    try {
      await f();
      return true;
    } catch (_) {
      _say(tr('연결이 잠깐 끊겼어요. 다시 해 주세요.'));
      return false;
    }
  }

  /// 보여 줄 것을 바꾸면 기다리지 않고 바로 올린다(감춘 것이 잠시라도 남지 않게).
  Future<void> _shareChanged() async {
    _changed();
    final card = widget.controller.myHouseCard();
    if (card != null && f.ready) await _do(() => f.publish(card));
  }

  void _say(String msg) {
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(keepWords(msg))));
  }

  Future<void> _begin() async {
    await widget.controller.setFriendsOn(true);
    _changed();
    await _connect();
  }

  Future<void> _report(FriendEntry e, String name) async {
    final why = await showDialog<FriendReport>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: Text(tr('무엇이 불편했나요?')),
        children: [
          for (final (r, label) in [
            (FriendReport.name, tr('이름이나 글이 불쾌해요')),
            (FriendReport.bully, tr('나를 괴롭혀요')),
            (FriendReport.spam, tr('모르는 사람이 자꾸 요청해요')),
            (FriendReport.other, tr('다른 이유예요')),
          ])
            SimpleDialogOption(key: Key('report-${r.name}'), onPressed: () => Navigator.pop(ctx, r), child: Text(label)),
        ],
      ),
    );
    if (why == null) return;
    if (await _do(() => f.report(e.uid, why))) {
      Analytics.log('friend_report', {'why': why.name});
      _say(tr('신고했어요. {p0|은} 차단해서 이제 보이지 않아요.', {'p0': name}));
    }
  }

  /// 친구 기능 그만두기 = 친구 계정 삭제(앱의 펫·기록은 그대로).
  Future<void> _quit() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(tr('친구 계정을 지울까요?')),
        content: Text(keepWords(tr('친구 목록과 내 코드, 친구에게 보이던 내 집이 바로 지워지고 되돌릴 수 없어요. 이 휴대폰의 펫과 기록은 그대로예요.'))),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(tr('그대로 두기'))),
          FilledButton(key: const Key('friendQuitConfirm'), onPressed: () => Navigator.pop(ctx, true), child: Text(tr('지우기'))),
        ],
      ),
    );
    if (ok != true || !await _do(f.deleteAccount)) return;
    Analytics.log('friend_quit');
    await widget.controller.setFriendsOn(false);
    if (mounted) Navigator.pop(context);
  }

  Future<void> _menu(FriendEntry e) async {
    final name = e.card?.name ?? tr('친구');
    final pick = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      // 큰 글씨·작은 폰에서 맨 아래 '신고하기'가 화면 밖으로 밀리지 않게.
      builder: (ctx) => SafeArea(
        child: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
          if (e.link == FriendLink.friend) ListTile(
            key: const Key('friendRemove'),
            leading: const Icon(Icons.person_remove_outlined),
            title: Text(tr('친구 끊기')),
            subtitle: Text(keepWords(tr('서로 친구 목록에서 빠져요. 다시 코드로 맺을 수 있어요.'))),
            onTap: () => Navigator.pop(ctx, 'remove'),
          ),
          ListTile(
            key: const Key('friendBlock'),
            leading: const Icon(Icons.block, color: HaruColors.stamp),
            title: Text(tr('차단하기')),
            subtitle: Text(keepWords(tr('친구가 끊기고, 이 사람은 다시 요청할 수 없어요. 상대에겐 알리지 않아요.'))),
            onTap: () => Navigator.pop(ctx, 'block'),
          ),
          ListTile(
            key: const Key('friendReport'),
            leading: const Icon(Icons.flag_outlined, color: HaruColors.stamp),
            title: Text(tr('신고하기')),
            subtitle: Text(keepWords(tr('불쾌한 이름이나 글을 알려 주세요. 차단도 함께 돼요.'))),
            onTap: () => Navigator.pop(ctx, 'report'),
          ),
        ])),
      ),
    );
    if (pick == null || !mounted) return;
    if (pick == 'report') return _report(e, name);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(pick == 'block' ? tr('{p0|을} 차단할까요?', {'p0': name}) : tr('{p0}, 친구를 끊을까요?', {'p0': name})),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(tr('그대로 두기'))),
          FilledButton(
              key: const Key('friendConfirm'),
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(pick == 'block' ? tr('차단') : tr('끊기'))),
        ],
      ),
    );
    if (ok != true) return;
    if (pick == 'block') {
      if (await _do(() => f.block(e.uid))) Analytics.log('friend_block');
    } else {
      if (await _do(() => f.remove(e.uid))) Analytics.log('friend_remove');
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    final now = DateTime.now();
    final code = f.myCode;
    final friends = f.friends
      // 지금 기록 중인 친구가 위로.
      ..sort((a, b) => (b.card?.busyAt(now) == true ? 1 : 0) - (a.card?.busyAt(now) == true ? 1 : 0));
    if (!c.friendsOn) return _intro();
    return Scaffold(
      appBar: AppBar(title: Text(tr('친구'))),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          if (f.demo)
            Container(
              key: const Key('friendDemo'),
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(color: HaruColors.yellowSoft, borderRadius: BorderRadius.circular(12)),
              child: Text(keepWords(tr('체험판이에요. 지금 보이는 친구는 연습용이고, 진짜 친구 연결은 정식 판에서 열려요.')),
                  style: const TextStyle(fontSize: 13)),
            ),
          if (_error != null)
            Row(children: [
              Expanded(child: Text(keepWords(_error!), style: const TextStyle(color: HaruColors.stamp))),
              TextButton(onPressed: _connect, child: Text(tr('다시 시도'))),
            ]),
          // 내 코드.
          _Box(
            child: Row(children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(tr('내 친구 코드'), style: TextStyle(fontSize: 13, color: HaruColors.brown)),
                  const SizedBox(height: 2),
                  Text(code == null ? tr('연결 중…') : prettyFriendCode(code),
                      key: const Key('myFriendCode'),
                      style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800, letterSpacing: 2, color: inkColor)),
                ]),
              ),
              IconButton(
                tooltip: tr('복사'),
                onPressed: code == null
                    ? null
                    : () {
                        Clipboard.setData(ClipboardData(text: prettyFriendCode(code)));
                        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(tr('코드를 복사했어요.'))));
                      },
                icon: const Icon(Icons.copy_rounded),
              ),
              IconButton(
                tooltip: tr('보내기'),
                onPressed: code == null
                    ? null
                    : () => SharePlus.instance.share(ShareParams(
                        text: tr('하루새싹에서 친구 해요! 친구 코드: {p0}', {'p0': prettyFriendCode(code)}))),
                icon: const Icon(Icons.ios_share_rounded),
              ),
            ]),
          ),
          const SizedBox(height: 10),
          // 코드로 추가.
          Row(children: [
            Expanded(
              child: TextField(
                key: const Key('friendCodeField'),
                controller: _code,
                textCapitalization: TextCapitalization.characters,
                maxLength: 7,
                decoration: InputDecoration(hintText: tr('친구 코드 (예: K7M-2QX)'), hintMaxLines: 2, counterText: ''),
                onSubmitted: (_) => _add(),
              ),
            ),
            const SizedBox(width: 8),
            FilledButton(key: const Key('friendAdd'), onPressed: f.ready && !_busy ? _add : null, child: Text(tr('추가'))),
          ]),
          if (f.incoming.isNotEmpty) ...[
            _Head(tr('받은 요청')),
            for (final e in f.incoming)
              _Box(
                key: Key('incoming-${e.uid}'),
                child: Column(children: [
                  Row(children: [
                    _PetFace(e.card),
                    const SizedBox(width: 10),
                    Expanded(child: Text(keepWords(tr('{p0|이} 친구가 되고 싶대요', {'p0': e.card?.name ?? tr('누군가')})), style: const TextStyle(fontWeight: FontWeight.w600))),
                    IconButton(key: Key('incomingMenu-${e.uid}'), tooltip: tr('더 보기'), onPressed: () => _menu(e), icon: const Icon(Icons.more_vert)),
                  ]),
                  Row(mainAxisAlignment: MainAxisAlignment.end, children: [
                    TextButton(onPressed: () => _do(() => f.decline(e.uid)), child: Text(tr('거절'))),
                    const SizedBox(width: 4),
                    FilledButton(key: Key('accept-${e.uid}'), onPressed: () {
                      Analytics.log('friend_accept');
                      _do(() => f.accept(e.uid));
                    }, child: Text(tr('수락'))),
                  ]),
                ]),
              ),
          ],
          _Head(friends.isEmpty ? tr('친구') : tr('친구 {p0}명', {'p0': friends.length})),
          if (friends.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Text(keepWords(tr('아직 친구가 없어요. 내 코드를 보내거나 친구 코드를 넣어 보세요. 친구가 되면 서로의 집에 놀러 가고, 지금 무엇을 하는지 볼 수 있어요.')),
                  style: const TextStyle(color: HaruColors.brown)),
            ),
          for (final e in friends)
            _FriendTile(
              key: Key('friend-${e.uid}'),
              entry: e,
              now: now,
              onTap: e.card == null
                  ? null
                  : () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => FriendHouseScreen(entry: e, controller: c, friends: f))),
              onMenu: () => _menu(e),
            ),
          if (f.outgoing.isNotEmpty) ...[
            _Head(tr('보낸 요청')),
            for (final e in f.outgoing)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: _PetFace(e.card),
                title: Text(e.card?.name ?? prettyFriendCode(e.code ?? '')),
                subtitle: Text(tr('수락을 기다리는 중')),
                trailing: TextButton(onPressed: () => _do(() => f.remove(e.uid)), child: Text(tr('취소'))),
              ),
          ],
          const SizedBox(height: 16),
          _Head(tr('친구에게 보여 줄 것')),
          SwitchListTile(
            key: const Key('friendShareClock'),
            contentPadding: EdgeInsets.zero,
            value: c.state.friendShareClock,
            onChanged: (v) async {
              await c.setFriendShareClock(v);
              await _shareChanged();
            },
            title: Text(tr('오늘 시계 보여 주기')),
            subtitle: Text(keepWords(c.state.friendShareClock
                ? tr('친구 집 구경 때 내 오늘 시계가 보여요. 할 일 이름 없이 분류 색만 보여요.')
                : tr('친구에게 내 오늘 시계가 보이지 않아요. 지금 하는 일과 오늘 기록 시간만 보여요.'))),
          ),
          SwitchListTile(
            key: const Key('friendShareTitle'),
            contentPadding: EdgeInsets.zero,
            value: c.state.friendShareTitle,
            onChanged: (v) async {
              await c.setFriendShareTitle(v);
              await _shareChanged();
            },
            title: Text(tr('할 일 이름과 다짐도 보여 주기')),
            subtitle: Text(keepWords(c.state.friendShareTitle
                ? tr('친구에게 "영어 단어 외우기 중"처럼 이름과 다짐 액자 글이 보여요.')
                : tr('친구에게는 "학습 중"처럼 분류만 보이고, 다짐 액자는 보이지 않아요.'))),
          ),
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton(
              key: const Key('friendQuit'),
              onPressed: f.ready ? _quit : null,
              child: Text(tr('친구 기능 그만두기(계정 삭제)'), style: const TextStyle(color: HaruColors.stamp)),
            ),
          ),
        ],
      ),
    );
  }

  /// 처음 열 때: 친구에게 무엇이 보이는지 먼저 알리고, 시작하기를 눌러야 연결한다.
  Widget _intro() {
    Widget line(IconData i, String t) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Row(children: [
            Icon(i, size: 22, color: HaruColors.brown),
            const SizedBox(width: 10),
            Expanded(child: Text(keepWords(t), style: const TextStyle(color: inkColor))),
          ]),
        );
    return Scaffold(
      appBar: AppBar(title: Text(tr('친구'))),
      body: ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 32), children: [
        _Box(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(tr('친구에게는 이런 것이 보여요'), style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: inkColor)),
            const SizedBox(height: 6),
            line(Icons.pets, tr('펫과 펫 이름, 꾸민 집')),
            line(Icons.schedule, tr('지금 하는 일의 분류와 오늘 기록 시간, 연속 출석')),
            line(Icons.lock_outline, tr('할 일 이름과 다짐은 켜야만 보이고, 일기는 절대 보이지 않아요')),
          ]),
        ),
        const SizedBox(height: 8),
        Text(keepWords(tr('시작하면 이 내용이 친구 서버에 저장돼요. 언제든 그만두고 모두 지울 수 있어요.')),
            style: const TextStyle(fontSize: 13, color: HaruColors.brown)),
        const SizedBox(height: 16),
        FilledButton(key: const Key('friendBegin'), onPressed: _begin, child: Text(tr('시작하기'))),
      ]),
    );
  }
}

class _Head extends StatelessWidget {
  const _Head(this.text);
  final String text;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 18, bottom: 6),
        child: Text(text, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: inkColor)),
      );
}

class _Box extends StatelessWidget {
  const _Box({super.key, required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: inkColor, width: 2),
        ),
        child: child,
      );
}

class _PetFace extends StatelessWidget {
  const _PetFace(this.card, {this.size = 48});
  final HouseCard? card;
  final double size;
  @override
  Widget build(BuildContext context) {
    final k = card;
    if (k == null) return SizedBox(width: size, height: size, child: const Icon(Icons.person_outline));
    return SizedBox(width: size, height: size, child: PixelImage(petStageAsset(k.species, k.stage), size: size));
  }
}

class _FriendTile extends StatelessWidget {
  const _FriendTile({super.key, required this.entry, required this.now, this.onTap, required this.onMenu});
  final FriendEntry entry;
  final DateTime now;
  final VoidCallback? onTap;
  final VoidCallback onMenu;

  @override
  Widget build(BuildContext context) {
    final k = entry.card;
    final busy = k?.busyAt(now) ?? false;
    final col = busy ? categoryColors[k!.activity!]! : HaruColors.line;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.only(bottom: 8),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: inkColor, width: 2),
        ),
        clipBehavior: Clip.antiAlias,
        child: IntrinsicHeight(
          child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Container(width: 8, color: col),
            const SizedBox(width: 8),
            Padding(padding: const EdgeInsets.symmetric(vertical: 8), child: _PetFace(k, size: 56)),
            const SizedBox(width: 10),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 10),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.center, children: [
                  Text(k?.name ?? tr('친구'), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: inkColor)),
                  const SizedBox(height: 2),
                  Text(
                    k == null ? tr('집을 아직 꾸미지 않았어요') : k.statusLine(now),
                    key: Key('friendStatus-${entry.uid}'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        fontSize: 13,
                        fontWeight: busy ? FontWeight.w700 : FontWeight.w500,
                        color: busy ? Color.lerp(col, inkColor, 0.35) : HaruColors.brown),
                  ),
                  if (k != null && k.streakAt(now) > 1)
                    Text(tr('연속 {p0}일', {'p0': k.streakAt(now)}), style: const TextStyle(fontSize: 12, color: HaruColors.brown)),
                ]),
              ),
            ),
            IconButton(tooltip: tr('더 보기'), onPressed: onMenu, icon: const Icon(Icons.more_vert)),
          ]),
        ),
      ),
    );
  }
}

/// 친구 집 구경(보기만): 친구 펫이 지금 하는 일을 집에서 한다.
class FriendHouseScreen extends StatefulWidget {
  const FriendHouseScreen({super.key, required this.entry, required this.controller, required this.friends});
  final FriendEntry entry;
  final AppController controller;
  final FriendService friends;

  @override
  State<FriendHouseScreen> createState() => _FriendHouseScreenState();
}

class _FriendHouseScreenState extends State<FriendHouseScreen> {
  late HouseCard _card = widget.entry.card!;
  Timer? _tick;

  AppController get controller => widget.controller;

  @override
  void initState() {
    super.initState();
    widget.friends.addListener(_changed);
    // 보고 있는 동안에도 '몇 분째'와 시계가 흘러간다.
    _tick = Timer.periodic(const Duration(minutes: 1), (_) => setState(() {}));
  }

  /// 친구가 기록을 시작하거나 끝내면 바로 바뀐다. 그사이 친구가 끊겼으면 마지막 모습을 그대로 둔다.
  void _changed() {
    for (final e in widget.friends.friends) {
      if (e.uid == widget.entry.uid && e.card != null && mounted) setState(() => _card = e.card!);
    }
  }

  @override
  void dispose() {
    widget.friends.removeListener(_changed);
    _tick?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final k = _card;
    final now = DateTime.now();
    final busy = k.busyAt(now);
    // 오늘 기록: 끝낸 기록 + 지금 하는 중인 시간.
    final total = k.todayMinutesAt(now) + (busy ? now.difference(k.since!).inMinutes : 0);
    return Scaffold(
      appBar: AppBar(title: Text(tr('{p0}네 집', {'p0': k.name}))),
      body: Column(children: [
        HouseStage(
            key: const Key('friendHouse'),
            species: k.species,
            stage: k.stage,
            placements: k.house,
            rooms: k.rooms,
            roomThemes: k.roomThemes,
            roomFloors: k.roomFloors,
            wall: k.wall,
            motto: k.motto ?? '',
            doorPlate: tr('{p0}네 집', {'p0': k.name}),
            activity: busy ? k.activity : null,
            activityTitle: busy ? k.title : null,
            activitySeed: k.since?.millisecondsSinceEpoch,
            skyClock: controller.skyNow,
            bubble: busy ? null : tr('놀러 왔구나!'),
            // 키 큰 폰은 아래 빈칸 대신 집을 크게(12-22 점검: 시계 아래가 비고 집이 작아 보임).
            heightFactor: 1 + ((MediaQuery.of(context).size.height - 700) / 400).clamp(0.0, 0.35),
          ),
        Container(height: 2, color: inkColor),
        // 작은 폰에서 아래 글이 잘리지 않게 남은 칸 안에서 스크롤(12-22 점검: SE에서 안내 글 잘림).
        Expanded(
            child: Container(
          color: HaruColors.cream,
          child: SingleChildScrollView(
              child: Container(
          width: double.infinity,
          color: HaruColors.cream,
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
          child: SafeArea(
            top: false,
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
              Text(k.statusLine(now),
                  key: const Key('friendHouseStatus'),
                  style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                      color: busy ? Color.lerp(categoryColors[k.activity!]!, inkColor, 0.35) : inkColor)),
              const SizedBox(height: 4),
              Text(
                  [
                    if (total > 0) tr('오늘 {p0} 기록', {'p0': _hm(total)}),
                    if (k.streakAt(now) > 1) tr('연속 출석 {p0}일', {'p0': k.streakAt(now)}),
                  ].join(' · '),
                  style: const TextStyle(color: HaruColors.brown)),
              const SizedBox(height: 12),
              if (k.day != null) Center(child: _FriendClock(card: k, controller: controller)),
              const SizedBox(height: 8),
              Text(keepWords(busy ? tr('친구가 열심히 하는 중이에요. 조용히 구경하고 가요.') : tr('친구 집에 놀러 왔어요. 가구 배치도 구경해 보세요.')),
                  style: const TextStyle(fontSize: 13, color: HaruColors.brown)),
            ]),
          ),
        ))),
        ),
      ]),
    );
  }

  String _hm(int m) => _friendHm(m);
}

String _friendHm(int m) => fmtHm(m);

/// 친구의 오늘 시계(분류 색만, 할 일 이름 없음). 기록 중이면 시작부터 지금까지를 옅게 이어 그린다.
class _FriendClock extends StatelessWidget {
  const _FriendClock({required this.card, required this.controller});
  final HouseCard card;
  final AppController controller;

  @override
  Widget build(BuildContext context) {
    final now = controller.clock();
    final today = card.day == controller.todayKey;
    final parts = [
      if (today) for (final (a, b, k) in card.parts) ClockPart(a, b, k),
    ];
    final s = card.since;
    if (card.busyAt(now) && s != null) {
      final d0 = DateTime.parse(controller.todayKey);
      var a = ClockPart.hourOf(s, d0), b = ClockPart.hourOf(now, d0);
      if (a >= 24) {
        a -= 24;
        b -= 24;
      }
      if (b <= 24) {
        parts.add(ClockPart(a, b, card.activity!, running: true));
      } else {
        parts
          ..add(ClockPart(a, 24, card.activity!, running: true))
          ..add(ClockPart(0, b - 24, card.activity!, running: true));
      }
    }
    var minutes = today ? card.todayMinutes : 0;
    if (card.busyAt(now) && s != null) minutes += now.difference(s).inMinutes;
    final sz = MediaQuery.of(context).size;
    return DayClock(
      key: const Key('friendClock'),
      // 키 작은 폰은 시계를 조금 줄여 아래 안내까지 한 화면에.
      size: (sz.width * 0.62).clamp(180.0, 260.0) * (sz.height < 740 ? 0.85 : 1.0),
      parts: parts,
      nowHour: hourNowOf(now),
      progress: today ? card.goal : 0,
      done: today && (card.goal ?? 0) >= 1,
      label: _friendHm(minutes),
      sublabel: tr('목표 {p0}%', {'p0': ((today ? card.goal ?? 0 : 0) * 100).round()}),
      species: card.species,
      stage: card.stage,
    );
  }
}
