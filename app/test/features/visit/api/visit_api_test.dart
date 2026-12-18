// VisitApi 를 실제 네트워크 없이(FakeHttpClientAdapter) 검증한다 — 경로,
// 쿼리, 본문 모양, 응답 해석(특히 매장 시간대 시각).
import 'dart:convert';

import 'package:chagocnote/core/error/api_exception.dart';
import 'package:chagocnote/core/proxy/api_client.dart';
import 'package:chagocnote/core/storage/token_store.dart';
import 'package:chagocnote/features/visit/api/record_models.dart';
import 'package:chagocnote/features/visit/api/visit_api.dart';
import 'package:chagocnote/features/visit/api/visit_models.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/fake_http_client_adapter.dart';
import '../../../support/visit_fixtures.dart';

({VisitApi api, FakeHttpClientAdapter adapter}) _build(FakeHandler handle) {
  final adapter = FakeHttpClientAdapter(handle);
  final dio = Dio(BaseOptions())..httpClientAdapter = adapter;
  final refreshDio = Dio(BaseOptions())..httpClientAdapter = adapter;
  final store = MemoryTokenStore()..save(access: 'a', refresh: 'r');
  final client = ApiClient(tokenStore: store, dio: dio, refreshDio: refreshDio);
  return (api: VisitApi(client), adapter: adapter);
}

Map<String, dynamic> _json(List<int>? body) =>
    jsonDecode(utf8.decode(body!)) as Map<String, dynamic>;

