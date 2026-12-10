/// 교육 기록(⑰)의 양식·초안 모델. 서버가 주는 단계 이름·칸 이름을 그대로 쓴다(앱에 글자를 박지 않는다).
/// 글이 로그에 찍히지 않도록 `toString`을 오버라이드하지 않는다.
library;

import 'record_models.dart';

/// 기본 칸의 코드(서버 글자).
const fieldProgram = 'program';
const fieldGoal = 'goal';
const fieldActivities = 'activities';
const fieldReactions = 'reactions';
const fieldTension = 'tension';
const fieldStopped = 'stopped';
const fieldNote = 'note';
const fieldNextPlan = 'next_plan';
const fieldHomework = 'homework';

/// 긴장 정도의 단계 하나(0~5). 이름·뜻은 서버가 준 것이다.
class TrainingLevel {
  const TrainingLevel({
    required this.value,
    required this.name,
    required this.text,
  });

  factory TrainingLevel.fromJson(Map<String, dynamic> json) => TrainingLevel(
    value: json['value'] as int,
    name: json['name'] as String,
    text: json['text'] as String,
  );

  final int value;
  final String name;
  final String text;
}

/// 기본 칸 하나의 매장 설정.
class TrainingFieldSetting {
  const TrainingFieldSetting({
    required this.code,
    required this.label,
    required this.defaultLabel,
    required this.hidden,
    required this.hideable,
    required this.reportVisible,
    required this.reportable,
  });

  /// 예전 서버처럼 `default_label`·`hideable`·`reportable` 이 없으면 칸의 코드로 정한다.
  factory TrainingFieldSetting.fromJson(Map<String, dynamic> json) {
    final code = json['code'] as String;
    final label = json['label'] as String;
    return TrainingFieldSetting(
      code: code,
      label: label,
      defaultLabel: json['default_label'] as String? ?? label,
      hidden: json['hidden'] as bool,
      hideable: json['hideable'] as bool? ?? code != fieldProgram,
      reportVisible: json['report_visible'] as bool,
      reportable:
          json['reportable'] as bool? ?? (code != fieldNote && code != fieldNextPlan),
    );
  }

  final String code;
  final String label;

  /// 차곡노트의 기본 이름 — 매장이 이름을 바꿨는지 가린다.
  final String defaultLabel;
  final bool hidden;

  /// 끌 수 있는 칸인가(`program` 은 못 끈다).
  final bool hideable;
  final bool reportVisible;

  /// 알림장에 켤 수 있는 칸인가(`note`·`next_plan` 은 못 켠다).
  final bool reportable;

  /// `PUT …/training-form/fields` 의 한 칸. 기본 이름과 같은 이름은 null(기본 이름을 따라간다).
  Map<String, dynamic> toRequestJson() => {
    'code': code,
    'label': label == defaultLabel ? null : label,
    'hidden': hidden,
    'report_visible': reportVisible,
  };

  TrainingFieldSetting copyWith({
    String? label,
    bool? hidden,
    bool? reportVisible,
  }) => TrainingFieldSetting(
    code: code,
    label: label ?? this.label,
    defaultLabel: defaultLabel,
    hidden: hidden ?? this.hidden,
    hideable: hideable,
    reportVisible: reportVisible ?? this.reportVisible,
    reportable: reportable,
  );
}

/// 항목의 목록 둘. 서버 글자는 [name].
enum TrainingList { activity, situation }

/// 한 것·상황의 항목 하나.
class TrainingOption {
  const TrainingOption({
    required this.id,
    required this.code,
    required this.label,
    required this.position,
    required this.hidden,
  });

  factory TrainingOption.fromJson(Map<String, dynamic> json) => TrainingOption(
    id: json['id'] as int,
    code: json['code'] as String?,
    label: json['label'] as String,
    position: json['position'] as int,
    hidden: json['hidden'] as bool,
  );

  final int id;

  /// 기본 항목만 있다.
  final String? code;
  final String label;
  final int position;
  final bool hidden;
}

/// 매장이 더한 칸의 정의.
class RecordField {
  const RecordField({
    required this.id,
    required this.label,
    required this.kind,
    required this.unit,
    required this.reportVisible,
    required this.position,
  });

  final int id;
  final String label;
  final FieldKind kind;
  final String? unit;
  final bool reportVisible;
  final int position;

