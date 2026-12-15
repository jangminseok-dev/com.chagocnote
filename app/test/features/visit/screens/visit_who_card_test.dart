import 'package:chagocnote/design/widgets/app_chip.dart';
import 'package:chagocnote/features/visit/api/visit_marks.dart';
import 'package:chagocnote/features/visit/api/visit_models.dart';
import 'package:chagocnote/features/visit/screens/visit_detail_who_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/visit_fixtures.dart';

Future<void> _pump(
  WidgetTester tester, {
  required String status,
  List<VisitMark> marks = const [],
}) => tester.pumpWidget(
  MaterialApp(
    home: Scaffold(
      body: Center(
        child: VisitWhoCard(
          visit: Visit.fromJson(visitJson(status: status)),
          marks: marks,
        ),
      ),
    ),
  ),
);

void main() {
  const breedLine = '말티푸 · 4.2kg';

  testWidgets('상태 칩이 짧으면 이름 옆 오른쪽에 있다', (tester) async {
    await _pump(tester, status: 'reserved');

    final words = tester.getRect(find.text(breedLine));
    final chip = tester.getRect(find.byType(AppChip));
    expect(chip.left, greaterThan(words.right));
    expect(chip.top, lessThan(words.bottom), reason: '칩이 이름·품종과 같은 줄에 있다');
    expect(tester.takeException(), isNull);
  });

  testWidgets('상태 칩이 길면 칩이 아랫줄로 간다 — 품종과 몸무게는 한 줄 그대로다', (tester) async {
    await _pump(tester, status: 'reserved');
    final oneLine = tester.getSize(find.text(breedLine));

    await _pump(
      tester,
      status: 'completed',
      marks: const [VisitMark.paid, VisitMark.reportSent],
    );

    final words = tester.getRect(find.text(breedLine));
    final chip = tester.getRect(find.byType(AppChip));
    expect(words.size, oneLine, reason: '품종 · 몸무게가 두 줄로 갈리지 않는다');
    expect(chip.top, greaterThanOrEqualTo(words.bottom), reason: '칩이 아랫줄에 있다');
    expect(tester.takeException(), isNull, reason: '넘치지 않는다');
  });
}
