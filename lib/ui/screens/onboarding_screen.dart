import '../../l10n/tr.dart';
import 'package:flutter/material.dart';

import '../../data/app_controller.dart';
import '../../domain/rules.dart';
import '../../domain/species.dart';
import '../../domain/house.dart';
import '../../domain/wall.dart';
import '../keep_words.dart';
import '../widgets/currency.dart';
import '../widgets/house_stage.dart';
import '../widgets/pet_sprite.dart';
import 'settings_sheet.dart' show pickAndRestoreBackup;

/// 첫 실행: 목표를 적고 알을 고른다.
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

  @override
  void dispose() {
    _goal.dispose();
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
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
                border: OutlineInputBorder(),
              ),
              textInputAction: TextInputAction.next,
              buildCounter: _counterNearLimit,
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: 8),
            // 막막하면 눌러서 채운다. 목표가 비어 있으면 시작할 수 없어서(12-29).
            SizedBox(
              height: 38,
              child: ListView(scrollDirection: Axis.horizontal, children: [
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
              key: const Key('startButton'),
              onPressed: canStart
                  ? () async {
                      await widget.controller.onboard(
                        goal: _goal.text,
                        species: _species,
                        petName: _name.text,
                      );
                    }
                  : null,
              child: Padding(
                padding: EdgeInsets.all(12),
                child: Text(tr('시작하기')),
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

/// 글자 수는 한도에 가까워졌을 때만 보여 준다(처음부터 '0/20'이 보이면 시험지 같다).
Widget? _counterNearLimit(BuildContext context, {required int currentLength, required int? maxLength, required bool isFocused}) =>
    maxLength == null || currentLength < maxLength * 0.7 ? null : Text('$currentLength/$maxLength', style: Theme.of(context).textTheme.bodySmall);
