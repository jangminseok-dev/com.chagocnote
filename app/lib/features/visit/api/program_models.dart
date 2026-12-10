/// 교육 프로그램(⑰-3b)의 모델. 서버가 주는 필드 이름을 그대로 쓴다.
/// 이름·목표·시작할 때의 상태·끝낸 까닭이 로그에 찍히지 않도록 `toString`을 오버라이드하지 않는다.
library;

import '../../../core/time/shop_time.dart';

DateTime? _dayOrNull(Object? raw) => raw == null ? null : parseDay(raw as String);

String? _trimmedOrNull(String? text) {
  final trimmed = text?.trim();
  return trimmed == null || trimmed.isEmpty ? null : trimmed;
}

/// 목록의 프로그램 한 줄.
class ProgramSummary {
  const ProgramSummary({
    required this.id,
    required this.title,
    required this.active,
    required this.startedOn,
    required this.endedOn,
    required this.sessionCount,
    required this.lastSessionOn,
  });

  factory ProgramSummary.fromJson(Map<String, dynamic> json) => ProgramSummary(
    id: json['id'] as int,
    title: json['title'] as String,
    active: json['active'] as bool,
    startedOn: parseDay(json['started_on'] as String),
    endedOn: _dayOrNull(json['ended_on']),
    sessionCount: json['session_count'] as int,
    lastSessionOn: _dayOrNull(json['last_session_on']),
  );

  final int id;
  final String title;
  final bool active;
  final DateTime startedOn;
  final DateTime? endedOn;
  final int sessionCount;
  final DateTime? lastSessionOn;
}

/// 한 아이의 프로그램 목록. 서버 순서를 지킨다.
class ProgramList {
  const ProgramList({required this.programs, required this.unlinkedCount});

  factory ProgramList.fromJson(Map<String, dynamic> json) => ProgramList(
    programs: [
      for (final p in json['programs'] as List<dynamic>)
        ProgramSummary.fromJson(p as Map<String, dynamic>),
    ],
    unlinkedCount: json['unlinked_count'] as int,
  );

  final List<ProgramSummary> programs;
  final int unlinkedCount;

  List<ProgramSummary> get activePrograms =>
      [for (final p in programs) if (p.active) p];
  List<ProgramSummary> get endedPrograms =>
      [for (final p in programs) if (!p.active) p];
}

/// 처음 긴장 정도의 상황 하나.
class ProgramReaction {
  const ProgramReaction({
    required this.optionId,
    required this.label,
    required this.level,
  });

  factory ProgramReaction.fromJson(Map<String, dynamic> json) =>
      ProgramReaction(
        optionId: json['option_id'] as int,
        label: json['label'] as String,
        level: json['level'] as int,
      );

  final int optionId;
  final String label;
  final int level;
}

/// 처음 → 지금의 상황 하나. 지금이 없으면 [now] 는 null.
class ProgramProgress {
  const ProgramProgress({
    required this.optionId,
    required this.label,
    required this.first,
    required this.now,
  });

  factory ProgramProgress.fromJson(Map<String, dynamic> json) =>
      ProgramProgress(
        optionId: json['option_id'] as int,
        label: json['label'] as String,
        first: json['first'] as int,
        now: json['now'] as int?,
      );

  final int optionId;
  final String label;
  final int first;
  final int? now;
}

/// 프로그램에 이어진 회차 하나.
class ProgramSession {
  const ProgramSession({
    required this.visitId,
    required this.sessionNo,
    required this.date,
    required this.activities,
    required this.tension,
    required this.stopped,
    required this.noteHead,
  });

  factory ProgramSession.fromJson(Map<String, dynamic> json) => ProgramSession(
    visitId: json['visit_id'] as int,
    sessionNo: json['session_no'] as int,
    date: parseDay(json['date'] as String),
    activities: [for (final a in json['activities'] as List<dynamic>) a as String],
    tension: json['tension'] as int?,
    stopped: json['stopped'] as bool,
    noteHead: json['note_head'] as String?,
  );

  final int visitId;
  final int sessionNo;
  final DateTime date;
  final List<String> activities;
  final int? tension;
  final bool stopped;
  final String? noteHead;
}

/// 프로그램 한 개(만들기·읽기·고치기가 같은 모양). 회차는 최근 것부터.
class TrainingProgram {
  const TrainingProgram({
    required this.id,
    required this.petId,
    required this.title,
    required this.name,
    required this.goal,
    required this.background,
    required this.startedOn,
    required this.endedOn,
    required this.endNote,
    required this.active,
    required this.version,
    required this.baseline,
    required this.progress,
    required this.sessions,
  });

  factory TrainingProgram.fromJson(Map<String, dynamic> json) =>
      TrainingProgram(
        id: json['id'] as int,
        petId: json['pet_id'] as int,
        title: json['title'] as String,
        name: json['name'] as String?,
        goal: json['goal'] as String?,
        background: json['background'] as String?,
        startedOn: parseDay(json['started_on'] as String),
        endedOn: _dayOrNull(json['ended_on']),
        endNote: json['end_note'] as String?,
        active: json['active'] as bool,
        version: json['version'] as int,
        baseline: [
          for (final r in json['baseline'] as List<dynamic>)
            ProgramReaction.fromJson(r as Map<String, dynamic>),
        ],
        progress: [
          for (final p in json['progress'] as List<dynamic>)
            ProgramProgress.fromJson(p as Map<String, dynamic>),
        ],
        sessions: [
          for (final s in json['sessions'] as List<dynamic>)
            ProgramSession.fromJson(s as Map<String, dynamic>),
        ],
      );

  final int id;
  final int petId;
  final String title;
  final String? name;
  final String? goal;
  final String? background;
  final DateTime startedOn;
  final DateTime? endedOn;
  final String? endNote;
  final bool active;
  final int version;
  final List<ProgramReaction> baseline;
  final List<ProgramProgress> progress;
  final List<ProgramSession> sessions;
}

/// 만들기 요청. 이름이 비면 키가 없고(서버가 번호로 짓는다), 지난 기록 잇기는 늘 싣는다.
class ProgramCreate {
  const ProgramCreate({this.name, this.attachPast = true});

  final String? name;
  final bool attachPast;

  Map<String, dynamic> toJson() => {
    'name': ?_trimmedOrNull(name),
    'attach_past': attachPast,
  };
}

/// 고치기 요청(통째 교체). 여덟 키를 늘 싣는다.
class ProgramUpdate {
  const ProgramUpdate({
    required this.version,
    required this.name,
    required this.goal,
    required this.background,
    required this.startedOn,
    required this.baseline,
    required this.ended,
    required this.endNote,
  });

  final int version;
  final String? name;
  final String? goal;
  final String? background;
  final DateTime startedOn;
  final List<({int optionId, int level})> baseline;
  final bool ended;
  final String? endNote;

  Map<String, dynamic> toJson() => {
    'version': version,
    'name': name,
    'goal': goal,
    'background': background,
    'started_on': isoDay(startedOn),
    'baseline': [
      for (final r in baseline) {'option_id': r.optionId, 'level': r.level},
    ],
    'ended': ended,
    'end_note': endNote,
  };
}
