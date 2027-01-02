import 'package:flutter_localizations/flutter_localizations.dart';
import '../l10n/tr.dart';
import 'package:flutter/material.dart';

import '../data/app_controller.dart';
import '../domain/models.dart';
import 'screens/missed_stamps.dart';
import 'screens/decorate_screen.dart';
import 'widgets/tutorial.dart';
import 'screens/hall_screen.dart';
import 'screens/home_screen.dart';
import 'screens/onboarding_screen.dart';
import 'screens/tasks_screen.dart';
import 'screens/test_screen.dart';
import 'screens/timer_screen.dart';
import 'dart:async';

import 'load_notice.dart';
import 'music.dart';
import 'music_track/track.dart';
import 'sfx.dart';
import 'theme.dart';
import 'widgets/currency.dart';
import 'widgets/pet_sprite.dart';

/// 앱 이름(12-14 확정). 영문 표기는 Haru Sprout.
String get appTitle => tr('하루새싹');

class HaruApp extends StatelessWidget {
  const HaruApp({super.key, required this.controller});
  final AppController controller;

  @override
  Widget build(BuildContext context) {
    // 언어가 바뀌면 시간 고르기·글자 수 같은 기본 부품 글도 따라 바뀌게 앱 전체를 다시 그린다.
    return ValueListenableBuilder<AppLang>(
      valueListenable: appLangNotifier,
      builder: (context, lang, _) => MaterialApp(
      title: appTitle,
      locale: Locale(lang.name),
      supportedLocales: const [Locale('ko'), Locale('en')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      debugShowCheckedModeBanner: false,
      theme: haruTheme(),
      // 태블릿·컴퓨터처럼 넓은 화면에선 폰 폭(최대 560)으로 가운데에 보여 준다(집·시계가 너무 커지지 않게).
      builder: (context, child) {
        // 글자는 두 배까지 키운다. 그 위로는 단추와 칸에 글이 들어가지 않는다.
        final mq = MediaQuery.of(context).copyWith(textScaler: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 2));
        const maxW = 560.0;
        if (mq.size.width <= maxW) return MediaQuery(data: mq, child: child!);
        return ColoredBox(
          color: const Color(0xFF2A1E1C),
          child: Center(
            child: SizedBox(
              width: maxW,
              child: MediaQuery(data: mq.copyWith(size: Size(maxW, mq.size.height)), child: ClipRect(child: child!)),
            ),
          ),
        );
      },
      home: MusicDirector(
        controller: controller,
        child: StorageNotice(controller: controller, child: ListenableBuilder(
        listenable: controller,
        builder: (context, _) {
          SfxPlayer.enabled = controller.state.soundOn;
          if (!controller.state.onboarded) {
            return OnboardingScreen(controller: controller);
          }
          return MainShell(controller: controller);
        },
      )),
      ),
    ),
    );
  }
}

/// 상태에 맞춰 배경음을 고른다: 기록 중이면 빗소리, 펫이 자면 자장가, 아니면 낮 곡.
/// 앱이 뒤로 가면 멈추고, 웹에서는 첫 터치 뒤에 소리를 낸다.
class MusicDirector extends StatefulWidget {
  const MusicDirector({super.key, required this.controller, required this.child});
  final AppController controller;
  final Widget child;

  @override
  State<MusicDirector> createState() => _MusicDirectorState();
}

class _MusicDirectorState extends State<MusicDirector> with WidgetsBindingObserver {
  Timer? _minute;
  Timer? _bellTick;
  String? _bellRung; // 다 채움 종을 이미 울린(또는 울릴 필요 없는) 기록

  AppController get c => widget.controller;

  /// 기록 중인 활동이 오늘 목표 시간을 다 채우는 순간 학교 종을 한 번 울린다.
  /// 시작할 때 이미 채워져 있던 활동은 울리지 않는다.
  void _checkGoalBell({bool silent = false}) {
    final a = c.state.active;
    if (a == null) return;
    final key = '${a.taskId}@${a.start.millisecondsSinceEpoch}';
    if (_bellRung == key) return;
    final task = c.taskById(a.taskId);
    if (task == null || task.targetMinutes <= 0) return;
    final before = c.taskCreditedToday(task.id);
    if (before >= task.targetMinutes) {
      _bellRung = key;
      return;
    }
    if (before + c.activeElapsed.inMinutes >= task.targetMinutes) {
      _bellRung = key;
      // 앱이 뒤에 있는 동안 한참 전에 채웠으면 돌아왔을 때 뒤늦게 울리지 않는다.
      final late = before + c.activeElapsed.inMinutes > task.targetMinutes + 1;
      if (!silent && !late) SfxPlayer.play(Sfx.bellDone);
    }
  }

  Timer? _afterBell;

