import 'dart:math' as math;

import '../l10n/tr.dart';
/// 보상·경제 규칙. 수치는 기획서의 초기값이며 시제품에서 조정한다.
class Rules {
  /// 이보다 짧은 기록은 보상하지 않는다. '다 했어요' 보너스도 그 할 일을 이만큼은 기록해야 준다(12-24 사용자).
  static const int minCreditedMinutes = 5;

  /// 하루에 보상으로 인정하는 최대 분.
  static const int dailyCapMinutes = 600;

  /// 할 일 목표를 채우면 기록한 시간의 이만큼을 씨앗·햇살로 더 준다. '다 했어요'로 일찍 끝내도 똑같다(12-24 사용자).
  /// 12-24 사용자: 할 일마다 붙던 고정 보너스는 할 일을 여러 개 등록할수록 유리해서 없앴다.
  static const double goalBonusRate = 0.2;

  /// 하루에 [minutes]분 기록했을 때 쌓이는 햇살. 1시간까지는 1분에 1, 3시간까지는 절반, 그 뒤로는 4분의 1.
  /// 짧게 매일 하는 사람과 오래 하는 사람의 펫이 너무 다르게 자라지 않게(12-24 사용자). 씨앗은 줄지 않는다.
  static int sunshineForDay(int minutes) =>
      (minutes.clamp(0, 60) + (minutes - 60).clamp(0, 120) / 2 + math.max(0, minutes - 180) / 4).round();

  /// 목표 보너스 햇살: 씨앗 보너스를 그날 햇살이 쌓인 비율만큼 줄인다.
  static int bonusSunshineFor(int bonusSeeds, int dayMinutes) =>
      dayMinutes <= 0 ? 0 : (bonusSeeds * sunshineForDay(dayMinutes) / dayMinutes).round();

  /// 뽀모도로: 집중 25분, 쉬기 5분.
  static const int pomoFocusMinutes = 25;
  static const int pomoBreakMinutes = 5;

  /// 글자 수 한도(가장 작은 아이폰 폭 375에서 잘리지 않게 잰 값).
  /// 영어 등 로마자는 한글보다 폭이 반쯤이라 더 길게 받는다(12-22, 영어 'Pass my exam this year'가 잘림).
  static int get maxGoalChars => appLang == AppLang.ko ? 20 : 32;
  static int get maxPetNameChars => appLang == AppLang.ko ? 8 : 12;
  static int get maxTaskTitleChars => appLang == AppLang.ko ? 12 : 18;

  /// 이 할 일에서 오늘 받을 수 있는 목표 보너스(씨앗·햇살 같음). 목표 시간까지만 센다.
  static int goalBonusFor({required int creditedMinutes, required int targetMinutes, bool doneEarly = false}) {
    if (targetMinutes <= 0) return 0;
    if (creditedMinutes >= targetMinutes) return (targetMinutes * goalBonusRate).round();
    if (!doneEarly || creditedMinutes < minCreditedMinutes) return 0;
    return (creditedMinutes * goalBonusRate).round();
  }

  /// 오늘 할 일 목표를 모두 채운 날 하루 마감 때 한 번 주는 '완벽한 하루' 보너스(오늘 목표 합에 맞춤).
  /// '다 했어요'로 일찍 끝낸 할 일도 달성으로 친다(12-24 사용자).
  static int perfectDaySeedsFor(int goalMinutes) => goalMinutes.clamp(20, 100);
  static int perfectDaySunshineFor(int goalMinutes) => (goalMinutes / 2).round().clamp(10, 60);

  /// 장기 알이 어른까지 가는 길을 12로 나눠, 한 칸 지날 때마다 주는 씨앗.
  static const int longStepSeeds = 200;

  /// 그날 첫 기록 때 주는 출석 씨앗.
  static const int attendanceSeeds = 10;

