import 'dart:math' as math;

import '../../l10n/tr.dart';
import 'package:flutter/material.dart';

import '../../data/app_controller.dart';
import '../../domain/models.dart';
import '../../domain/rules.dart';
import '../../domain/species.dart';
import '../../domain/house.dart';
import '../../domain/wall.dart';
import '../keep_words.dart';
import '../widgets/currency.dart';
import '../widgets/day_clock.dart' show categoryColors;
import '../widgets/house_stage.dart';
import '../widgets/pet_sprite.dart';
import 'settings_sheet.dart' show pickAndRestoreBackup;
import 'tasks_screen.dart';

/// 첫 실행: 목표를 적고(첫째 쪽), 매일 할 일을 고른다(둘째 쪽).
class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key, required this.controller});
  final AppController controller;

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final _goal = TextEditingController();
  final _name = TextEditingController();
  final _previewHouse = starterHouse();
  final Species _species = Species.sprout;

  /// 둘째 쪽(할 일 고르기)인지.
  bool _pickingTasks = false;

  /// 고른 예시 번호 → 하루 목표(분).
  final _picked = <int, int>{};

  @override
  void dispose() {
    _goal.dispose();
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => PopScope(
        canPop: !_pickingTasks,
        onPopInvokedWithResult: (did, _) {
          if (!did) setState(() => _pickingTasks = false);
        },
        child: _pickingTasks ? _taskPage(context) : _goalPage(context),
      );

  /// 막막하지 않게 분류마다 흔한 할 일을 보여 준다. 시간은 고른 뒤 바꿀 수 있다.
  List<(String, TaskCategory, int)> get _ideas => [
        (tr('공부하기'), TaskCategory.study, 60),
        (tr('책 읽기'), TaskCategory.study, 30),
        (tr('운동하기'), TaskCategory.exercise, 30),
        (tr('스트레칭'), TaskCategory.exercise, 10),
        (tr('악기 연습'), TaskCategory.hobby, 30),
        (tr('방 정리'), TaskCategory.life, 10),
        (tr('일기 쓰기'), TaskCategory.life, 10),
      ];

  Future<void> _start() => widget.controller.onboard(
        goal: _goal.text,
        species: _species,
        petName: _name.text,
        firstTasks: [
          for (final (i, (title, cat, _)) in _ideas.indexed)
            if (_picked[i] case final m?) (title, cat, m),
        ],
      );

  /// 한 시간까지는 10분씩, 그 위로는 30분씩.
  static int _less(int m) => m <= 60 ? m - 10 : m - 30;
  static int _more(int m) => m < 60 ? m + 10 : m + 30;

  Widget _taskPage(BuildContext context) {
    final c = widget.controller;
    return ListenableBuilder(
      listenable: c,
      builder: (context, _) {
        final own = c.state.tasks;
        final total = _picked.values.fold<int>(0, (a, b) => a + b) + own.fold<int>(0, (a, t) => a + t.targetMinutes);
        final any = _picked.isNotEmpty || own.isNotEmpty;
        return Scaffold(
          appBar: AppBar(
            leading: BackButton(key: const Key('onboardBack'), onPressed: () => setState(() => _pickingTasks = false)),
          ),
          body: SafeArea(
            child: Column(children: [
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(24, 16, 24, 12),
                  children: [
                    Text(keepWords(tr('매일 무엇을 해 볼까요?')), style: Theme.of(context).textTheme.headlineSmall),
                    const SizedBox(height: 8),
                    Text(keepWords(tr('한두 개면 충분해요. 나중에 언제든 바꿀 수 있어요.'))),
                    const SizedBox(height: 14),
                    for (final (i, (title, cat, minutes)) in _ideas.indexed)
                      _PickRow(
                        key: Key('taskIdea-$i'),
                        title: title,
                        color: categoryColors[cat]!,
                        minutes: _picked[i],
                        onTap: () => setState(() => _picked.containsKey(i) ? _picked.remove(i) : _picked[i] = minutes),
                        onMinutes: (m) => setState(() => _picked[i] = m),
                      ),
                    for (final t in own)
                      _PickRow(
                        key: Key('ownTask-${t.id}'),
                        title: t.title,
                        color: categoryColors[t.category]!,
                        minutes: t.targetMinutes,
                        onTap: () => c.removeTask(t.id),
                        onMinutes: (m) => c.updateTask(t.id, targetMinutes: m),
                      ),
                    OutlinedButton.icon(
                      key: const Key('ownTaskAdd'),
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        side: const BorderSide(color: inkColor, width: 2),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                      ),
                      onPressed: () => TasksScreen(controller: c).addNew(context),
                      icon: const Icon(Icons.add, size: 18, color: inkColor),
                      label: Text(tr('직접 만들기'), style: const TextStyle(color: inkColor)),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 4, 24, 12),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  if (total > 0)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: Text(tr('하루 목표 {p0}', {'p0': fmtHm(total)}),
                          key: const Key('firstTotal'), textAlign: TextAlign.center, style: const TextStyle(color: Color(0xFF6F6152))),
                    ),
                  FilledButton(
                    key: const Key('startButton'),
                    onPressed: any ? _start : null,
                    child: Padding(padding: const EdgeInsets.all(12), child: Text(tr('시작하기'))),
                  ),
                  if (!any)
                    TextButton(key: const Key('tasksLater'), onPressed: _start, child: Text(tr('나중에 정할게요'))),
                ]),
              ),
            ]),
          ),
        );
      },
    );
  }

  Widget _goalPage(BuildContext context) {
    final canStart = _goal.text.trim().isNotEmpty;
    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(24, 12, 24, 24),
          children: [
            // 앞으로 살 집을 미리 보여 준다. 쓰는 목표가 벽 다짐 액자에, 이름이 문패에 바로 보인다.
            ClipRRect(
              key: const Key('onboardHouse'),
              borderRadius: BorderRadius.circular(14),
              child: DecoratedBox(
                position: DecorationPosition.foreground,
                decoration: BoxDecoration(
                  border: Border.all(color: inkColor, width: 2),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: HouseStage(
                  species: _species,
                  stage: 0,
                  // 키 작은 폰(SE 등)은 집을 낮게 보여 '시작' 단추가 첫 화면에 들어오게(12-22 점검).
                  heightFactor: MediaQuery.sizeOf(context).height < 740 ? 0.55 : 0.8,
                  placements: _previewHouse,
                  rooms: const {startRoomId},
                  wall: const {mottoSlotId: freeMottoId},
                  motto: _goal.text.trim().isEmpty ? tr('나의 목표') : _goal.text.trim(),
                  doorPlate: tr('{p0}네 집', {'p0': _name.text.trim().isEmpty ? _species.defaultPetName : _name.text.trim()}),
                  showPet: false,
                ),
              ),
            ),
            const SizedBox(height: 20),
            Text(keepWords(tr('어떤 목표를 이루고 싶나요?')), style: Theme.of(context).textTheme.headlineSmall),
            const SizedBox(height: 8),
            Text(keepWords(tr('이 문장이 집 벽의 다짐 액자에 걸려요.'))),
            const SizedBox(height: 16),
            TextField(
              key: const Key('goalField'),
              controller: _goal,
              maxLength: Rules.maxGoalChars,
              decoration: InputDecoration(
                hintText: tr('예: 올해 임용고시 합격하기'),
                hintMaxLines: 2,
                border: OutlineInputBorder(),
              ),
              textInputAction: TextInputAction.next,
              buildCounter: _counterNearLimit,
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: 8),
            // 막막하면 눌러서 채운다. 목표가 비어 있으면 시작할 수 없어서(12-29).
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(children: [
                for (final (i, g) in [tr('자격증 합격하기'), tr('매일 운동하기'), tr('책 열두 권 읽기'), tr('규칙적으로 살기')].indexed)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ActionChip(
                      key: Key('goalIdea-$i'),
                      label: Text(g),
                      onPressed: () => setState(() => _goal.text = g),
                    ),
                  ),
              ]),
            ),
            const SizedBox(height: 16),
            Text(tr('첫 친구는 새싹이예요'), style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 12),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Row(children: [
                  const PetSprite(species: Species.sprout, stage: 0, size: 80),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      keepWords(tr('30분 기록하면 싹이 트고\n5시간이면 꽃이 펴요.\n꽃이 피면 새 알을 살 수 있어요.')),
                      key: const Key('sproutIntro'),
                      style: const TextStyle(fontSize: 14, height: 1.45),
                    ),
                  ),
                ]),
              ),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _name,
              onChanged: (_) => setState(() {}),
              maxLength: Rules.maxPetNameChars,
              textInputAction: TextInputAction.done,
              buildCounter: _counterNearLimit,
              decoration: InputDecoration(
                labelText: tr('이름 (선택)'),
                hintText: _species.defaultPetName,
                border: const OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 16),
            FilledButton(
              key: const Key('onboardNext'),
              onPressed: canStart
                  ? () {
                      FocusManager.instance.primaryFocus?.unfocus();
                      setState(() => _pickingTasks = true);
                    }
                  : null,
              child: Padding(
                padding: EdgeInsets.all(12),
                child: Text(tr('다음')),
              ),
            ),
            const SizedBox(height: 4),
            // 새 폰으로 옮긴 사람과, 기기 언어와 다른 말을 쓰는 사람을 위한 작은 단추 둘.
            Wrap(alignment: WrapAlignment.center, children: [
              TextButton.icon(
                key: const Key('onboardRestore'),
                onPressed: () => pickAndRestoreBackup(context, widget.controller),
                icon: const Icon(Icons.restore, size: 18),
                label: Text(tr('백업 불러오기')),
              ),
              TextButton.icon(
                key: const Key('onboardLang'),
                onPressed: () => widget.controller.setLang(appLang == AppLang.ko ? 'en' : 'ko'),
                icon: const Icon(Icons.language, size: 18),
                label: Text(appLang == AppLang.ko ? AppLang.en.label : AppLang.ko.label),
              ),
            ]),
          ],
        ),
      ),
    );
  }
}