void main() {
  group('ShopTime', () {
    test('매장 시간대의 벽시계를 그대로 쓰고 기기 시간대로 바꾸지 않는다', () {
      final t = ShopTime.parse('2026-10-02T23:50:00+09:00');

      expect(t.wall, DateTime(2026, 10, 2, 23, 50));
      expect(t.wall.isUtc, isFalse);
      expect(t.day, DateTime(2026, 10, 2));
      expect(t.iso, '2026-10-02T23:50:00+09:00');
    });

    test('초 아래 자리가 붙어도 읽는다', () {
      expect(
        ShopTime.parse('2026-09-23T10:03:12.123456+09:00').wall,
        DateTime(2026, 9, 23, 10, 3, 12),
      );
    });
  });

  test('하루 목록은 date 로 부르고 가족 묶음·상태별 수를 읽는다', () async {
    final s = _build(
      (options, body) => FakeResponse(
        statusCode: 200,
        data: dayJson(
          items: [
            dayItemJson(visitJson(), groupKey: 'g1', overlapping: true),
            dayItemJson(
              visitJson(visitId: 102, pet: visitPetJson(petId: 12, name: '보리')),
              groupKey: 'g1',
              hasRecord: true,
              cover: thumbUrl(51),
            ),
            dayItemJson(
              visitJson(visitId: 103, ownerOnly: true),
              groupKey: 'g2',
            ),
          ],
        ),
      ),
    );

    final day = await s.api.day(3, DateTime(2026, 10, 2));

    final request = s.adapter.requests.single;
    expect(request.path, '/v1/shops/3/visits');
    expect(request.queryParameters, {'date': '2026-10-02'});
    expect(day.counts.visitCount, 3);
    expect(day.items.map((i) => i.groupKey), ['g1', 'g1', 'g2']);
    expect(day.items.first.overlapping, isTrue);
    expect(day.items.first.visit.startsAt.wall, DateTime(2026, 10, 2, 14));
    expect(day.items.first.visit.endsAt.wall, DateTime(2026, 10, 2, 15, 30));
    expect(day.items.first.visit.menus.single.name, '목욕');
    expect(day.items.last.visit.pet, isNull);
    expect(day.items[1].hasRecord, isTrue);
    expect(day.items[1].cover, thumbUrl(51));
    expect(day.items.first.hasRecord, isFalse);
    expect(day.items.first.cover, isNull);
  });

  test('월 요약은 month=YYYY-MM 으로 부르고 날짜로 찾는다', () async {
    final s = _build(
      (options, body) => FakeResponse(
        statusCode: 200,
        data: calendarJson(
          days: {
            23: {
              'visit_count': 5,
              'completed_count': 1,
              'open_count': 4,
              'cover': thumbUrl(51),
              'covers': [thumbUrl(51), thumbUrl(52)],
            },
          },
          closedDays: {21},
          unresolvedTotal: 2,
          oldestUnresolvedDate: '2026-08-30',
        ),
      ),
    );

    final month = await s.api.calendar(3, DateTime(2026, 9, 23));

    expect(s.adapter.requests.single.queryParameters, {'month': '2026-09'});
    expect(month.days, hasLength(30));
    expect(month.dayOf(DateTime(2026, 9, 23))!.visitCount, 5);
    expect(month.dayOf(DateTime(2026, 9, 21))!.closedDay, isTrue);
    expect(month.unresolvedTotal, 2);
    expect(month.oldestUnresolvedDate, DateTime(2026, 8, 30));
    expect(month.dayOf(DateTime(2026, 9, 23))!.cover, thumbUrl(51));
    expect(month.dayOf(DateTime(2026, 9, 23))!.covers, [
      thumbUrl(51),
      thumbUrl(52),
    ]);
    expect(month.dayOf(DateTime(2026, 9, 21))!.cover, isNull);
    expect(month.dayOf(DateTime(2026, 9, 21))!.covers, isEmpty);
  });

  test('피드는 커서·아이를 싣고, 완료 시각·사진·메뉴·케어 메모·사진 수를 읽는다', () async {
    final s = _build(
      (options, body) => FakeResponse(
        statusCode: 200,
        data: feedJson(
          items: [
            feedItemJson(cover: thumbUrl(51), mediaCount: 3),
            feedItemJson(
              visitId: 102,
              ownerOnly: true,
              menus: const [],
              careNote: null,
            ),
          ],
          nextCursor: 'c2',
        ),
      ),
    );

    final first = await s.api.feed(3);
    final next = await s.api.feed(3, cursor: 'c2', petId: 11);

    expect(s.adapter.requests.first.path, '/v1/shops/3/visits/feed');
    expect(s.adapter.requests.first.queryParameters, <String, dynamic>{});
    expect(s.adapter.requests.last.queryParameters, {
      'cursor': 'c2',
      'pet_id': 11,
    });
    final item = first.items.first;
    expect(item.visitId, 101);
    expect(item.pet!.name, '두부');
    expect(item.completedAt.wall, DateTime(2026, 10, 2, 15, 30));
    expect(item.cover, thumbUrl(51));
    expect(item.menus, ['목욕']);
    expect(item.careNote, '귀 청소했어요');
    expect(item.mediaCount, 3);
    expect(first.items.last.pet, isNull);
    expect(first.items.last.careNote, isNull);
    expect(first.nextCursor, 'c2');
    expect(next.items, hasLength(2));
  });

  test('시간 칸은 소요를 싣고, 옮길 방문은 exclude 를 여러 번 붙인다', () async {
    final s = _build(
      (options, body) => FakeResponse(
        statusCode: 200,
        data: slotsJson(
          warnings: {
            14: ['overlap'],
          },
        ),
      ),
    );

    final slots = await s.api.slots(
      3,
      date: DateTime(2026, 10, 2),
      durationMinutes: 90,
      at: '14:10',
      exclude: [101, 102],
    );

    final uri = s.adapter.requests.single.uri;
    expect(uri.path, '/v1/shops/3/visits/slots');
    expect(uri.queryParametersAll, {
      'date': ['2026-10-02'],
      'duration': ['90'],
      'at': ['14:10'],
      'exclude': ['101', '102'],
    });
    expect(slots.slots.first.startsAt.wall, DateTime(2026, 10, 2, 10));
    expect(slots.slots[4].warnings, [VisitWarning.overlap]);
  });

  test('시간 칸은 at·exclude 가 없으면 보내지 않는다', () async {
    final s = _build(
      (options, body) => FakeResponse(statusCode: 200, data: slotsJson()),
    );

    await s.api.slots(3, date: DateTime(2026, 10, 2), durationMinutes: 120);

    expect(s.adapter.requests.single.queryParameters, {
      'date': '2026-10-02',
      'duration': 120,
    });
  });

  test('예약 등록은 받은 시각 문자열을 그대로 보내고 경고를 읽는다', () async {
    final s = _build(
      (options, body) => FakeResponse(
        statusCode: 201,
        data: savedJson([visitJson()], warnings: ['overlap']),
      ),
    );

    final saved = await s.api.register(
      3,
      const VisitRequest(
        customerId: 7,
        petIds: [11, 12],
        startsAt: '2026-10-02T14:00:00+09:00',
        durationMinutes: 90,
        menuIds: [1],
        memo: '발톱 짧게',
      ),
    );

    final request = s.adapter.requests.single;
    expect('${request.method} ${request.path}', 'POST /v1/shops/3/visits');
    expect(_json(s.adapter.lastBodyByPath['/v1/shops/3/visits']), {
      'customer_id': 7,
      'pet_ids': [11, 12],
      'starts_at': '2026-10-02T14:00:00+09:00',
      'duration_minutes': 90,
      'menu_ids': [1],
      'memo': '발톱 짧게',
      'walk_in': false,
    });
    expect(saved.warnings, [VisitWarning.overlap]);
    expect(saved.visits.single.visitId, 101);
  });

  test('지금 시작은 시각을 보내지 않는다', () async {
    final s = _build(
      (options, body) =>
          FakeResponse(statusCode: 201, data: savedJson([visitJson()])),
    );

    await s.api.register(
      3,
      const VisitRequest(
        customerId: 7,
        petIds: [],
        startsAt: null,
        durationMinutes: 60,
        menuIds: [],
        memo: null,
        walkIn: true,
      ),
    );

    final body = _json(s.adapter.lastBodyByPath['/v1/shops/3/visits']);
    expect(body.containsKey('starts_at'), isFalse);
    expect(body['walk_in'], isTrue);
  });

  test('상세는 묶음(자기 제외)·지난 방문·노쇼 횟수를 읽는다', () async {
    final s = _build(
      (options, body) => FakeResponse(
        statusCode: 200,
        data: visitDetailJson(group: [visitJson(visitId: 102)], noShowCount: 2),
      ),
    );

    final detail = await s.api.detail(3, 101);

    expect(s.adapter.requests.single.path, '/v1/shops/3/visits/101');
    expect(detail.group.single.visitId, 102);
    expect(detail.previousVisit!.startsAt.wall, DateTime(2026, 9, 2, 14));
    expect(detail.noShowCount, 2);
    expect(detail.visit.pet!.weightKg, 4.2);
  });

  test('수정은 PUT 으로 모든 칸을 보내고 방문 하나를 감싼다', () async {
    final s = _build(
      (options, body) => FakeResponse(
        statusCode: 200,
        data: {'visit': visitJson(), 'warnings': <String>[]},
      ),
    );

    final saved = await s.api.update(
      3,
      101,
      const VisitUpdate(
        startsAt: '2026-10-02T14:00:00+09:00',
        petId: null,
        durationMinutes: 60,
        menuIds: [],
        memo: null,
      ),
    );

    expect(s.adapter.requests.single.method, 'PUT');
    expect(_json(s.adapter.lastBodyByPath['/v1/shops/3/visits/101']), {
      'starts_at': '2026-10-02T14:00:00+09:00',
      'pet_id': null,
      'duration_minutes': 60,
      'menu_ids': <int>[],
      'memo': null,
    });
    expect(saved.visits.single.visitId, 101);
  });

  test('상태 전이는 묶음의 방문 ID 를 한 번에 보내고, 사유는 취소일 때만 싣는다', () async {
    final s = _build(
      (options, body) => FakeResponse(
        statusCode: 200,
        data: {
          'visits': [visitJson(status: 'canceled')],
        },
      ),
    );
    const path = '/v1/shops/3/visits/transitions';

    await s.api.transition(3, visitIds: [101, 102], action: VisitAction.start);
    expect(_json(s.adapter.lastBodyByPath[path]), {
      'visit_ids': [101, 102],
      'action': 'start',
    });

    final visits = await s.api.transition(
      3,
      visitIds: [101],
      action: VisitAction.cancel,
      cancelReason: CancelReason.shopReason,
    );
    expect(_json(s.adapter.lastBodyByPath[path]), {
      'visit_ids': [101],
      'action': 'cancel',
      'cancel_reason': 'shop_reason',
    });
    expect(visits.visits.single.status, VisitStatus.canceled);
    expect(visits.notice, isEmpty);
  });

  test('옮기기·다음 예약 초안', () async {
    final s = _build((options, body) {
      if (options.path.endsWith('/reschedule')) {
        return FakeResponse(statusCode: 200, data: savedJson([visitJson()]));
      }
      return FakeResponse(statusCode: 200, data: nextDraftJson());
    });

    await s.api.reschedule(
      3,
      visitIds: [101, 102],
      startsAt: '2026-10-03T11:00:00+09:00',
    );
    expect(_json(s.adapter.lastBodyByPath['/v1/shops/3/visits/reschedule']), {
      'visit_ids': [101, 102],
      'starts_at': '2026-10-03T11:00:00+09:00',
    });

    final draft = await s.api.nextDraft(3, 101);
    expect(s.adapter.requests.last.path, '/v1/shops/3/visits/101/next-draft');
    expect(draft.startsAt.wall, DateTime(2026, 10, 30, 14));
    expect(draft.petIds, [11]);
    expect(draft.intervalWeeks, 4);
  });

  test('일정 설정은 HH:MM 으로 읽고 그대로 보낸다', () async {
    final s = _build((options, body) {
      return FakeResponse(statusCode: 200, data: settingsJson());
    });

    final settings = await s.api.settings(3);
    expect(settings.opensAt, '10:00');
    expect(settings.closesAt, '19:00');
    expect(settings.closedWeekdays, [0]);

    await s.api.updateSettings(
      3,
      const VisitSettings(
        opensAt: '09:30',
        closesAt: '20:00',
        defaultDurationMinutes: 90,
        closedWeekdays: [0, 6],
      ),
    );
    expect(s.adapter.requests.last.method, 'PUT');
    expect(_json(s.adapter.lastBodyByPath['/v1/shops/3/visit-settings']), {
      'opens_at': '09:30',
      'closes_at': '20:00',
      'default_duration_minutes': 90,
      'closed_weekdays': [0, 6],
    });
  });

  test('임시 휴무 조회·추가·삭제', () async {
    final s = _build((options, body) {
      switch ('${options.method} ${options.path}') {
        case 'GET /v1/shops/3/closed-dates':
          return FakeResponse(
            statusCode: 200,
            data: {
              'items': [
                {'date': '2026-10-09', 'note': '한글날'},
              ],
            },
          );
        case 'POST /v1/shops/3/closed-dates':
          return FakeResponse(
            statusCode: 200,
            data: {'date': '2026-10-09', 'note': null},
          );
        case 'DELETE /v1/shops/3/closed-dates/2026-10-09':
          return const FakeResponse(statusCode: 204);
      }
      fail('예상하지 못한 요청: ${options.method} ${options.path}');
    });

    final list = await s.api.closedDates(
      3,
      from: DateTime(2026, 10, 1),
      to: DateTime(2026, 12, 31),
    );
    expect(s.adapter.requests.last.queryParameters, {
      'from': '2026-10-01',
      'to': '2026-12-31',
    });
    expect(list.single.date, DateTime(2026, 10, 9));
    expect(list.single.note, '한글날');

    await s.api.addClosedDate(3, DateTime(2026, 10, 9));
    expect(_json(s.adapter.lastBodyByPath['/v1/shops/3/closed-dates']), {
      'date': '2026-10-09',
      'note': null,
    });

    await s.api.deleteClosedDate(3, DateTime(2026, 10, 9));
    expect(s.adapter.requests.last.method, 'DELETE');
  });

  test('메뉴표 조회·추가·수정·보관', () async {
    final s = _build((options, body) {
      if (options.method == 'GET') {
        return FakeResponse(
          statusCode: 200,
          data: {
            'items': [
              ...defaultMenusJson(),
              menuJson(menuId: 9, name: '발톱', price: 5000),
            ],
          },
        );
      }
      return FakeResponse(statusCode: 200, data: menuJson(menuId: 9));
    });

    final menus = await s.api.menus(3);
    expect(s.adapter.requests.last.queryParameters, {
      'include_archived': false,
    });
    expect(menus.map((m) => m.name), [
      '목욕',
      '위생',
      '부분 미용',
      '전체 미용',
      '스포팅',
      '발톱',
    ]);
    expect(menus.map((m) => m.price), [null, null, null, null, null, 5000]);

    await s.api.createMenu(3, name: '발톱');
    expect(_json(s.adapter.lastBodyByPath['/v1/shops/3/menus']), {
      'name': '발톱',
      'default_duration_minutes': null,
      'price': null,
    });

    await s.api.createMenu(3, name: '발톱', price: 5000);
    expect(_json(s.adapter.lastBodyByPath['/v1/shops/3/menus'])['price'], 5000);

    await s.api.updateMenu(
      3,
      9,
      name: '발톱 정리',
      defaultDurationMinutes: 20,
      sortOrder: 6,
      price: 7000,
    );
    expect(_json(s.adapter.lastBodyByPath['/v1/shops/3/menus/9']), {
      'name': '발톱 정리',
      'default_duration_minutes': 20,
      'sort_order': 6,
      'price': 7000,
    });

    await s.api.archiveMenu(3, 9);
    expect(
      '${s.adapter.requests.last.method} ${s.adapter.requests.last.path}',
      'POST /v1/shops/3/menus/9/archive',
    );
  });

  test('카톡 초안은 text 를 본문으로 보내고 날짜·시간·후보·짐작을 읽는다', () async {
    final s = _build(
      (options, body) => FakeResponse(
        statusCode: 200,
        data: visitDraftJson(
          time: '14:30',
          menuIds: [1, 3],
          guessedTime: true,
          candidates: [
            draftCandidateJson(),
            draftCandidateJson(
              customerId: 8,
              name: '김민지',
              pets: [draftPetJson(petId: 21, name: '콩이')],
              matchedPetIds: [],
            ),
          ],
        ),
      ),
    );

    final draft = await s.api.parseDraft(3, '내일 2시반 두부 목욕이랑 부분미용');
    expect(s.adapter.requests.last.path, '/v1/shops/3/visit-drafts');
    expect(_json(s.adapter.lastBodyByPath['/v1/shops/3/visit-drafts']), {
      'text': '내일 2시반 두부 목욕이랑 부분미용',
    });
    expect(draft.date, DateTime(2026, 10, 2));
    expect(draft.time, '14:30');
    expect(draft.petIds, [11]);
    expect(draft.menuIds, [1, 3]);
    expect(draft.guessed.time, isTrue);
    expect(draft.guessed.date, isFalse);
    expect(draft.candidates.map((c) => c.customerId), [7, 8]);
    expect(draft.candidates.first.phoneMasked, '010-12··-5678');
    expect(draft.candidates.first.pets.single.name, '두부');
    expect(draft.candidates.last.matchedPetIds, isEmpty);
  });

  test('카톡 초안의 날짜·시간·후보는 비어 있을 수 있다', () async {
    final s = _build(
      (options, body) => FakeResponse(
        statusCode: 200,
        data: visitDraftJson(
          date: null,
          time: null,
          candidates: [],
          petIds: [],
          menuIds: [],
        ),
      ),
    );

    final draft = await s.api.parseDraft(3, '안녕하세요');
    expect(draft.date, isNull);
    expect(draft.time, isNull);
    expect(draft.candidates, isEmpty);
    expect(draft.petIds, isEmpty);
    expect(draft.menuIds, isEmpty);
  });

  test('서버 오류는 코드 그대로 ApiException 이 된다', () async {
    final s = _build(
      (options, body) => const FakeResponse(
        statusCode: 409,
        data: {'code': 'VISIT_DUPLICATE', 'message': '이미 있습니다'},
      ),
    );

    await expectLater(
      s.api.register(
        3,
        const VisitRequest(
          customerId: 7,
          petIds: [11],
          startsAt: '2026-10-02T14:00:00+09:00',
          durationMinutes: 90,
          menuIds: [],
          memo: null,
        ),
      ),
      throwsA(
        isA<ApiException>().having((e) => e.code, 'code', 'VISIT_DUPLICATE'),
      ),
    );
  });

  group('미용 기록', () {
    test('상세는 기록을 읽는다 — 몸무게·메모·결제·항목·사진·버전', () async {
      final s = _build(
        (options, body) => FakeResponse(
          statusCode: 200,
          data: visitDetailJson(
            record: recordJson(
              weightKg: 4.2,
              careNote: '발바닥 각질',
              internalNote: '예민함',
              paymentMethod: 'transfer',
              totalAmount: 50000,
              items: [
                {'menu_id': 4, 'name': '전체 미용', 'amount': 55000},
              ],
              media: [
                recordMediaJson(mediaId: 51),
                recordMediaJson(mediaId: 52, phase: 'after'),
              ],
              version: 3,
            ),
          ),
        ),
      );

      final record = (await s.api.detail(3, 101)).record!;

      expect(record.weightKg, 4.2);
      expect((record.careNote, record.internalNote), ('발바닥 각질', '예민함'));
      expect(record.paymentMethod, PaymentMethod.transfer);
      expect(record.totalAmount, 50000);
      expect(record.items.single.amount, 55000);
      expect(record.media.map((m) => (m.mediaId, m.phase)), [
        (51, MediaPhase.before),
        (52, MediaPhase.after),
      ]);
      expect(record.media.first.kind, MediaKind.photo);
      expect(record.version, 3);
    });

    test('기록이 없으면 null 이다', () async {
      final s = _build(
        (options, body) =>
            FakeResponse(statusCode: 200, data: visitDetailJson()),
      );

      expect((await s.api.detail(3, 101)).record, isNull);
    });

    test('전체 교체는 읽은 버전과 칸 전부를 보낸다 — 기록이 없었으면 버전을 빼고 보낸다', () async {
      final s = _build(
        (options, body) =>
            FakeResponse(statusCode: 200, data: recordJson(version: 1)),
      );

      final saved = await s.api.putRecord(
        3,
        101,
        const RecordInput(
          version: null,
          weightKg: 4.2,
          careNote: '발바닥 각질',
          internalNote: null,
          paymentMethod: PaymentMethod.card,
          totalAmount: 50000,
          items: [(menuId: 4, amount: 55000)],
          media: [
            MediaPlacement(mediaId: 51, phase: MediaPhase.before, sortOrder: 0),
          ],
        ),
      );

      expect(
        '${s.adapter.requests.last.method} ${s.adapter.requests.last.path}',
        'PUT /v1/shops/3/visits/101/record',
      );
      expect(_json(s.adapter.lastBodyByPath['/v1/shops/3/visits/101/record']), {
        'weight_kg': 4.2,
        'care_note': '발바닥 각질',
        'internal_note': null,
        'payment_method': 'card',
        'total_amount': 50000,
        'items': [
          {'menu_id': 4, 'amount': 55000},
        ],
        'media': [
          {'media_id': 51, 'phase': 'before', 'sort_order': 0},
        ],
      });
      expect(saved.version, 1);

      await s.api.putRecord(
        3,
        101,
        const RecordInput(
          version: 1,
          weightKg: null,
          careNote: null,
          internalNote: null,
          paymentMethod: null,
          totalAmount: null,
          items: [],
          media: [],
        ),
      );
      expect(
        _json(
          s.adapter.lastBodyByPath['/v1/shops/3/visits/101/record'],
        )['version'],
        1,
      );
    });

    test('덧붙이기는 사진 하나와 전/후를 보내고, 삭제는 DELETE 다', () async {
      final s = _build(
        (options, body) => options.method == 'DELETE'
            ? const FakeResponse(statusCode: 204)
            : FakeResponse(
                statusCode: 200,
                data: recordJson(media: [recordMediaJson(phase: 'after')]),
              ),
      );

      final record = await s.api.appendRecordMedia(
        3,
        101,
        mediaId: 51,
        phase: MediaPhase.after,
      );
      expect(
        _json(s.adapter.lastBodyByPath['/v1/shops/3/visits/101/record/media']),
        {'media_id': 51, 'phase': 'after'},
      );
      expect(record.media.single.phase, MediaPhase.after);

      await s.api.deleteRecord(3, 101);
      expect(
        '${s.adapter.requests.last.method} ${s.adapter.requests.last.path}',
        'DELETE /v1/shops/3/visits/101/record',
      );
    });
  });

  test('확인할 것 미리 보기는 보호자·아이들·날짜로 묻고 pet_ids 를 되풀이한다', () async {
    final s = _build(
      (options, body) => FakeResponse(
        statusCode: 200,
        data: checksPreviewJson(
          customer: [
            checkJson('no_show', detail: {'count': 2}),
          ],
          pets: {
            11: [checkJson('first_visit', scope: 'pet')],
            12: [],
          },
        ),
      ),
    );

    final preview = await s.api.checks(
      3,
      customerId: 7,
      petIds: [11, 12],
      date: DateTime(2026, 11, 20),
    );

    final request = s.adapter.requests.single;
    expect(request.path, '/v1/shops/3/visit-checks');
    expect(request.uri.queryParametersAll, {
      'customer_id': ['7'],
      'pet_ids': ['11', '12'],
      'date': ['2026-11-20'],
    });
    expect(preview.customer.single.count, 2);
    expect(preview.pets.map((p) => p.petId), [11, 12]);
  });

  test('보호자만의 방문은 pet_ids 없이 묻는다', () async {
    final s = _build(
      (options, body) =>
          FakeResponse(statusCode: 200, data: checksPreviewJson()),
    );

    await s.api.checks(3, customerId: 7, petIds: [], date: DateTime(2026, 11, 20));

    expect(
      s.adapter.requests.single.uri.queryParametersAll.containsKey('pet_ids'),
      isFalse,
    );
  });
}
