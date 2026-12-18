import 'package:chagocnote/features/visit/api/visit_models.dart';
import 'package:chagocnote/features/visit/state/repeat_rules.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/visit_fixtures.dart';

RepeatPreview _preview({int count = 6, Set<int> taken = const {}, int beyond = 0}) =>
    RepeatPreview.fromJson(repeatPreviewJson(count: count, taken: taken, beyondHorizon: beyond));

void main() {
  test('막힌 회차는 늘 빠지고 되돌릴 수 없다', () {
    final p = _preview(taken: {2});
    expect(effectiveSkip(p, {}), {2});
    expect(keptCount(p, {}), 5);
    expect(canSkip(p, {}, 2), isFalse);
  });

  test('여섯 중 넷을 빼면 남은 둘은 뺄 수 없다', () {
    final p = _preview();
    final skip = {1, 2, 3, 4};
    expect(keptCount(p, skip), 2);
    expect(canSkip(p, skip, 5), isFalse);
    expect(canSkip(p, {1, 2, 3}, 5), isTrue);
  });

  test('1년 밖이라 목록에 없는 번호는 세지도 싣지도 않는다', () {
    final p = _preview(beyond: 2); // 목록은 1~4
    expect(effectiveSkip(p, {5, 1}), {1});
    expect(keptCount(p, {5, 1}), 3);
  });

  test('줄의 값과 상세의 묶음 줄 — 기호로 잇지 않는다', () {
    expect(repeatLineValue(null), '안 함');
    expect(repeatLineValue(const RepeatPlan(intervalWeeks: 4, count: 6)), '4주마다, 6번');
    final line = seriesLine(SeriesBrief.tryParse(seriesBriefJson())!);
    expect(line, '4주마다, 6번 중 3번째');
    for (final text in [line, repeatLineValue(const RepeatPlan(intervalWeeks: 4, count: 6))]) {
      expect(text, isNot(matches(RegExp('[·→—–]'))));
    }
  });

  test('간격 기본값의 근거 — 주기, 길어서 자른 주기, 매장, 이름을 모르면 없음', () {
    RepeatDefaults d(String source, {int? cycle}) => RepeatDefaults.fromJson(
      repeatDefaultsJson(source: source, petId: 11, cycleWeeks: cycle, intervalWeeks: cycle == null ? 4 : cycle.clamp(1, 12)),
    );
    expect(repeatBasisLine(d('cycle', cycle: 5), '콩이'), '콩이는 보통 5주마다 와요');
    expect(repeatBasisLine(d('cycle', cycle: 6), '몽실'), '몽실은 보통 6주마다 와요');
    expect(repeatBasisLine(d('cycle', cycle: 14), '콩이'), '콩이는 보통 14주마다 와요. 반복은 12주까지라 12주로 맞췄어요');
    expect(repeatBasisLine(d('cycle', cycle: 14), '몽실'), '몽실은 보통 14주마다 와요. 반복은 12주까지라 12주로 맞췄어요');
    expect(repeatBasisLine(d('shop'), '콩이'), '매장 기본 간격이에요');
    expect(repeatBasisLine(d('cycle', cycle: 5), null), isNull);
  });

  test('회차의 날짜 — 올해면 연도 없이, 다른 해면 연도를 앞에', () {
    final today = DateTime(2026, 9, 23);
    expect(slotLabel(DateTime(2026, 10, 2, 14), today), '10월 2일 금 14:00');
    expect(slotLabel(DateTime(2027, 9, 24, 16), today), '2027년 9월 24일 금 16:00');
  });

  test('걸린 회차의 까닭과 단추', () {
    expect(conflictReasonLabel('taken'), '이미 예약이 있어요');
    expect(conflictReasonLabel('out_of_range'), '1년 뒤라 잡을 수 없어요');
    expect(conflictReasonLabel('crosses_midnight'), '끝나는 시간이 자정을 넘어요');
    expect(conflictReasonLabel('new_reason'), '옮길 수 없어요');
    expect(skipConflictsLabel(1), '그 회차만 빼고 옮기기');
    expect(skipConflictsLabel(2), '걸린 2개를 빼고 옮기기');
  });
}
