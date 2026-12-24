import '../l10n/tr.dart';
/// 보상·경제 규칙. 수치는 기획서의 초기값이며 시제품에서 조정한다.
class Rules {
  /// 이보다 짧은 기록은 보상하지 않는다. '다 했어요' 보너스도 그 할 일을 이만큼은 기록해야 준다(12-24 사용자).
  static const int minCreditedMinutes = 5;

  /// 하루에 보상으로 인정하는 최대 분.
  static const int dailyCapMinutes = 600;

  /// 할 일의 목표 시간을 처음 넘길 때 주는 보너스 비율.
  static const double goalBonusRate = 0.2;

  /// 뽀모도로: 집중 25분, 쉬기 5분.
  static const int pomoFocusMinutes = 25;
  static const int pomoBreakMinutes = 5;

  /// 글자 수 한도(가장 작은 아이폰 폭 375에서 잘리지 않게 잰 값).
  /// 영어 등 로마자는 한글보다 폭이 반쯤이라 더 길게 받는다(12-22, 영어 'Pass my exam this year'가 잘림).
  static int get maxGoalChars => appLang == AppLang.ko ? 20 : 32;
  static int get maxPetNameChars => appLang == AppLang.ko ? 8 : 12;
  static int get maxTaskTitleChars => appLang == AppLang.ko ? 12 : 18;

  /// 할 일 목표를 채우면 주는 보너스(씨앗·햇살 같음). 목표 길이의 절반, 10~30.
  /// 12-17: 고정 30이면 아주 작은 목표 여러 개가 유리해서 목표 크기에 맞춤(Claude 제안, 사용자 승인).
  static int goalBonusFor(int targetMinutes) =>
      targetMinutes < goalFlatMinTarget ? 0 : (targetMinutes / 2).round().clamp(10, 30);

  /// 보너스를 받으려면 할 일 목표가 이 분 이상이어야 한다(아주 짧은 목표로 쪼개기 방지).
  static const int goalFlatMinTarget = 20;

  /// 오늘 할 일 목표를 모두 채운 날 한 번 주는 '완벽한 하루' 보너스(오늘 목표 합에 맞춤).
  static int perfectDaySeedsFor(int goalMinutes) => goalMinutes.clamp(20, 100);
  static int perfectDaySunshineFor(int goalMinutes) => (goalMinutes / 2).round().clamp(10, 60);

  /// 장기 알이 어른까지 가는 길을 12로 나눠, 한 칸 지날 때마다 주는 씨앗.
  static const int longStepSeeds = 200;

  /// 그날 첫 기록 때 주는 출석 씨앗.
  static const int attendanceSeeds = 10;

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

  static const none =
      SessionReward(creditedMinutes: 0, seeds: 0, sunshine: 0, goalBonusSeeds: 0);
}

/// 기록 한 번의 보상을 계산한다.
///
/// [sessionMinutes] 이번 기록 시간, [creditedTodayBefore] 오늘 이미 인정된 분,
/// [taskCreditedBefore] 이 할 일에서 오늘 이미 인정된 분, [taskTargetMinutes] 목표 시간,
/// [goalBonusPaid] 오늘 이 할 일의 목표 보너스를 이미 받았는지(하루 한 번),
/// [doneEarly] 기록 없이 '다 했어요'를 먼저 누른 할 일인지(최소 분을 채우면 그때 보너스를 준다).
SessionReward computeSessionReward({
  required int sessionMinutes,
  required int creditedTodayBefore,
  required int taskCreditedBefore,
  required int taskTargetMinutes,
  bool goalBonusPaid = false,
  bool doneEarly = false,
}) {
  if (sessionMinutes < Rules.minCreditedMinutes) return SessionReward.none;
  final room = Rules.dailyCapMinutes - creditedTodayBefore;
  if (room <= 0) return SessionReward.none;
  final credited = sessionMinutes < room ? sessionMinutes : room;

  var bonus = 0, bonusSun = 0;
  final after = taskCreditedBefore + credited;
  final reached = taskCreditedBefore < taskTargetMinutes && after >= taskTargetMinutes;
  if (taskTargetMinutes > 0 && !goalBonusPaid && (doneEarly || reached)) {
    bonus = (after * Rules.goalBonusRate).round();
    final flat = Rules.goalBonusFor(taskTargetMinutes);
    bonus += flat;
    bonusSun = flat;
  }
  return SessionReward(
    creditedMinutes: credited,
    seeds: credited + bonus,
    sunshine: credited + bonusSun,
    goalBonusSeeds: bonus,
    goalBonusSunshine: bonusSun,
  );
}