  /// 모르는 종류와 깨진 모양은 null(버린다).
  static RecordField? tryParse(Object? json) {
    if (json is! Map) return null;
    final kind = FieldKind.tryCode(json['kind'] as String?);
    final id = json['id'];
    final label = json['label'];
    final position = json['position'];
    final reportVisible = json['report_visible'];
    if (kind == null ||
        id is! int ||
        label is! String ||
        position is! int ||
        reportVisible is! bool ||
        json['unit'] is! String?) {
      return null;
    }
    return RecordField(
      id: id,
      label: label,
      kind: kind,
      unit: json['unit'] as String?,
      reportVisible: reportVisible,
      position: position,
    );
  }
}

List<RecordField> _recordFields(Object? list) => [
  for (final e in (list as List? ?? const [])) ?RecordField.tryParse(e),
];

List<TrainingOption> _options(Object? list) => [
  for (final e in list as List)
    TrainingOption.fromJson(e as Map<String, dynamic>),
];

/// 매장의 교육 기록 양식 — 단계·칸 설정·항목·매장 칸.
class TrainingForm {
  const TrainingForm({
    required this.levels,
    required this.fields,
    required this.activities,
    required this.situations,
    required this.groomingFields,
    required this.trainingFields,
  });

  factory TrainingForm.fromJson(Map<String, dynamic> json) {
    final options = json['options'] as Map<String, dynamic>;
    final recordFields = json['record_fields'] as Map<String, dynamic>;
    return TrainingForm(
      levels: [
        for (final e in json['levels'] as List)
          TrainingLevel.fromJson(e as Map<String, dynamic>),
      ],
      fields: {
        for (final e in json['fields'] as List)
          (e as Map<String, dynamic>)['code'] as String:
              TrainingFieldSetting.fromJson(e),
      },
      activities: _options(options['activity']),
      situations: _options(options['situation']),
      groomingFields: _recordFields(recordFields['grooming']),
      trainingFields: _recordFields(recordFields['training']),
    );
  }

  final List<TrainingLevel> levels;

  /// 기본 칸의 설정 — 코드로 찾는다.
  final Map<String, TrainingFieldSetting> fields;
  final List<TrainingOption> activities;
  final List<TrainingOption> situations;
  final List<RecordField> groomingFields;
  final List<RecordField> trainingFields;

  /// 기본 칸의 설정을 서버 차례로.
  List<TrainingFieldSetting> get fieldList => fields.values.toList();

  /// 매장이 바꾼 이름. 그 코드가 없으면 [fallback].
  String labelOf(String code, String fallback) =>
      fields[code]?.label ?? fallback;

  bool isHidden(String code) => fields[code]?.hidden ?? false;

  /// 단계의 이름. 없는 수면 null.
  String? levelName(int value) {
    for (final l in levels) {
      if (l.value == value) return l.name;
    }
    return null;
  }
}

/// 이어 갈 수 있는 프로그램 하나와 다음 회차.
class DraftProgram {
  const DraftProgram({
    required this.id,
    required this.title,
    required this.nextSessionNo,
  });

  factory DraftProgram.fromJson(Map<String, dynamic> json) => DraftProgram(
    id: json['id'] as int,
    title: json['title'] as String,
    nextSessionNo: json['next_session_no'] as int,
  );

  final int id;
  final String title;
  final int nextSessionNo;
}

/// 교육 부분을 처음 열 때의 초안 — 이을 프로그램과 지난 회차에 고른 것.
class TrainingDraft {
  const TrainingDraft({
    required this.programs,
    required this.programId,
    required this.goal,
    required this.activityIds,
    required this.situationIds,
  });

  factory TrainingDraft.fromJson(Map<String, dynamic> json) => TrainingDraft(
    programs: [
      for (final e in json['programs'] as List)
        DraftProgram.fromJson(e as Map<String, dynamic>),
    ],
    programId: json['program_id'] as int?,
    goal: json['goal'] as String?,
    activityIds: [for (final e in json['activity_ids'] as List) e as int],
    situationIds: [for (final e in json['situation_ids'] as List) e as int],
  );

  final List<DraftProgram> programs;
  final int? programId;
  final String? goal;
  final List<int> activityIds;
  final List<int> situationIds;
}