  /// 출석 도장과 함께 주는 햇살. 하루 기록이 짧아도 꾸준히 오면 펫이 잘 자라게(12-24 사용자).
  static const int attendanceSunshine = 60;

  /// 7일 연속 출석마다 추가로 주는 씨앗(아래 고비가 아닌 날).
  static const int weeklyStreakSeeds = 50;

  /// 연속 출석 고비와 그날 주는 씨앗. 캐릭터가 크게 축하한다.
  static const Map<int, int> streakMilestones = {3: 20, 7: 50, 14: 80, 30: 150, 50: 200, 100: 500, 200: 700, 365: 1000};

  /// 연속 [streak]일째 도장을 찍을 때 더 주는 씨앗.
  static int streakBonusFor(int streak) {
    final m = streakMilestones[streak];
    if (m != null) return m;
    return streak > 0 && streak % 7 == 0 ? weeklyStreakSeeds : 0;
  }

  /// 3일 이상 쉬었다가 돌아오면 주는 복귀 선물.
  static const int welcomeBackSeeds = 30;
  static const int welcomeBackAfterDays = 3;

  /// 한 번 기록이 이 시간을 넘으면 계속 하고 있는지 확인한다.
  static const int sessionCheckMinutes = 180;

  /// 켠 지 이만큼(시간) 지났으면 '계속 하는 중'은 묻지 않는다(잊고 있던 기록).
  static const int forgottenAfterHours = 12;

}

/// 한 번의 기록에 대한 보상.
class SessionReward {
  const SessionReward({
    required this.creditedMinutes,
    required this.seeds,
    required this.sunshine,
    required this.goalBonusSeeds,
    this.goalBonusSunshine = 0,
  });

  final int creditedMinutes;
  final int seeds;
  final int sunshine;
  final int goalBonusSeeds;
  final int goalBonusSunshine;

  /// 오늘 오래 해서 햇살이 기록한 분보다 덜 쌓였나.
  bool get sunshineSlowed => sunshine - goalBonusSunshine < creditedMinutes;

  static const none =
      SessionReward(creditedMinutes: 0, seeds: 0, sunshine: 0, goalBonusSeeds: 0);
}

/// 기록 한 번의 보상을 계산한다.
///
/// [sessionMinutes] 이번 기록 시간, [creditedTodayBefore] 오늘 이미 인정된 분,
/// [taskCreditedBefore] 이 할 일에서 오늘 이미 인정된 분, [taskTargetMinutes] 목표 시간,
/// [goalBonusPaid] 오늘 이 할 일에서 이미 받은 목표 보너스(모자란 만큼만 더 준다),
/// [doneEarly] '다 했어요'로 일찍 끝낸 할 일인지.
SessionReward computeSessionReward({
  required int sessionMinutes,
  required int creditedTodayBefore,
  required int taskCreditedBefore,
  required int taskTargetMinutes,
  int goalBonusPaid = 0,
  bool doneEarly = false,
}) {
  if (sessionMinutes < Rules.minCreditedMinutes) return SessionReward.none;
  final room = Rules.dailyCapMinutes - creditedTodayBefore;
  if (room <= 0) return SessionReward.none;
  final credited = sessionMinutes < room ? sessionMinutes : room;

  final earned = Rules.goalBonusFor(
      creditedMinutes: taskCreditedBefore + credited, targetMinutes: taskTargetMinutes, doneEarly: doneEarly);
  final bonus = earned > goalBonusPaid ? earned - goalBonusPaid : 0;
  final dayMinutes = creditedTodayBefore + credited;
  final recordSun = Rules.sunshineForDay(dayMinutes) - Rules.sunshineForDay(creditedTodayBefore);
  final bonusSun = Rules.bonusSunshineFor(bonus, dayMinutes);
  return SessionReward(
    creditedMinutes: credited,
    seeds: credited + bonus,
    sunshine: recordSun + bonusSun,
    goalBonusSeeds: bonus,
    goalBonusSunshine: bonusSun,
  );
}
