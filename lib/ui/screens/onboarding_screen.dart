import 'package:flutter/material.dart';

import '../reminder.dart';

import '../../data/app_controller.dart';
import '../../domain/species.dart';
import '../widgets/pet_sprite.dart';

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
  Species _species = Species.rabbit;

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
          padding: const EdgeInsets.all(24),
          children: [
            const SizedBox(height: 12),
            Text('어떤 목표를 이루고 싶나요?', style: Theme.of(context).textTheme.headlineSmall),
            const SizedBox(height: 8),
            const Text('이 문장이 집 벽의 가훈 액자에 걸려요.'),
            const SizedBox(height: 16),
            TextField(
              key: const Key('goalField'),
              controller: _goal,
              maxLength: 40,
              decoration: const InputDecoration(
                hintText: '예: 올해 임용고시 합격하기',
                border: OutlineInputBorder(),
              ),
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: 24),
            Text('함께할 알을 골라 주세요', style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 12),
            Row(
              children: [
                for (final s in Species.starters)
                  Expanded(
                    child: GestureDetector(
                      onTap: () => setState(() => _species = s),
                      child: Card(
                        color: _species == s
                            ? Theme.of(context).colorScheme.primaryContainer
                            : null,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          child: Column(children: [
                            PetSprite(species: s, stage: 0, size: 80),
                            Text(s.label, style: const TextStyle(fontWeight: FontWeight.w700)),
                            Text('키우기 ${s.difficulty}', style: Theme.of(context).textTheme.bodySmall),
                            Text('어른까지 ${s.hoursToAdult}시간',
                                key: Key('adultHours-${s.name}'),
                                textAlign: TextAlign.center,
                                style: Theme.of(context).textTheme.bodySmall?.copyWith(fontSize: 10, color: Colors.black54)),
                          ]),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 4),
            const Text('햇살 1 = 기록 1분이에요. 하루 2시간씩이면 토끼는 약 100일 만에 어른이 돼요.',
                style: TextStyle(fontSize: 12, color: Colors.black54)),
            const SizedBox(height: 16),
            TextField(
              controller: _name,
              maxLength: 10,
              decoration: InputDecoration(
                labelText: '이름 (선택)',
                hintText: _species.label,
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
                      final st = widget.controller.state;
                      Reminder.apply(on: st.reminderOn, minutes: st.reminderMinutes, petName: st.petName ?? '펫');
                    }
                  : null,
              child: const Padding(
                padding: EdgeInsets.all(12),
                child: Text('시작하기'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