/// 첫 할 일 한 줄. 누르면 고르고, 고르면 오른쪽에서 하루 목표를 바꾼다.
class _PickRow extends StatelessWidget {
  const _PickRow({super.key, required this.title, required this.color, required this.minutes, required this.onTap, required this.onMinutes});
  final String title;
  final Color color;

  /// 고르지 않았으면 null.
  final int? minutes;
  final VoidCallback onTap;
  final ValueChanged<int> onMinutes;

  @override
  Widget build(BuildContext context) {
    final m = minutes;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: m == null ? Colors.white : Color.lerp(color, Colors.white, 0.7),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: m == null ? const Color(0xFFE2D6BE) : inkColor, width: 2),
        ),
        clipBehavior: Clip.antiAlias,
        child: Row(children: [
          Expanded(
            child: Semantics(
              button: true,
              selected: m != null,
              child: InkWell(
                onTap: onTap,
                child: Container(
                  constraints: const BoxConstraints(minHeight: 50),
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  child: Row(children: [
                    Icon(m == null ? Icons.circle_outlined : Icons.check_circle, size: 22, color: m == null ? const Color(0xFFB8AA90) : inkColor),
                    const SizedBox(width: 10),
                    Expanded(child: Text(title, style: const TextStyle(fontSize: 16, color: inkColor))),
                  ]),
                ),
              ),
            ),
          ),
          // 체크만 하는 할 일은 시간 단추 대신 그렇게 적는다.
          if (m == 0)
            Padding(
              padding: const EdgeInsets.only(right: 16),
              child: Text(tr('체크만 하기'), style: const TextStyle(fontSize: 14, color: inkColor)),
            ),
          if (m != null && m > 0) ...[
            IconButton(
              tooltip: tr('{p0} 시간 줄이기', {'p0': title}),
              onPressed: m <= 10 ? null : () => onMinutes(math.max(10, _OnboardingScreenState._less(m))),
              icon: const Icon(Icons.remove, size: 20),
            ),
            ConstrainedBox(
              constraints: const BoxConstraints(minWidth: 48),
              child: Text(fmtHm(m), textAlign: TextAlign.center, style: const TextStyle(fontSize: 14, color: inkColor)),
            ),
            IconButton(
              tooltip: tr('{p0} 시간 늘리기', {'p0': title}),
              onPressed: m >= 240 ? null : () => onMinutes(math.min(240, _OnboardingScreenState._more(m))),
              icon: const Icon(Icons.add, size: 20),
            ),
          ],
        ]),
      ),
    );
  }
}

/// 글자 수는 한도에 가까워졌을 때만 보여 준다(처음부터 '0/20'이 보이면 시험지 같다).
Widget? _counterNearLimit(BuildContext context, {required int currentLength, required int? maxLength, required bool isFocused}) =>
    maxLength == null || currentLength < maxLength * 0.7 ? null : Text('$currentLength/$maxLength', style: Theme.of(context).textTheme.bodySmall);
