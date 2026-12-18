import 'package:chagocnote/features/visit/api/program_models.dart';
import 'package:chagocnote/features/visit/state/program_rules.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/visit_fixtures.dart';

TrainingProgram _base({String? endedOn, String? endNote}) =>
    TrainingProgram.fromJson(
      programJson(
        goal: 'A',
        background: 'B',
        version: 3,
        endedOn: endedOn,
        endNote: endNote,
        baseline: [programReactionJson(optionId: 5, level: 3)],
      ),
    );

void main() {
  test('바꾼 칸만 얹는다 — 바꾸지 않은 칸은 읽은 값 그대로', () {
    final u = programUpdateOf(_base(), const ProgramPatch(name: '새 이름'));

    expect(u.name, '새 이름');
    expect(u.goal, 'A');
    expect(u.background, 'B');
    expect(u.version, 3);
    expect(u.startedOn, DateTime(2026, 11, 1));
    expect(u.baseline, [(optionId: 5, level: 3)]);
    expect(u.ended, isFalse);
  });

  test('빈 글은 지운다', () {
    final u = programUpdateOf(_base(), const ProgramPatch(goal: '  '));

    expect(u.goal, isNull);
    expect(u.background, 'B');
  });

  test('끝내면 까닭이 실리고 다시 열면 까닭이 비고 끝나지 않는다', () {
    final ended = programUpdateOf(
      _base(),
      const ProgramPatch(ended: true, endNote: ' 다 했어요 '),
    );
    expect(ended.ended, isTrue);
    expect(ended.endNote, '다 했어요');

    final reopened = programUpdateOf(
      _base(endedOn: '2026-11-30', endNote: '까닭'),
      const ProgramPatch(ended: false),
    );
    expect(reopened.ended, isFalse);
    expect(reopened.endNote, isNull);
  });

  test('끝난 프로그램의 이름만 고치면 끝난 채로 까닭도 그대로다', () {
    final u = programUpdateOf(
      _base(endedOn: '2026-11-30', endNote: '까닭'),
      const ProgramPatch(name: '새 이름'),
    );

    expect(u.ended, isTrue);
    expect(u.endNote, '까닭');
  });

  test('시작한 날 — 2026.12.01·20261201·2026-12-01 은 읽고, 2026.02.30·오늘 뒤·글자는 읽지 못한다', () {
    final today = DateTime(2026, 12, 10);
    final expected = DateTime(2026, 12, 1);

    expect(parseStartedOn('2026.12.01', today), expected);
    expect(parseStartedOn('20261201', today), expected);
    expect(parseStartedOn('2026-12-01', today), expected);
    expect(parseStartedOn('2026 / 12 / 01', today), expected);
    expect(parseStartedOn('2026.12.10', today), DateTime(2026, 12, 10));
    expect(parseStartedOn('2026.02.30', today), isNull);
    expect(parseStartedOn('2026.12.11', today), isNull);
    expect(parseStartedOn('어제', today), isNull);
    expect(parseStartedOn('', today), isNull);
    expect(startedOnText(DateTime(2026, 12, 1)), '2026.12.01');
  });

  test('목록 줄의 회차 — 제목 옆에 따로 놓는다, 회차가 없으면 없다', () {
    expect(programSessionNote(ProgramSummary.fromJson(programSummaryJson(sessionCount: 4))), '4회차');
    expect(programSessionNote(ProgramSummary.fromJson(programSummaryJson())), isNull);
  });

  test('처음과 지금 — 화살표 없이 말로, 값이 하나면 처음만', () {
    expect(
      progressText(ProgramProgress.fromJson(programProgressJson(first: 5, now: 3))),
      '처음 5, 지금 3',
    );
    expect(
      progressText(ProgramProgress.fromJson(programProgressJson(first: 5))),
      '처음 5',
    );
  });

  test('회차 줄의 아랫줄 — 한 것이 한 줄, 긴장 정도와 멈춤이 한 줄이고 없는 것은 빠진다', () {
    List<String> meta(Map<String, dynamic> json) => sessionMeta(
      ProgramSession.fromJson(json),
      tensionLabel: '긴장 정도',
      stoppedLabel: '멈춤',
    );

    expect(
      meta(programSessionJson(activities: ['매트', '욕조'], tension: 3, stopped: true)),
      ['매트, 욕조', '긴장 정도 3, 멈춤'],
    );
    expect(meta(programSessionJson(tension: 0)), ['긴장 정도 0']);
    expect(meta(programSessionJson(stopped: true)), ['멈춤']);
    expect(meta(programSessionJson()), isEmpty);
  });

  test('수가 없는 상황 줄은 빠진다', () {
    expect(
      levelRows(const [
        (optionId: 1, level: 2),
        (optionId: 2, level: null),
        (optionId: 3, level: 0),
      ]),
      [(optionId: 1, level: 2), (optionId: 3, level: 0)],
    );
  });
}
