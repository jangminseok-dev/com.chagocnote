/// 교육 프로그램(⑰-3b)의 화면 규칙 — 고친 칸 얹기·날짜 글·줄 글.
library;

import '../../../l10n/app_strings.dart';
import '../api/program_models.dart';
import 'record_rules.dart';

/// 바꾼 칸. null 은 그대로 두고, 글의 `''` 는 지운다.
class ProgramPatch {
  const ProgramPatch({
    this.name,
    this.goal,
    this.background,
    this.startedOn,
    this.baseline,
    this.ended,
    this.endNote,
  });

  final String? name;
  final String? goal;
  final String? background;
  final DateTime? startedOn;
  final List<({int optionId, int level})>? baseline;
  final bool? ended;
  final String? endNote;

  bool get isEmpty =>
      name == null &&
      goal == null &&
      background == null &&
      startedOn == null &&
      baseline == null &&
      ended == null &&
      endNote == null;
}

/// [base] 의 값 위에 [patch] 의 null 아닌 칸을 얹어 통째로 보낼 요청을 만든다.
ProgramUpdate programUpdateOf(TrainingProgram base, ProgramPatch patch) {
  final ended = patch.ended ?? base.endedOn != null;
  return ProgramUpdate(
    version: base.version,
    name: patch.name != null ? noteOrNull(patch.name!) : base.name,
    goal: patch.goal != null ? noteOrNull(patch.goal!) : base.goal,
    background: patch.background != null
        ? noteOrNull(patch.background!)
        : base.background,
    startedOn: patch.startedOn ?? base.startedOn,
    baseline:
        patch.baseline ??
        [for (final r in base.baseline) (optionId: r.optionId, level: r.level)],
    ended: ended,
    endNote: ended ? noteOrNull(patch.endNote ?? base.endNote ?? '') : null,
  );
}

/// 숫자 여덟 자리(`.`·`-`·`/`·빈칸은 무시). 없는 날·[today] 뒤는 null.
DateTime? parseStartedOn(String raw, DateTime today) {
  final digits = raw.replaceAll(RegExp(r'[.\-/\s]'), '');
  if (!RegExp(r'^\d{8}$').hasMatch(digits)) return null;
  final y = int.parse(digits.substring(0, 4));
  final m = int.parse(digits.substring(4, 6));
  final d = int.parse(digits.substring(6, 8));
  final date = DateTime(y, m, d);
  if (date.year != y || date.month != m || date.day != d) return null;
  if (date.isAfter(DateTime(today.year, today.month, today.day))) return null;
  return date;
}

/// `2026.12.01`.
String startedOnText(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}.${d.month.toString().padLeft(2, '0')}.${d.day.toString().padLeft(2, '0')}';

/// 목록 줄의 제목 옆에 회색으로 놓는 회차(`4회차`). 회차가 없으면 null — 제목만 보인다.
String? programSessionNote(ProgramSummary p) =>
    p.sessionCount == 0 ? null : AppStrings.trainingSession(p.sessionCount);

/// 처음과 지금의 수를 말로(`처음 5, 지금 3`). 지금이 없으면 처음만. 이름은 따로 그린다.
String progressText(ProgramProgress p) => AppStrings.programProgressLine(p.first, p.now);

/// 회차 줄의 아랫줄들 — 한 교육(쉼표로 잇는다)이 한 줄, 긴장 정도와 멈춤(쉼표로 잇는다)이 한 줄. 없는 줄은 빠진다.
List<String> sessionMeta(
  ProgramSession s, {
  required String tensionLabel,
  required String stoppedLabel,
}) => [
  if (s.activities.isNotEmpty) s.activities.join(', '),
  if (s.tension != null || s.stopped)
    [
      if (s.tension != null) '$tensionLabel ${s.tension}',
      if (s.stopped) stoppedLabel,
    ].join(', '),
];

/// 수가 없는 상황 줄을 뺀다.
List<({int optionId, int level})> levelRows(
  List<({int optionId, int? level})> rows,
) => [
  for (final r in rows)
    if (r.level != null) (optionId: r.optionId, level: r.level!),
];
