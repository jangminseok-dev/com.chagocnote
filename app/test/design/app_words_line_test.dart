import 'package:chagocnote/design/tokens/app_typography.dart';
import 'package:chagocnote/design/widgets/app_end_line.dart';
import 'package:chagocnote/design/widgets/app_name_note.dart';
import 'package:chagocnote/design/widgets/app_words_line.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Future<void> _pump(WidgetTester tester, double width, Widget child) => tester.pumpWidget(
  Directionality(
    textDirection: TextDirection.ltr,
    child: Center(child: SizedBox(width: width, child: child)),
  ),
);

/// 글자 밑선의 화면 높이.
double _baseline(WidgetTester tester, String text) {
  final box = tester.renderObject<RenderBox>(find.text(text));
  return box.localToGlobal(Offset.zero).dy +
      box.getDryBaseline(box.constraints, TextBaseline.alphabetic)!;
}

void main() {
  const words = ['5마리', '완료 3', '미용 중 1'];

  testWidgets('개수 요약은 기호 없이 간격만 두고 놓고, 화면 읽기는 쉼표로 이어 읽는다', (tester) async {
    final handle = tester.ensureSemantics();
    await _pump(tester, 400, const AppWordsLine(words));

    for (var i = 1; i < words.length; i++) {
      expect(
        tester.getRect(find.text(words[i])).left,
        greaterThan(tester.getRect(find.text(words[i - 1])).right),
      );
    }
    expect(find.bySemanticsLabel('5마리, 완료 3, 미용 중 1'), findsOneWidget);
    handle.dispose();
  });

  testWidgets('자리가 모자라면 값 사이에서만 줄이 바뀐다 — 값 하나는 쪼개지지 않는다', (tester) async {
    await _pump(tester, 400, const AppWordsLine(words));
    final sizes = [for (final w in words) tester.getSize(find.text(w))];
    await _pump(tester, 70, const AppWordsLine(words));
    expect([for (final w in words) tester.getSize(find.text(w))], sizes);
    expect(tester.getRect(find.text(words.last)).top, greaterThan(tester.getRect(find.text(words.first)).top));
    expect(tester.takeException(), isNull);
  });

  testWidgets('이름과 덧붙는 값은 크기가 달라도 글자 밑선이 같다', (tester) async {
    await _pump(tester, 300, const AppNameNote('콩이', '김민지'));
    expect(_baseline(tester, '김민지'), closeTo(_baseline(tester, '콩이'), 0.5));
    expect(tester.widget<Text>(find.text('김민지')).style!.color, AppTypography.caption.color);
  });

  testWidgets('덧붙는 값은 화면 읽기에 다른 글로 읽힐 수 있고, 없으면 이름뿐이다', (tester) async {
    final handle = tester.ensureSemantics();
    await _pump(tester, 300, const MergeSemantics(child: AppNameNote('김민지', '5678', noteLabel: '끝번호 5678')));
    expect(find.bySemanticsLabel('김민지\n끝번호 5678'), findsOneWidget);
    await _pump(tester, 300, const AppNameNote('김민지', null));
    expect(find.byType(Text), findsOneWidget);
    handle.dispose();
  });

  testWidgets('양 끝에 놓은 두 값은 자리가 모자라면 뒤의 값이 아랫줄로 간다', (tester) async {
    final line = AppEndLine(
      start: Text('전체 미용', style: AppTypography.body),
      end: Text('55,000원', style: AppTypography.body),
    );
    await _pump(tester, 300, line);
    final box = tester.getRect(find.byType(AppEndLine));
    expect(tester.getRect(find.text('전체 미용')).left, box.left);
    expect(tester.getRect(find.text('55,000원')).right, closeTo(box.right, 0.5));

    await _pump(tester, 80, line);
    expect(tester.getRect(find.text('55,000원')).top, greaterThanOrEqualTo(tester.getRect(find.text('전체 미용')).bottom));
    expect(tester.getRect(find.text('55,000원')).right, closeTo(tester.getRect(find.byType(AppEndLine)).right, 0.5), reason: '내려가도 오른쪽 끝이다');
    expect(tester.takeException(), isNull);
  });

  testWidgets('높이가 다른 두 값은 한 줄에 놓일 때 가운데를 맞출 수 있다', (tester) async {
    final line = AppEndLine(
      centered: true,
      start: Text('최근순', style: AppTypography.caption),
      end: const SizedBox(width: 80, height: 40, key: ValueKey('end')),
    );
    await _pump(tester, 300, line);
    final end = tester.getRect(find.byKey(const ValueKey('end')));
    expect(tester.getRect(find.text('최근순')).center.dy, closeTo(end.center.dy, 0.5));
    expect(tester.getSize(find.byType(AppEndLine)).height, 40);

    // 딱 들어가는 폭까지는 한 줄이고, 1 이 모자라면 내려간다.
    final start = tester.getSize(find.text('최근순')).width;
    await _pump(tester, start + 12 + 80, line);
    expect(tester.getRect(find.byKey(const ValueKey('end'))).top, lessThan(tester.getRect(find.text('최근순')).bottom));
    await _pump(tester, start + 12 + 79, line);
    expect(
      tester.getRect(find.byKey(const ValueKey('end'))).top,
      greaterThanOrEqualTo(tester.getRect(find.text('최근순')).bottom),
    );
  });
}