  /// 기록을 막 시작했으면 시작 종(약 9.5초)이 다 울린 뒤에 활동 음악을 튼다. 그동안은 조용히.
  static const _bellLength = Duration(milliseconds: 9600);

  void _update() {
    final st = c.state;
    MusicPlayer.focusOn = st.focusMusicOn;
    MusicPlayer.setEnabled(st.musicOn);
    // 종이 울리는 동안 곡은 틀어 두되 소리만 죽인다(아이폰은 나중에 새로 틀면 막힘).
    final a = st.active;
    var hush = false;
    if (a != null && SfxPlayer.enabled) {
      final left = _bellLength - c.clock().difference(a.start);
      if (left > Duration.zero && left <= _bellLength) {
        hush = true;
        _afterBell?.cancel();
        _afterBell = Timer(left + const Duration(milliseconds: 100), _update);
      }
    }
    if (MusicTrack.hushed != hush) MusicTrack.setHushed(hush);
    MusicPlayer.want(!st.onboarded
        ? Bgm.day
        : pickBgm(
            recording: st.active != null,
            sleeping: c.petSleepingNow,
            activity: st.focusSound != 'music'
                ? Bgm.values.firstWhere((b) => b.name == st.focusSound, orElse: () => Bgm.study)
                : switch (st.active == null ? null : c.taskById(st.active!.taskId)?.category) {
              TaskCategory.exercise => Bgm.workout,
              TaskCategory.hobby => Bgm.hobby,
              TaskCategory.life => Bgm.life,
              _ => Bgm.study,
            }));
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    c.addListener(_update);
    _minute = Timer.periodic(const Duration(minutes: 1), (_) {
      c.checkDayChange();
      _update();
    });
    c.checkDayChange();
    _checkGoalBell(silent: true); // 앱을 다시 켰을 때 이미 지난 순간은 조용히 넘긴다
    _bellTick = Timer.periodic(const Duration(seconds: 2), (_) => _checkGoalBell());
    _update();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState s) {
    MusicPlayer.pauseForBackground(s != AppLifecycleState.resumed);
    if (s == AppLifecycleState.resumed) c.checkDayChange();
  }

  /// 앱을 켜 둔 채 휴대폰 언어를 바꾸면 따라 바꾼다(설정에서 언어를 골라 뒀으면 그대로).
  @override
  void didChangeLocales(List<Locale>? locales) => c.deviceLangChanged();

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    c.removeListener(_update);
    _minute?.cancel();
    _bellTick?.cancel();
    _afterBell?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Listener(
        behavior: HitTestBehavior.translucent,
        onPointerDown: (_) => MusicPlayer.onUserGesture(),
        child: widget.child,
      );
}

class MainShell extends StatefulWidget {
  const MainShell({super.key, required this.controller});
  final AppController controller;

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  int _index = 0;
  bool _wasActive = false;

  @override
  void initState() {
    super.initState();
    // 마감을 잊은 지난 날에 대신 찍어 둔 도장이 있으면 한 번 알려 준다. 앱을 켜 둔 채 날이 바뀌어도 같다.
    widget.controller.addListener(_queueMissed);
    _queueMissed();
  }

  @override
  void dispose() {
    widget.controller.removeListener(_queueMissed);
    _missedWait?.cancel();
    super.dispose();
  }

  Timer? _missedWait;

  void _queueMissed() {
    if (widget.controller.autoStamped.isEmpty) return;
    WidgetsBinding.instance.addPostFrameCallback((_) => _showMissed());
  }

