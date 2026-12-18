// 값을 자리로 나눈 네 화면 — 내용이 꽉 찬 자료로 좁은 폰·큰 글자에서 넘치지 않는지 본다.
// 그림은 tool/shoot_text_scales.sh 가 build/screens/scale/ 에 남긴다. 이름·번호는 전부 가짜다.
import 'package:chagocnote/core/router/screen_keys.dart';
import 'package:chagocnote/core/storage/prefs_store.dart';
import 'package:chagocnote/core/time/today_provider.dart';
import 'package:chagocnote/design/app_theme.dart';
import 'package:chagocnote/design/text_scale_limit.dart';
import 'package:chagocnote/design/tokens/app_colors.dart';
import 'package:chagocnote/design/tokens/app_spacing.dart';
import 'package:chagocnote/design/widgets/app_button.dart';
import 'package:chagocnote/design/widgets/pressable.dart';
import 'package:chagocnote/features/customer/api/customer_models.dart';
import 'package:chagocnote/features/customer/screens/family_card_view.dart';
import 'package:chagocnote/features/customer/state/customer_view_mode.dart';
import 'package:chagocnote/l10n/app_strings.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/customer_fixtures.dart';
import '../../../support/customer_test_app.dart';
import '../../../support/fake_http_client_adapter.dart';
import '../../../support/scale_shots.dart';
import '../../../support/visit_fixtures.dart';
import '../../../support/visit_test_backend.dart';

final _today = [todayProvider.overrideWithValue(DateTime(2026, 10, 2))];

Map<String, dynamic> _v(
  int id,
  String start, {
  required String pet,
  required String owner,
  required List<String> menus,
  int minutes = 60,
  String status = 'reserved',
}) => visitJson(
  visitId: id,
  date: '2026-10-02',
  start: start,
  durationMinutes: minutes,
  status: status,
  pet: visitPetJson(petId: id, name: pet),
  customer: visitCustomerJson(customerId: id, name: owner),
  menus: [for (final m in menus) menuBriefJson(name: m)],
);

/// 끝낸 일이 둘·셋인 방문, 가족 둘의 묶음(상태가 섞임), 남은 일이 여럿인 예약, 긴 이름, 30분 예약, 취소.
final _dayItems = [
  dayItemJson(
    _v(1, '10:00', pet: '콩이', owner: '김민지', menus: ['전체 미용'], minutes: 90, status: 'completed'),
    marks: ['paid', 'report_sent'],
  ),
  dayItemJson(
    _v(2, '11:30', pet: '두부', owner: '이수진', menus: ['목욕', '위생'], status: 'completed'),
    groupKey: 'duo',
    marks: ['paid'],
  ),
  dayItemJson(
    _v(3, '11:30', pet: '보리', owner: '이수진', menus: ['목욕', '위생'], status: 'in_progress'),
    groupKey: 'duo',
  ),
  dayItemJson(
    _v(4, '13:00', pet: '몽이', owner: '박하늘', menus: ['전체 미용', '발톱', '귀 청소'], minutes: 120),
    overlapping: true,
    customerCheckCount: 1,
    petCheckCount: 1,
    marks: ['deposit_received'],
  ),
  dayItemJson(
    _v(5, '14:00', pet: '프린세스코코', owner: '남궁유리나', menus: ['가위컷']),
    overlapping: true,
    unresolved: true,
  ),
  dayItemJson(
    _v(6, '15:30', pet: '초코', owner: '최유리', menus: ['발톱'], minutes: 30, status: 'completed'),
    marks: ['paid', 'report_sent', 'pass_used'],
  ),
  dayItemJson(_v(7, '16:30', pet: '나비', owner: '정다운', menus: ['목욕'], status: 'canceled')),
];

VisitTestBackend _dayBackend() => VisitTestBackend({
  'GET /v1/shops/3/visits': (o, b) => FakeResponse(
    statusCode: 200,
    data: dayJson(items: _dayItems, closedDay: true, unpaid: 1, reportUnsent: 2),
  ),
});

final _families = [
  familyJson(
    pets: [
      petSummaryJson(petId: 11, name: '콩이', hasConditions: true),
      petSummaryJson(petId: 12, name: '두부', breed: '푸들', ageLabel: '3살'),
    ],
  ),
  familyJson(
    customerId: 8,
    name: '박서준',
    phoneMasked: '010-98··-1122',
    caution: true,
    pets: [petSummaryJson(petId: 13, name: '초코', breed: '비숑 프리제', ageLabel: '7살', resting: true)],
  ),
  familyJson(
    customerId: 9,
    name: '아주아주긴이름을가진보호자',
    phoneMasked: '010-33··-4455',
    caution: true,
    pets: [petSummaryJson(petId: 14, name: '프린세스코코', breed: '코튼 드 툴레아', ageLabel: '11개월')],
  ),
];

