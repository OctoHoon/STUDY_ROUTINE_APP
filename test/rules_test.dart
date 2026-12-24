import 'package:flutter_test/flutter_test.dart';
import 'package:haru_sprout/domain/branch.dart';
import 'package:haru_sprout/domain/models.dart';
import 'package:haru_sprout/domain/mood.dart';
import 'package:haru_sprout/domain/rules.dart';
import 'package:haru_sprout/domain/species.dart';

void main() {
  group('computeSessionReward', () {
    test('5분 미만은 보상하지 않는다', () {
      final r = computeSessionReward(
          sessionMinutes: 4, creditedTodayBefore: 0, taskCreditedBefore: 0, taskTargetMinutes: 30);
      expect(r.seeds, 0);
      expect(r.sunshine, 0);
    });

    test('기록한 분만큼 씨앗과 햇살을 준다', () {
      final r = computeSessionReward(
          sessionMinutes: 25, creditedTodayBefore: 0, taskCreditedBefore: 0, taskTargetMinutes: 60);
      expect(r.creditedMinutes, 25);
      expect(r.seeds, 25);
      expect(r.sunshine, 25);
      expect(r.goalBonusSeeds, 0);
    });

    test('목표 시간을 처음 넘길 때 20% 보너스(목표 시간 기준)', () {
      final r = computeSessionReward(
          sessionMinutes: 40, creditedTodayBefore: 50, taskCreditedBefore: 50, taskTargetMinutes: 90);
      expect(r.goalBonusSeeds, 18); // 90 * 0.2
      expect(r.goalBonusSunshine, 15); // 하루 90분의 햇살 75: 18 * 75 / 90
      expect(r.seeds, 58);
      expect(r.sunshine, 40); // 10 + 30분의 절반 15 + 보너스 15
    });

    test('햇살은 1시간 뒤로 절반, 3시간 뒤로 4분의 1. 씨앗은 그대로', () {
      expect([for (final m in [0, 40, 60, 120, 180, 480]) Rules.sunshineForDay(m)], [0, 40, 60, 90, 120, 195]);
      final r = computeSessionReward(
          sessionMinutes: 300, creditedTodayBefore: 180, taskCreditedBefore: 0, taskTargetMinutes: 0);
      expect((r.seeds, r.sunshine, r.sunshineSlowed), (300, 75, true));
    });

    test('짧은 목표도 20%', () {
      final r = computeSessionReward(
          sessionMinutes: 10, creditedTodayBefore: 0, taskCreditedBefore: 0, taskTargetMinutes: 10);
      expect(r.goalBonusSeeds, 2);
      expect(r.goalBonusSunshine, 2);
    });

    test('보너스를 이미 받은 할 일은 또 주지 않는다', () {
      final r = computeSessionReward(
          sessionMinutes: 30, creditedTodayBefore: 100, taskCreditedBefore: 100, taskTargetMinutes: 90, goalBonusPaid: 18);
      expect(r.goalBonusSeeds, 0);
    });

    test('하루 10시간 상한을 넘는 부분은 인정하지 않는다', () {
      final r = computeSessionReward(
          sessionMinutes: 120, creditedTodayBefore: 560, taskCreditedBefore: 0, taskTargetMinutes: 0);
      expect(r.creditedMinutes, 40);
      final none = computeSessionReward(
          sessionMinutes: 60, creditedTodayBefore: 600, taskCreditedBefore: 0, taskTargetMinutes: 0);
      expect(none.seeds, 0);
    });
  });

  group('Species', () {
    test('종별 배율로 진화 기준이 달라진다', () {
      expect(Species.rabbit.thresholds, [60, 600, 3000, 7500]);
      expect(Species.shihtzu.thresholds, [90, 900, 4500, 11250]);
      expect(Species.octopus.thresholds, [120, 1200, 6000, 15000]);
      // 화려한 아이일수록 오래 걸리고 알도 비싸다.
      expect(Species.witch.thresholds.last, greaterThan(Species.penguin.thresholds.last * 4));
      expect(Species.witch.eggPrice, greaterThan(Species.penguin.eggPrice));
    });

    test('단계와 진행률', () {
      expect(Species.rabbit.stageFor(0), 0);
      expect(Species.rabbit.stageFor(60), 1);
      expect(Species.rabbit.stageFor(3000), 3);
      expect(Species.rabbit.stageFor(7500), 4);
      expect(Species.rabbit.progressFor(30), closeTo(0.5, 1e-9));
      expect(Species.rabbit.progressFor(20000), 1);
      expect(Species.octopus.stageFor(110), 0);
      expect(Species.cat.names.length, 5);
    });

    test('예전 저장본의 슬라임은 문어로 읽는다', () {
      expect(Species.fromName('slime'), Species.octopus);
      expect(Species.fromName('octopus'), Species.octopus);
      expect(Species.octopus.label, '문어');
    });
  });

  group('Mood', () {
    test('기록이 있으면 기쁘고, 오래 쉬어도 벌칙 없이 시무룩할 뿐이다', () {
      expect(computeMood(todayMinutes: 10, daysSinceLastRecord: 5, isVacationToday: false, gaveFeedbackToday: false), Mood.happy);
      expect(computeMood(todayMinutes: 0, daysSinceLastRecord: 2, isVacationToday: false, gaveFeedbackToday: false), Mood.missedYou);
      expect(computeMood(todayMinutes: 0, daysSinceLastRecord: 4, isVacationToday: false, gaveFeedbackToday: false), Mood.sulky);
      expect(computeMood(todayMinutes: 0, daysSinceLastRecord: 4, isVacationToday: true, gaveFeedbackToday: false), Mood.resting);
      expect(computeMood(todayMinutes: 0, daysSinceLastRecord: 1, isVacationToday: false, gaveFeedbackToday: true), Mood.comforted);
    });

    test('포만감은 2시간에 가득 찬다', () {
      expect(fullnessFor(60), 50);
      expect(fullnessFor(500), 100);
    });
  });

  test('갈래는 가장 많이 기록한 분류로 정해진다', () {
    expect(decideBranch({TaskCategory.study: 100, TaskCategory.exercise: 300}), TaskCategory.exercise);
    expect(decideBranch({}), TaskCategory.study);
  });
}
