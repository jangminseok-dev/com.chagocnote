/// 교육 기록 설정(⑰-3c)의 순수 규칙 — 서버의 한도를 앱이 먼저 짚어 저장이 422 로 떨어지지 않게 한다.
library;

import '../../../l10n/app_strings.dart';
import '../api/record_models.dart';
import '../api/report_models.dart';
import '../api/training_models.dart';

const settingNameMax = 30;
const fieldUnitMax = 10;

/// 제어 문자·줄·문단 나눔. 서버(visit)는 제어 문자(Cc)만 막는다 — 형식 문자(Cf)는 ZWJ 로 이은 이모지에
/// 들어 있어 막지 않는다.
final _hidden = RegExp(r'[\p{Cc}\p{Zl}\p{Zp}]', unicode: true);

/// 이름 칸의 글을 보낼 값으로 — 앞뒤 공백을 걷고, 비면 null.
String? cleanSettingLabel(String input) {
  final text = input.trim();
  return text.isEmpty ? null : text;
}

/// 이름의 문제. 없으면 null. 글자 수는 보이는 글자(코드 포인트)로 센다.
String? settingLabelProblem(String input) {
  final text = cleanSettingLabel(input);
  if (text == null) return AppStrings.settingNameEmpty;
  if (_hidden.hasMatch(text)) return AppStrings.settingNameOneLine;
  if (text.runes.length > settingNameMax) return AppStrings.settingNameTooLong;
  return null;
}

/// 단위의 문제. 빈 글은 단위 없음이라 문제가 아니다.
String? fieldUnitProblem(String input) =>
    input.trim().runes.length > fieldUnitMax ? AppStrings.fieldUnitTooLong : null;

/// [ordered] 의 [index] 를 이웃과 맞바꾼 목록을 0 부터 다시 매겨, **값이 바뀌는 것만** 새 차례로 돌려준다.
/// 같은 `position` 이 있어도 보이는 차례가 바뀐다. 맨 위의 up·맨 아래의 down·범위 밖은 빈 목록.
List<(T, int)> renumbered<T>(
  List<T> ordered,
  int index, {
  required bool up,
  required int Function(T) positionOf,
}) {
  final other = up ? index - 1 : index + 1;
  if (index < 0 ||
      index >= ordered.length ||
      other < 0 ||
      other >= ordered.length) {
    return const [];
  }
  final next = [...ordered];
  final moved = next[index];
  next[index] = next[other];
  next[other] = moved;
  return [
    for (var i = 0; i < next.length; i++)
      if (positionOf(next[i]) != i) (next[i], i),
  ];
}

/// 알림장 설정의 "보호자가 받는 모습" — 지금 켠 줄만 본보기 글로 채운다. 끈 칸·알림장에 켤 수 없는 칸·
/// 알림장에 켜지 않은 칸은 없다. 이름은 양식의 지금 이름이다.
/// [extras] 는 미용 부분의 매장 칸, 교육 부분의 매장 칸은 `training.extras` 다.
({ReportTraining? training, List<ReportExtra> extras}) sampleTrainingOf(
  TrainingForm form,
) {
  bool on(String code) {
    final f = form.fields[code];
    return f != null && f.reportable && !f.hidden && f.reportVisible;
  }

  String label(String code) => form.fields[code]!.label;

  final activities = [
    for (final o in form.activities)
      if (!o.hidden) o.label,
  ].take(2).toList();
  final situations = form.situations.where((o) => !o.hidden).take(2).toList();
  const reactionLevels = [3, 1];
  final reactions = [
    for (var i = 0; i < situations.length; i++)
      if (form.levelName(reactionLevels[i]) case final name?)
        ReportTrainingLevel(
          label: situations[i].label,
          level: reactionLevels[i],
          name: name,
        ),
  ];
  final tensionName = form.levelName(2);

  ReportExtra sample(RecordField f) => ReportExtra(
    label: f.label,
    value: switch (f.kind) {
      FieldKind.text => AppStrings.reportTrainingSampleText,
      FieldKind.number => '${AppStrings.reportTrainingSampleNumber}${f.unit ?? ''}',
      FieldKind.check => AppStrings.reportTrainingSampleCheck,
    },
  );

  final grooming = [
    for (final f in form.groomingFields)
      if (f.reportVisible) sample(f),
  ];
  final trainingExtras = [
    for (final f in form.trainingFields)
      if (f.reportVisible) sample(f),
  ];

  final training = ReportTraining(
    program: on(fieldProgram) ? AppStrings.reportTrainingSampleProgram : null,
    goal: on(fieldGoal)
        ? ReportTrainingLine(
            label: label(fieldGoal),
            text: AppStrings.reportTrainingSampleGoal,
          )
        : null,
    activities: on(fieldActivities) && activities.isNotEmpty
        ? ReportTrainingList(label: label(fieldActivities), items: activities)
        : null,
    tension: on(fieldTension) && tensionName != null
        ? ReportTrainingLevel(
            label: label(fieldTension),
            level: 2,
            name: tensionName,
          )
        : null,
    reactions: on(fieldReactions) && reactions.isNotEmpty
        ? ReportTrainingReactions(label: label(fieldReactions), items: reactions)
        : null,
    stopped: on(fieldStopped)
        ? ReportTrainingLine(
            label: label(fieldStopped),
            text: AppStrings.reportTrainingSampleStopped,
          )
        : null,
    homework: on(fieldHomework)
        ? ReportTrainingLine(
            label: label(fieldHomework),
            text: AppStrings.reportTrainingSampleHomework,
          )
        : null,
    extras: trainingExtras,
  );
  final empty =
      training.program == null &&
      training.goal == null &&
      training.activities == null &&
      training.tension == null &&
      training.reactions == null &&
      training.stopped == null &&
      training.homework == null &&
      trainingExtras.isEmpty;
  return (training: empty ? null : training, extras: grooming);
}
