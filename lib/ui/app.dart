import 'package:flutter/material.dart';

import '../data/app_controller.dart';
import 'screens/day_close_sheet.dart';
import 'screens/dex_screen.dart';
import 'screens/home_screen.dart';
import 'screens/onboarding_screen.dart';
import 'screens/records_screen.dart';
import 'screens/tasks_screen.dart';
import 'screens/test_screen.dart';
import 'screens/timer_screen.dart';
import 'dart:async';

import 'music.dart';
import 'sfx.dart';
import 'widgets/pet_sprite.dart';

/// 앱 이름(12-14 확정). 영문 표기는 Haru Sprout.
const appTitle = '하루새싹';

class HaruApp extends StatelessWidget {
  const HaruApp({super.key, required this.controller});
  final AppController controller;

  @override
  Widget build(BuildContext context) {
    final scheme = ColorScheme.fromSeed(seedColor: const Color(0xFF7BC47F));
    return MaterialApp(
      title: appTitle,
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: scheme,
        scaffoldBackgroundColor: const Color(0xFFFFFAF2),
        useMaterial3: true,
        fontFamily: 'GowunDodum',
      ),
      home: MusicDirector(
        controller: controller,
        child: ListenableBuilder(
        listenable: controller,
        builder: (context, _) {
          SfxPlayer.enabled = controller.state.soundOn;
          if (!controller.state.onboarded) {
            return OnboardingScreen(controller: controller);
          }
          if (controller.state.active != null) {
            return TimerScreen(controller: controller);
          }
          return MainShell(controller: controller);
        },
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

  AppController get c => widget.controller;

  void _update() {
    final st = c.state;
    MusicPlayer.focusOn = st.focusMusicOn;
    MusicPlayer.setEnabled(st.musicOn);
    MusicPlayer.want(!st.onboarded
        ? Bgm.day
        : pickBgm(recording: st.active != null, sleeping: c.petSleepingNow));
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    c.addListener(_update);
    _minute = Timer.periodic(const Duration(minutes: 1), (_) => _update());
    _update();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState s) {
    MusicPlayer.pauseForBackground(s != AppLifecycleState.resumed);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    c.removeListener(_update);
    _minute?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Listener(
        behavior: HitTestBehavior.translucent,
        onPointerDown: (_) => MusicPlayer.unlock(),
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

  @override
  void initState() {
    super.initState();
    // 마감을 잊은 지난 날에 대신 찍어 둔 도장이 있으면 한 번 알려 준다.
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final c = widget.controller;
      final missed = c.autoStamped;
      if (missed.isEmpty || !mounted || c.state.species == null) return;
      c.autoStamped = [];
      await showStampCelebration(context, petStageAsset(c.state.species!, c.stage), missed.last,
          note: missed.length == 1 ? '어제 마감을 깜빡했지? 도장 찍어 뒀어!' : '마감을 깜빡한 ${missed.length}일에 도장 찍어 뒀어!');
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    final pages = [
      HomeScreen(controller: c, onGoTasks: () => setState(() => _index = 1)),
      TasksScreen(controller: c),
      RecordsScreen(controller: c),
      DexScreen(controller: c),
      if (c.state.testMode) TestScreen(controller: c),
    ];
    if (_index >= pages.length) _index = 0;
    return Scaffold(
      body: SafeArea(child: pages[_index]),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (i) {
          SfxPlayer.play(Sfx.tap);
          setState(() => _index = i);
        },
        destinations: [
          NavigationDestination(icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home), label: '집'),
          NavigationDestination(icon: Icon(Icons.checklist_outlined), selectedIcon: Icon(Icons.checklist), label: '할 일'),
          NavigationDestination(icon: Icon(Icons.calendar_month_outlined), selectedIcon: Icon(Icons.calendar_month), label: '기록'),
          NavigationDestination(icon: Icon(Icons.auto_stories_outlined), selectedIcon: Icon(Icons.auto_stories), label: '도감'),
          if (c.state.testMode)
            NavigationDestination(icon: Icon(Icons.science_outlined), selectedIcon: Icon(Icons.science), label: '테스트'),
        ],
      ),
    );
  }
}