  void _showMissed() {
    final c = widget.controller;
    if (!mounted || c.autoStamped.isEmpty) return;
    // 켜 둔 기록을 먼저 정리하고(그날 도장이 더 생길 수 있다), 다른 창이 떠 있으면 닫힌 뒤에 알린다.
    // 창이 닫혀도 알려 오는 것이 없으니 잠깐씩 다시 본다(예전엔 다음 기록을 시작할 때에야 떴다).
    if (c.holdMissed || c.needsCheckIn || ModalRoute.of(context)?.isCurrent == false) {
      _missedWait?.cancel();
      _missedWait = Timer(const Duration(milliseconds: 600), _showMissed);
      return;
    }
    showMissedStamps(context, c);
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    final active = c.state.active != null;
    // 기록을 시작하면 집 탭(기록 화면)으로 간다. 기록 중에도 다른 탭은 오갈 수 있다.
    if (active && !_wasActive) _index = 0;
    _wasActive = active;
    final pages = [
      active
          ? TimerScreen(controller: c)
          : HomeScreen(
              controller: c,
              onGoTasks: () => Navigator.of(context).push(MaterialPageRoute(
                    builder: (_) => TasksScreen(controller: c, pushed: true),
                  )),
              onGoShop: () => setState(() => _index = 1),
            ),
      DecorateScreen(controller: c, embedded: true, onGoHome: () => setState(() => _index = 0)),
      AlbumScreen(controller: c),
      if (c.state.testMode) TestScreen(controller: c),
    ];
    if (_index >= pages.length) _index = 0;
    final showTutorial = !c.state.tutorialDone && !active && _index == 0;
    final scaffold = Scaffold(
      body: SafeArea(child: pages[_index]),
      bottomNavigationBar: Column(mainAxisSize: MainAxisSize.min, children: [
        if (active && _index != 0) ActiveBar(controller: c, onTap: () => setState(() => _index = 0)),
        Container(height: 2, color: inkColor),
        NavigationBar(
        key: TutorialKeys.nav,
        selectedIndex: _index,
        onDestinationSelected: (i) {
          SfxPlayer.play(Sfx.tap);
          setState(() => _index = i);
        },
        destinations: [
          NavigationDestination(
              icon: Icon(active ? Icons.timer_outlined : Icons.home_outlined),
              selectedIcon: Icon(active ? Icons.timer : Icons.home),
              label: active ? tr('기록 중') : tr('집')),
          NavigationDestination(icon: Icon(Icons.storefront_outlined), selectedIcon: Icon(Icons.storefront), label: tr('상점')),
          NavigationDestination(icon: Icon(Icons.auto_stories_outlined), selectedIcon: Icon(Icons.auto_stories), label: tr('앨범')),
          if (c.state.testMode)
            NavigationDestination(icon: Icon(Icons.science_outlined), selectedIcon: Icon(Icons.science), label: tr('테스트')),
        ],
      ),
      ]),
    );
    if (!showTutorial) return scaffold;
    return Stack(children: [
      scaffold,
      Positioned.fill(
        child: Material(
          type: MaterialType.transparency,
          child: TutorialOverlay(
            steps: tutorialSteps(c.state.petName ?? ''),
            speaker: (c.state.petName ?? '').trim().isEmpty ? tr('새싹이') : c.state.petName!.trim(),
            speakerAsset: c.state.species == null ? null : petStageAsset(c.state.species!, c.stage),
            delay: c.state.entered ? Duration.zero : const Duration(milliseconds: 4200),
            navCount: c.state.testMode ? 4 : 3,
            onDone: () => c.setTutorialDone(true),
          ),
        ),
      ),
    ]);
  }
}


/// 기록 중에 다른 탭에 있으면 내비게이션 위에 뜨는 작은 막대. 누르면 기록 화면으로.
class ActiveBar extends StatefulWidget {
  const ActiveBar({super.key, required this.controller, required this.onTap});
  final AppController controller;
  final VoidCallback onTap;

  @override
  State<ActiveBar> createState() => _ActiveBarState();
}

class _ActiveBarState extends State<ActiveBar> {
  Timer? _t;

  @override
  void initState() {
    super.initState();
    _t = Timer.periodic(const Duration(seconds: 1), (_) {
      // 다른 탭에 둔 채 잊은 기록: '50:00:00' 대신 기록 화면으로 가서 얼마나 했는지 묻는다.
      if (widget.controller.activeForgotten && ModalRoute.of(context)?.isCurrent != false) return widget.onTap();
      setState(() {});
    });
  }

  @override
  void dispose() {
    _t?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    final a = c.state.active;
    if (a == null) return const SizedBox.shrink();
    final e = c.activeForgotten ? Duration.zero : c.activeElapsed;
    String two(int n) => n.toString().padLeft(2, '0');
    final title = c.taskById(a.taskId)?.title ?? tr('기록');
    return Material(
      color: const Color(0xFFFFD24A),
      child: InkWell(
        key: const Key('activeBar'),
        onTap: widget.onTap,
        child: Container(
          decoration: const BoxDecoration(border: Border(top: BorderSide(color: Color(0xFF2B2233), width: 2))),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          child: Row(children: [
            const Icon(Icons.fiber_manual_record, color: Color(0xFFE5484D), size: 14),
            const SizedBox(width: 8),
            Expanded(
              child: Text(c.onBreak ? tr('{p0} 쉬는 중', {'p0': title}) : tr('{p0} 기록 중', {'p0': title}), maxLines: 1, overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF2B2233))),
            ),
            Text('${two(e.inHours)}:${two(e.inMinutes % 60)}:${two(e.inSeconds % 60)}',
                style: const TextStyle(fontFeatures: [FontFeature.tabularFigures()], color: Color(0xFF2B2233))),
            const SizedBox(width: 6),
            const Icon(Icons.chevron_right, color: Color(0xFF2B2233)),
          ]),
        ),
      ),
    );
  }
}
