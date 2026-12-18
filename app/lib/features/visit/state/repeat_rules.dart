import '../../../l10n/app_strings.dart';
import '../../../core/time/time_labels.dart';
import '../api/visit_models.dart';

/// 반복 예약(⑭)의 회차 규칙과 문구 — 순수 함수. 회차와 걸린 것의 판정은 서버가 하고, 여기서는
/// 사용자가 뺀 회차와 서버가 막은 회차를 합쳐 세고 글을 만든다.

const minRepeatInterval = 1;
const maxRepeatInterval = 12;
const minRepeatCount = 2;
const maxRepeatCount = 12;

/// ⑭-2 의 횟수 기본값. 남은 횟수권으로 바꾸는 것은 ⑭-4 다.
const defaultRepeatCount = 6;

/// 남는 회차는 둘 이상이다 — 하나만 잡으려면 반복을 끈다.
const minKeptOccurrences = 2;

/// 서버가 막은 회차 — 그 아이에게 그 시각 예약이 이미 있어 등록하면 409 다.
Set<int> blockedIndexes(RepeatPreview preview) => {
  for (final o in preview.occurrences)
    if (o.taken) o.index,
};

/// 등록에 실을 뺀 회차 — 사용자가 뺀 것과 막힌 것. 목록에 없는 번호(1년 밖)는 넣지 않는다.
Set<int> effectiveSkip(RepeatPreview preview, Set<int> skip) {
  final listed = {for (final o in preview.occurrences) o.index};
  return {...skip.where(listed.contains), ...blockedIndexes(preview)};
}

/// 잡힐 회차의 수.
int keptCount(RepeatPreview preview, Set<int> skip) =>
    preview.occurrences.length - effectiveSkip(preview, skip).length;

/// 이 회차를 뺄 수 있는가 — 막힌 회차가 아니고, 빼도 둘 이상 남을 때.
bool canSkip(RepeatPreview preview, Set<int> skip, int index) {
  final all = effectiveSkip(preview, skip);
  if (all.contains(index)) return false;
  return preview.occurrences.length - all.length - 1 >= minKeptOccurrences;
}

/// 회차의 날짜와 시각 — `10월 2일 금 14:00`. 올해가 아니면 앞에 연도를 붙인다(1년 뒤의 같은 달과 헷갈리지 않게).
String slotLabel(DateTime wall, DateTime today) {
  final day = '${dayLabel(wall)} ${hhmm(wall)}';
  return wall.year == today.year ? day : AppStrings.withYear(wall.year, day);
}

/// 예약 등록의 `반복` 줄 오른쪽 — `안 함` / `4주마다, 6번`.
String repeatLineValue(RepeatPlan? plan) =>
    plan == null ? AppStrings.repeatOff : AppStrings.repeatValue(plan.intervalWeeks, plan.count);

/// 간격 기본값이 어디서 왔는지 한 줄. 주기의 아이 이름을 모르면 지어내지 않고 줄이 없다.
String? repeatBasisLine(RepeatDefaults defaults, String? petName) => switch (defaults.source) {
  RepeatSource.shop => AppStrings.repeatBasisShop,
  RepeatSource.cycle when petName == null => null,
  RepeatSource.cycle
      when defaults.cycleWeeks != null && defaults.cycleWeeks! > maxRepeatInterval =>
    AppStrings.repeatBasisCycleClipped(petName!, defaults.cycleWeeks!, maxRepeatInterval),
  RepeatSource.cycle => AppStrings.repeatBasisCycle(petName!, defaults.cycleWeeks ?? defaults.intervalWeeks),
};

/// 걸린 회차의 까닭.
String conflictReasonLabel(String reason) => switch (reason) {
  'taken' => AppStrings.seriesConflictTaken,
  'out_of_range' => AppStrings.seriesConflictOutOfRange,
  'crosses_midnight' => AppStrings.seriesConflictMidnight,
  _ => AppStrings.seriesConflictOther,
};

/// 걸린 회차 시트의 단추 — 하나면 `그 회차만 빼고 옮기기`.
String skipConflictsLabel(int count) =>
    count == 1 ? AppStrings.seriesSkipOne : AppStrings.seriesSkipMany(count);

/// 방문 상세의 묶음 줄 — `4주마다, 6번 중 3번째`.
String seriesLine(SeriesBrief series) =>
    AppStrings.seriesLine(series.intervalWeeks, series.position, series.total);
