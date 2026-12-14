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
      home: ListenableBuilder(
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
    );
  }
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
