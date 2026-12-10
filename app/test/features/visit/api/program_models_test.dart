import 'package:chagocnote/features/visit/api/program_models.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/visit_fixtures.dart';

void main() {
  test('프로그램 목록을 읽는다 — 진행 중과 끝난 것, 잇지 않은 교육 기록 수', () {
    final list = ProgramList.fromJson(
      programListJson(
        programs: [
          programSummaryJson(id: 31, sessionCount: 4, lastSessionOn: '2026-11-20'),
          programSummaryJson(
            id: 30,
            active: false,
            endedOn: '2026-10-30',
            startedOn: '2026-10-01',
          ),
        ],
        unlinkedCount: 2,
      ),
    );

    expect(list.activePrograms.map((p) => p.id), [31]);
    expect(list.endedPrograms.single.endedOn, DateTime(2026, 10, 30));
    expect(list.programs.first.lastSessionOn, DateTime(2026, 11, 20));
    expect(list.unlinkedCount, 2);
  });

  test('프로그램을 읽는다 — 처음 긴장 정도·처음과 지금·회차', () {
    final p = TrainingProgram.fromJson(
      programJson(
        goal: '목표',
        baseline: [programReactionJson()],
        progress: [
          programProgressJson(first: 5, now: 3),
          programProgressJson(optionId: 6, label: '발 만지기', first: 4),
        ],
        sessions: [
          programSessionJson(sessionNo: 4, tension: 0, activities: ['매트']),
          programSessionJson(sessionNo: 3),
        ],
      ),
    );

    expect(p.baseline.single.level, 3);
    expect(p.progress[0].now, 3);
    expect(p.progress[1].now, isNull);
    expect(p.sessions.first.sessionNo, 4);
    expect(p.sessions.first.tension, 0);
    expect(p.active, isTrue);
    expect(p.startedOn, DateTime(2026, 11, 1));
  });

  test('만들기 요청 — 이름이 비면 키가 없고 지난 기록 잇기는 늘 실린다', () {
    expect(const ProgramCreate(name: '  ').toJson(), {'attach_past': true});
    expect(const ProgramCreate().toJson(), {'attach_past': true});
    expect(const ProgramCreate(name: ' 입질 ', attachPast: false).toJson(), {
      'name': '입질',
      'attach_past': false,
    });
  });

  test('고치기 요청 — 여덟 칸을 늘 싣는다', () {
    final json = ProgramUpdate(
      version: 2,
      name: null,
      goal: null,
      background: null,
      startedOn: DateTime(2026, 11, 1),
      baseline: const [(optionId: 5, level: 3)],
      ended: false,
      endNote: null,
    ).toJson();

    expect(json.keys.toSet(), {
      'version',
      'name',
      'goal',
      'background',
      'started_on',
      'baseline',
      'ended',
      'end_note',
    });
    expect(json['started_on'], '2026-11-01');
    expect(json['baseline'], [
      {'option_id': 5, 'level': 3},
    ]);
  });
}
