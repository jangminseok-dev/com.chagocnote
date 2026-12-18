import 'package:chagocnote/design/widgets/app_chip.dart';
import 'package:chagocnote/features/visit/api/visit_marks.dart';
import 'package:chagocnote/features/visit/api/visit_models.dart';
import 'package:chagocnote/features/visit/screens/visit_detail_who_card.dart';
import 'package:chagocnote/l10n/app_strings.dart';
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
  const breedLine = '말티푸, 4.2kg';

  testWidgets('이름·품종은 왼쪽, 상태는 오른쪽 위다', (tester) async {
    await _pump(tester, status: 'reserved');

    final words = tester.getRect(find.text(breedLine));
    final chip = tester.getRect(find.byType(AppChip));
    expect(chip.left, greaterThan(words.right));
    expect(chip.top, lessThan(words.bottom), reason: '칩이 이름·품종과 같은 줄에 있다');
    expect(tester.takeException(), isNull);
  });

  testWidgets('끝낸 일은 상태 아래에 한 줄씩 놓인다 — 품종과 몸무게는 한 줄 그대로다', (tester) async {
    await _pump(tester, status: 'reserved');
    final oneLine = tester.getSize(find.text(breedLine));

    await _pump(
      tester,
      status: 'completed',
      marks: const [VisitMark.paid, VisitMark.reportSent],
    );

    final chip = tester.getRect(find.byType(AppChip));
    final paid = tester.getRect(find.text(AppStrings.paidMark));
    final sent = tester.getRect(find.text(AppStrings.reportSentMark));
    expect(tester.getSize(find.text(breedLine)), oneLine, reason: '품종과 몸무게가 두 줄로 갈리지 않는다');
    expect(paid.top, greaterThanOrEqualTo(chip.bottom));
    expect(sent.top, greaterThanOrEqualTo(paid.bottom));
    expect([paid.right, sent.right], everyElement(closeTo(chip.right, 0.5)), reason: '오른쪽 끝을 맞춘다');
    expect(tester.takeException(), isNull, reason: '넘치지 않는다');
  });
}
