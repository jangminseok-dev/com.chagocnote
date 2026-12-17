import 'package:chagocnote/design/app_theme.dart';
import 'package:chagocnote/features/visit/api/report_models.dart';
import 'package:chagocnote/features/visit/screens/report_training_part.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

const _all = ReportTraining(
  program: '기초 복종 3주차',
  goal: ReportTrainingLine(label: '오늘의 목표', text: '앉아 기다리기'),
  activities: ReportTrainingList(label: '오늘 한 교육', items: ['매트', '욕조']),
  tension: ReportTrainingLevel(label: '긴장 정도', level: 2, name: '긴장'),
  reactions: ReportTrainingReactions(
    label: '상황별 긴장 정도',
    items: [
      ReportTrainingLevel(label: '드라이기', level: 3, name: '불안'),
      ReportTrainingLevel(label: '발 만지기', level: 1, name: '편안'),
    ],
  ),
  stopped: ReportTrainingLine(label: '멈춤', text: '아이가 싫어해서 멈췄어요'),
  homework: ReportTrainingLine(label: '집에서 해 볼 것', text: '첫째 줄\n둘째 줄'),
  extras: [ReportExtra(label: '간식', value: '3개')],
);

Future<void> _pump(
  WidgetTester tester,
  ReportTrainingPart part, {
  double width = 390,
}) async {
  tester.view.physicalSize = Size(width, 1600);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(
    MaterialApp(
      theme: appTheme(),
      home: Scaffold(body: SingleChildScrollView(child: part)),
    ),
  );
}

Finder _line(String name) => find.byKey(ValueKey('report-line-$name'));

void main() {
  testWidgets('여덟 줄의 세로 차례는 웹과 같다', (tester) async {
    await _pump(tester, const ReportTrainingPart(training: _all, extras: []));
    const order = [
      'program',
      'goal',
      'activities',
      'tension',
      'reactions',
      'stopped',
      'homework',
      'extras',
    ];
    final tops = [for (final n in order) tester.getTopLeft(_line(n)).dy];
    expect(tops, orderedEquals([...tops]..sort()));
    expect(tops.toSet().length, order.length);
    expect(find.text('오늘의 교육'), findsOneWidget);
  });

  testWidgets('한 교육은 쉼표로 이은 글 하나이고 칩이 아니다', (tester) async {
    await _pump(tester, const ReportTrainingPart(training: _all, extras: []));
    expect(find.text('매트, 욕조'), findsOneWidget);
    expect(find.text('매트'), findsNothing);
  });

  testWidgets('긴장 정도는 "수 이름", 상황별은 이름 아래 줄마다 "상황 수 이름"이다', (tester) async {
    await _pump(tester, const ReportTrainingPart(training: _all, extras: []));
    expect(find.text('2 긴장'), findsOneWidget);
    expect(find.text('상황별 긴장 정도'), findsOneWidget);
    expect(find.text('드라이기'), findsOneWidget);
    expect(find.text('3 불안'), findsOneWidget);
    expect(find.text('발 만지기'), findsOneWidget);
    expect(find.text('1 편안'), findsOneWidget);
    expect(
      tester.getTopLeft(find.text('상황별 긴장 정도')).dy,
      lessThan(tester.getTopLeft(find.text('드라이기')).dy),
    );
  });

  testWidgets('집에서 해 볼 것의 줄바꿈이 남는다', (tester) async {
    await _pump(tester, const ReportTrainingPart(training: _all, extras: []));
    expect(find.text('첫째 줄\n둘째 줄'), findsOneWidget);
  });

  testWidgets('training 도 extras 도 없으면 아무것도 그리지 않는다', (tester) async {
    await _pump(tester, const ReportTrainingPart(training: null, extras: []));
    expect(find.byType(Card), findsNothing);
    expect(find.text('오늘의 교육'), findsNothing);
    expect(tester.getSize(find.byType(ReportTrainingPart)), Size.zero);
  });

  testWidgets('extras 만 있으면 제목 없이 매장 칸 카드만 있다', (tester) async {
    await _pump(
      tester,
      const ReportTrainingPart(
        training: null,
        extras: [ReportExtra(label: '샴푸', value: '순한 것')],
      ),
    );
    expect(find.byKey(const ValueKey('report-section-extras')), findsOneWidget);
    expect(find.byKey(const ValueKey('report-section-training')), findsNothing);
    expect(find.text('오늘의 교육'), findsNothing);
    expect(find.text('샴푸'), findsOneWidget);
    expect(find.text('순한 것'), findsOneWidget);
  });

  testWidgets('줄이 없는 칸은 그리지 않는다', (tester) async {
    await _pump(
      tester,
      const ReportTrainingPart(
        training: ReportTraining(program: '한 줄'),
        extras: [],
      ),
    );
    expect(_line('program'), findsOneWidget);
    expect(_line('goal'), findsNothing);
    expect(_line('extras'), findsNothing);
  });

  testWidgets('폭 320 에서 30자 이름·200자 값이 넘치지 않는다', (tester) async {
    final name = '가' * 30;
    final value = '나' * 200;
    await _pump(
      tester,
      ReportTrainingPart(
        training: ReportTraining(
          goal: ReportTrainingLine(label: name, text: value),
          tension: ReportTrainingLevel(label: name, level: 5, name: name),
          extras: [ReportExtra(label: name, value: value)],
        ),
        extras: [ReportExtra(label: name, value: value)],
      ),
      width: 320,
    );
    expect(tester.takeException(), isNull);
  });
}
