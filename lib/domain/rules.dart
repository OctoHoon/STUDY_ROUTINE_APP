/// 보상·경제 규칙. 수치는 기획서의 초기값이며 시제품에서 조정한다.
class Rules {
  /// 이보다 짧은 기록은 보상하지 않는다.
  static const int minCreditedMinutes = 5;

  /// 하루에 보상으로 인정하는 최대 분.
  static const int dailyCapMinutes = 600;

  /// 할 일의 목표 시간을 처음 넘길 때 주는 보너스 비율.
  static const double goalBonusRate = 0.2;

  /// 그날 첫 기록 때 주는 출석 씨앗.
  static const int attendanceSeeds = 10;

  /// 7일 연속 출석마다 추가로 주는 씨앗(아래 고비가 아닌 날).
  static const int weeklyStreakSeeds = 50;

  /// 연속 출석 고비와 그날 주는 씨앗. 캐릭터가 크게 축하한다.
  static const Map<int, int> streakMilestones = {3: 20, 7: 50, 14: 80, 30: 150, 50: 200, 100: 500};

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

  /// 한 달에 쓸 수 있는 휴가 일수.
  static const int vacationDaysPerMonth = 2;
}

/// 한 번의 기록에 대한 보상.
class SessionReward {
  const SessionReward({
    required this.creditedMinutes,
    required this.seeds,
    required this.sunshine,
    required this.goalBonusSeeds,
  });

  final int creditedMinutes;
  final int seeds;
  final int sunshine;
  final int goalBonusSeeds;

  static const none =
      SessionReward(creditedMinutes: 0, seeds: 0, sunshine: 0, goalBonusSeeds: 0);
}

/// 기록 한 번의 보상을 계산한다.
///
/// [sessionMinutes] 이번 기록 시간, [creditedTodayBefore] 오늘 이미 인정된 분,
/// [taskCreditedBefore] 이 할 일에서 오늘 이미 인정된 분, [taskTargetMinutes] 목표 시간.
SessionReward computeSessionReward({
  required int sessionMinutes,
  required int creditedTodayBefore,
  required int taskCreditedBefore,
  required int taskTargetMinutes,
}) {
  if (sessionMinutes < Rules.minCreditedMinutes) return SessionReward.none;
  final room = Rules.dailyCapMinutes - creditedTodayBefore;
  if (room <= 0) return SessionReward.none;
  final credited = sessionMinutes < room ? sessionMinutes : room;

  var bonus = 0;
  final after = taskCreditedBefore + credited;
  if (taskTargetMinutes > 0 &&
      taskCreditedBefore < taskTargetMinutes &&
      after >= taskTargetMinutes) {
    bonus = (after * Rules.goalBonusRate).round();
  }
  return SessionReward(
    creditedMinutes: credited,
    seeds: credited + bonus,
    sunshine: credited,
    goalBonusSeeds: bonus,
  );
}