Future<CustomerTestSetup> _setup(FakeHandler backend) async {
  final setup = CustomerTestSetup(backend, overrides: _today);
  addTearDown(setup.container.dispose);
  return setup;
}

void main() {
  layoutShots('value-day', ScreenKeys.day, height: 1060, (tester) async {
    final setup = await _setup(_dayBackend().call);
    await pushOnHome<Object?>(tester, setup, '/visits/day/2026-10-02');
  });

  layoutShots('value-day-timeline', ScreenKeys.day, height: 900, (tester) async {
    final setup = await _setup(_dayBackend().call);
    await setup.prefs.write(PrefsKeys.dayViewMode, 'timeline');
    await pushOnHome<Object?>(tester, setup, '/visits/day/2026-10-02');
  });

  // 겹친 예약만 — 칸이 둘·셋으로 갈려 좁아져도 겹침이 남는지 본다(30분 칸, 한 시간 칸, 두 시간 칸).
  layoutShots(
    'value-day-overlap',
    ScreenKeys.day,
    height: 760,
    // 겹침은 놓치면 안 되는 경고다 — 칸이 아무리 좁아도 일곱 칸 모두 왼쪽에 굵은 잉크색 줄이 있고,
    // 화면 읽기는 '겹침'을 읽는다. 글이 들어갈 자리가 있는 칸에는 '겹침' 글도 보인다 — 폭 320 의
    // 30분 칸 둘은 이름을 남기려고 글을 뺀다(2026-12-18 사용자 결정).
    check: (tester, size) {
      final bars = find.byWidgetPredicate(
        (w) =>
            w is Container &&
            w.foregroundDecoration is BoxDecoration &&
            ((w.foregroundDecoration! as BoxDecoration).border as Border?)?.left ==
                const BorderSide(color: AppColors.ink, width: 4),
      );
      expect(bars, findsNWidgets(7));
      expect(
        find.byWidgetPredicate(
          (w) => w is Pressable && (w.semanticLabel ?? '').endsWith(', ${AppStrings.markOverlapShort}'),
        ),
        findsNWidgets(7),
      );
      expect(find.textContaining(AppStrings.markOverlapShort), findsNWidgets(size.startsWith('narrow') ? 5 : 7));
    },
    (tester) async {
      Map<String, dynamic> item(int id, String start, String pet, String owner, int minutes, {String status = 'reserved', List<String>? marks, int checks = 0}) =>
          dayItemJson(
            _v(id, start, pet: pet, owner: owner, menus: ['전체 미용'], minutes: minutes, status: status),
            overlapping: true,
            customerCheckCount: checks,
            marks: marks,
          );
      final backend = VisitTestBackend({
        'GET /v1/shops/3/visits': (o, b) => FakeResponse(
          statusCode: 200,
          data: dayJson(
            items: [
              item(1, '10:00', '콩이', '김민지', 30),
              item(2, '10:00', '두부', '이수진', 30),
              item(3, '11:00', '몽이', '박하늘', 60, status: 'completed', marks: ['paid', 'report_sent']),
              item(4, '11:00', '보리', '최유리', 60, checks: 2),
              item(5, '11:30', '프린세스코코', '남궁유리나', 60),
              item(6, '13:00', '초코', '정다운', 120, status: 'completed', marks: ['paid', 'report_sent', 'pass_used'], checks: 1),
              item(7, '13:30', '나비', '한서윤', 60, status: 'in_progress'),
            ],
          ),
        ),
      });
      final setup = await _setup(backend.call);
      await setup.prefs.write(PrefsKeys.dayViewMode, 'timeline');
      await pushOnHome<Object?>(tester, setup, '/visits/day/2026-10-02');
    },
  );

  layoutShots('value-visit', ScreenKeys.visitDetail, height: 1500, (tester) async {
    final backend = VisitTestBackend({
      'GET /v1/shops/3/visits/101': (o, b) => FakeResponse(
        statusCode: 200,
        data: visitDetailJson(
          visit: visitJson(status: 'completed', menus: [menuBriefJson(name: '전체 미용'), menuBriefJson(menuId: 2, name: '발톱')]),
          noShowCount: 1,
          marks: ['paid', 'report_sent'],
          report: reportLinkJson(live: true, firstViewedAt: '2026-10-01T09:05:00+09:00'),
          record: recordJson(
            weightKg: 4.2,
            totalAmount: 63000,
            paymentMethod: 'card',
            careNote: '드라이할 때 조금 긴장했지만 끝까지 잘 참아 줬어요.',
            items: [
              {'menu_id': 1, 'name': '전체 미용', 'amount': 55000},
              {'menu_id': 2, 'name': '발톱', 'amount': 8000},
            ],
            training: trainingJson(programId: 1, programTitle: '입질 없는 미용', sessionNo: 4, goal: '발 만지기', tension: 2),
          ),
        ),
      ),
      'GET /v1/shops/3/visits/101/notifications': (o, b) => FakeResponse(
        statusCode: 200,
        data: {
          'items': [
            notificationMessageJson(messageId: 3, kind: 'next_visit', status: 'failed', errorKind: 'permanent', shareText: 'S'),
            notificationMessageJson(messageId: 2, kind: 'reminder', scheduledAt: '2026-10-01T18:00:00+09:00', sentAt: '2026-10-01T18:00:00+09:00'),
            notificationMessageJson(sentAt: '2026-10-02T14:02:00+09:00'),
          ],
        },
      ),
    });
    final setup = await _setup(backend.call);
    await pushOnHome<Object?>(tester, setup, '/visits/101');
  });

  // 고객 목록은 가족 카드만 띄운다 — 맨 위의 정렬 줄은 여기서 보지 않는다.
  const cards = Key('family-cards');
  for (final mode in CustomerViewMode.values) {
    layoutShots('value-families-${mode.name}', cards, height: mode == CustomerViewMode.list ? 360 : 720, (tester) async {
      final setup = await _setup(VisitTestBackend().call);
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: setup.container,
          child: MaterialApp(
            theme: appTheme(),
            builder: (context, child) => limitTextScale(context, child!),
            home: Scaffold(
              key: cards,
              body: AppBackground(
                child: ListView(
                  padding: const EdgeInsets.all(AppSpacing.lg),
                  children: [
                    for (final json in _families)
                      Padding(
                        padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                        child: FamilyCardView(card: FamilyCard.fromJson(json), mode: mode),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
      await settle(tester);
    });
  }

  for (final bucket in ['due', 'soon']) {
    layoutShots(
      'value-revisits-$bucket',
      ScreenKeys.revisits,
      height: 420,
      // 단추 둘은 자리가 있으면 줄의 오른쪽에, 모자랄 때만 아랫줄의 오른쪽 끝에 놓인다(2026-12-18 사용자 결정).
      check: (tester, size) {
        final name = tester.getRect(find.text('보리'));
        final line = tester.getRect(find.textContaining('4주마다'));
        final book = tester.getRect(find.widgetWithText(AppButton, AppStrings.revisitBook).first);
        final nudge = tester.getRect(find.widgetWithText(AppButton, AppStrings.revisitNudge).first);
        if (size == 'normal') {
          expect(book.center.dy, inInclusiveRange(name.top, line.bottom));
        } else {
          expect(book.top, greaterThanOrEqualTo(line.bottom));
        }
        expect(nudge.right, closeTo(tester.getSize(find.byKey(ScreenKeys.revisits)).width - AppSpacing.lg, 1));
        // 어림한 까닭은 줄 아래에 따로 있고 단추와 자리를 다투지 않는다.
        expect(find.text(AppStrings.revisitEstimatedNote), findsOneWidget);
      },
      (tester) async {
        final items = [
          revisitItemJson(petId: 101, name: '보리', cycleWeeks: 4, dueDate: bucket == 'due' ? '2026-09-29' : '2026-10-05'),
          revisitItemJson(
            petId: 102,
            name: '두부',
            cycleSource: 'none',
            estimated: true,
            lastVisitDate: '2026-08-28',
            dueDate: '2026-09-25',
            nudgedOn: '2026-10-02',
          ),
          revisitItemJson(petId: 103, name: '프린세스코코', cycleWeeks: 10, dueDate: bucket == 'due' ? '2026-05-20' : '2026-10-02'),
        ];
        final backend = VisitTestBackend({
          'GET /v1/shops/3/revisits/counts': (o, b) => const FakeResponse(statusCode: 200, data: {'soon': 3, 'due': 3}),
          'GET /v1/shops/3/revisits': (o, b) => FakeResponse(statusCode: 200, data: revisitPageJson(items: items)),
          'GET /v1/shops/3/revisit-settings': (o, b) => FakeResponse(statusCode: 200, data: revisitSettingsJson()),
        });
        final setup = await _setup(backend.call);
        await pushOnHome<Object?>(tester, setup, '/revisits?bucket=$bucket');
      },
    );
  }
}
