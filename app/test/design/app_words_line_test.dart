import 'package:chagocnote/design/tokens/app_typography.dart';
import 'package:chagocnote/design/widgets/app_words_line.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

const _words = ['전체 미용', '홍길동', '결제 완료', '알림장 보냄'];
const _text = '전체 미용 · 홍길동 · 결제 완료 · 알림장 보냄';

Future<void> _pump(WidgetTester tester, double width, Widget child) => tester.pumpWidget(
  Directionality(
    textDirection: TextDirection.ltr,
    child: Center(child: SizedBox(width: width, child: child)),
  ),
);

/// 그려진 줄마다의 글(보이지 않는 표는 빼고, 줄이 바뀌지 않는 띄어쓰기는 띄어쓰기로).
/// 화면의 문단과 같은 글·같은 폭으로 다시 재어 줄의 경계를 읽는다.
List<String> _lines(WidgetTester tester) {
  final paragraph = tester.renderObject<RenderParagraph>(find.byType(RichText));
  final painter = TextPainter(
    text: paragraph.text,
    textDirection: TextDirection.ltr,
    textScaler: paragraph.textScaler,
  )..layout(maxWidth: paragraph.constraints.maxWidth);
  final shown = paragraph.text.toPlainText(includeSemanticsLabels: false);
  final lines = <String>[];
  var offset = 0;
  while (offset < shown.length) {
    final line = painter.getLineBoundary(TextPosition(offset: offset));
    lines.add(
      shown.substring(line.start, line.end).replaceAll('\u2060', '').replaceAll('\u00A0', ' ').trim(),
    );
    if (line.end <= offset) break;
    offset = line.end;
  }
  painter.dispose();
  return lines.where((l) => l.isNotEmpty).toList();
}

void main() {
  testWidgets('보이는 글과 읽히는 글은 가운뎃점으로 이은 그대로다', (tester) async {
    final handle = tester.ensureSemantics();
    await _pump(tester, 400, const AppWordsLine(_words));

    expect(find.text(_text), findsOneWidget);
    expect(find.bySemanticsLabel(_text), findsOneWidget);
    expect(_lines(tester), [_text]);
    handle.dispose();
  });

  testWidgets('한 줄에 들어갈 때는 그냥 이어 그린 글과 폭·높이가 같다', (tester) async {
    await _pump(tester, 400, const Align(alignment: Alignment.topLeft, child: AppWordsLine(_words)));
    final joined = tester.getSize(find.byType(RichText));
    await _pump(
      tester,
      400,
      const Align(alignment: Alignment.topLeft, child: Text(_text, style: AppTypography.caption)),
    );
    expect(tester.getSize(find.byType(RichText)), joined);
  });

  testWidgets('자간이 있는 글꼴 모양 아래에서도 폭이 같다 — 보이지 않는 잇기 표에는 자간이 붙지 않는다', (tester) async {
    // 앱의 글은 Material 의 기본 글꼴 모양(자간 0.25)을 물려받는다.
    Widget spaced(Widget child) => DefaultTextStyle(
      style: const TextStyle(letterSpacing: 0.25),
      child: Align(alignment: Alignment.topLeft, child: child),
    );
    await _pump(tester, 400, spaced(const AppWordsLine(_words)));
    final joined = tester.getSize(find.byType(RichText));
    await _pump(tester, 400, spaced(const Text(_text, style: AppTypography.caption)));
    expect(tester.getSize(find.byType(RichText)), joined);
  });

  testWidgets('줄이 넘어가도 낱말 묶음은 쪼개지지 않는다 — 어느 폭에서나 줄은 묶음의 경계에서만 바뀐다', (tester) async {
    for (var width = 70.0; width <= 260; width += 5) {
      await _pump(tester, width, const AppWordsLine(_words));
      final lines = _lines(tester);
      // 줄마다 가운뎃점으로 다시 쪼개면 온전한 묶음만 나온다.
      final seen = [
        for (final line in lines)
          ...line.split('·').map((w) => w.trim()).where((w) => w.isNotEmpty),
      ];
      expect(seen, _words, reason: '폭 $width 에서 묶음이 쪼개졌다: $lines');
      // 가운뎃점은 줄 머리에 오지 않는다.
      expect(lines.where((l) => l.startsWith('·')), isEmpty, reason: '폭 $width: $lines');
    }
  });

  testWidgets('그냥 이어 그리면 같은 폭에서 한 글자만 넘어간다 — 이 위젯이 막는 일', (tester) async {
    // 마지막 글자 하나만 들어가지 않는 폭을 찾는다.
    await _pump(tester, 1000, const Align(alignment: Alignment.topLeft, child: Text(_text, style: AppTypography.caption)));
    final full = tester.getSize(find.byType(RichText)).width;
    final width = full - 3;

    await _pump(tester, width, const Text(_text, style: AppTypography.caption));
    expect(_lines(tester).last, '냄');

    await _pump(tester, width, const AppWordsLine(_words));
    expect(_lines(tester), ['전체 미용 · 홍길동 · 결제 완료 ·', '알림장 보냄']);
  });

  testWidgets('쉼표로 늘어놓은 묶음은 쉼표 뒤에서 줄이 바뀔 수 있다 — 낱말은 쪼개지지 않는다', (tester) async {
    // 가장 긴 낱말(`부분 미용 ·`)이 한 줄에 들어가는 폭부터 본다.
    for (var width = 80.0; width <= 200; width += 5) {
      await _pump(tester, width, const AppWordsLine(['목욕, 위생, 부분 미용', '홍길동']));
      final pieces = [
        for (final line in _lines(tester))
          ...line.split(RegExp('[·,]')).map((w) => w.trim()).where((w) => w.isNotEmpty),
      ];
      expect(pieces, ['목욕', '위생', '부분 미용', '홍길동'], reason: '폭 $width: ${_lines(tester)}');
    }
  });

  testWidgets('묶음 하나가 줄보다 길면 그 안에서 바뀐다 — 넘치지 않는다', (tester) async {
    await _pump(tester, 60, const AppWordsLine(['아주아주아주 긴 메뉴 이름 하나']));
    expect(tester.takeException(), isNull);
    expect(_lines(tester).length, greaterThan(1));
    expect(tester.getSize(find.byType(RichText)).width, lessThanOrEqualTo(60));
  });
}
