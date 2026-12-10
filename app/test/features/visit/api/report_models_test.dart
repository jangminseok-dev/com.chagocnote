import 'package:chagocnote/features/visit/api/report_models.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/visit_fixtures.dart';

Map<String, dynamic> _line(String label, String text) => {
  'label': label,
  'text': text,
};

Map<String, dynamic> _training({
  Object? program,
  Object? goal,
  Object? activities,
  Object? tension,
  Object? reactions,
  Object? stopped,
  Object? homework,
  Object? extras = const <Object>[],
}) => {
  'program': program,
  'goal': goal,
  'activities': activities,
  'tension': tension,
  'reactions': reactions,
  'stopped': stopped,
  'homework': homework,
  'extras': extras,
};

void main() {
  test('training 의 여덟 칸을 읽는다', () {
    final t = ReportTraining.tryParse(
      _training(
        program: 'P',
        goal: _line('G', 'g'),
        activities: {
          'label': 'A',
          'items': ['a1', 'a2'],
        },
        tension: {'label': 'T', 'level': 2, 'name': 'tn'},
        reactions: {
          'label': 'R',
          'items': [
            {'label': 's1', 'level': 1, 'name': 'n1'},
          ],
        },
        stopped: _line('S', 's'),
        homework: _line('H', 'h'),
        extras: [
          {'label': 'x', 'value': 'v'},
        ],
      ),
    )!;

    expect(t.program, 'P');
    expect(t.goal!.label, 'G');
    expect(t.goal!.text, 'g');
    expect(t.activities!.items, ['a1', 'a2']);
    expect(t.tension!.level, 2);
    expect(t.tension!.name, 'tn');
    expect(t.reactions!.items.single.label, 's1');
    expect(t.reactions!.items.single.level, 1);
    expect(t.stopped!.text, 's');
    expect(t.homework!.label, 'H');
    expect(t.extras.single.value, 'v');
  });

  test('goal 이 숫자(깨짐)면 그 줄만 null 이고 나머지는 남는다', () {
    final t = ReportTraining.tryParse(
      _training(goal: 5, homework: _line('H', 'h')),
    )!;

    expect(t.goal, isNull);
    expect(t.homework!.text, 'h');
  });

  test('한 것이 빈 배열이고 다른 줄이 없으면 training 은 null', () {
    expect(
      ReportTraining.tryParse(
        _training(
          activities: {'label': 'A', 'items': <String>[]},
          reactions: {'label': 'R', 'items': <Object>[]},
        ),
      ),
      isNull,
    );
    expect(ReportTraining.tryParse(null), isNull);
    expect(ReportTraining.tryParse('깨짐'), isNull);
  });

  test('매장 칸만 있어도 training 은 남는다', () {
    final t = ReportTraining.tryParse(
      _training(
        extras: [
          {'label': 'x', 'value': 'v'},
        ],
      ),
    );

    expect(t, isNotNull);
    expect(t!.extras, hasLength(1));
  });

  group('미리보기 응답', () {
    test('training·extras 키가 없으면 null·빈 목록', () {
      final p = VisitReportPreview.fromJson(visitReportJson());

      expect(p.training, isNull);
      expect(p.extras, isEmpty);
    });

    test('extras 의 깨진 줄은 버린다', () {
      final p = VisitReportPreview.fromJson(
        visitReportJson(
          training: _training(goal: _line('G', 'g')),
          extras: [
            {'label': 'x', 'value': 'v'},
            {'label': 'y', 'value': 3},
            {'label': 9},
          ],
        ),
      );

      expect(p.extras.map((e) => e.label), ['x']);
      expect(p.training!.goal!.text, 'g');
    });
  });
}
