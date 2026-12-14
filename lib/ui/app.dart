import 'package:flutter/material.dart';

import '../data/app_controller.dart';
import 'screens/home_screen.dart';
import 'screens/onboarding_screen.dart';
import 'screens/records_screen.dart';
import 'screens/tasks_screen.dart';
import 'screens/test_screen.dart';
import 'screens/timer_screen.dart';

/// 앱 이름은 임시다. 확정되면 여기와 스토어 설정만 바꾼다.
const appTitle = 'Haru Sprout';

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
  Widget build(BuildContext context) {
    final c = widget.controller;
    final pages = [
      HomeScreen(controller: c, onGoTasks: () => setState(() => _index = 1)),
      TasksScreen(controller: c),
      RecordsScreen(controller: c),
      if (c.state.testMode) TestScreen(controller: c),
    ];
    if (_index >= pages.length) _index = 0;
    return Scaffold(
      body: SafeArea(child: pages[_index]),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (i) => setState(() => _index = i),
        destinations: [
          NavigationDestination(icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home), label: '집'),
          NavigationDestination(icon: Icon(Icons.checklist_outlined), selectedIcon: Icon(Icons.checklist), label: '할 일'),
          NavigationDestination(icon: Icon(Icons.calendar_month_outlined), selectedIcon: Icon(Icons.calendar_month), label: '기록'),
          if (c.state.testMode)
            NavigationDestination(icon: Icon(Icons.science_outlined), selectedIcon: Icon(Icons.science), label: '테스트'),
        ],
      ),
    );
  }
}
