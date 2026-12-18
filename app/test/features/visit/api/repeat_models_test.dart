// 반복 예약(⑭)의 모델과 API — 서버 모양 그대로 읽고, 예전 요청과 글자까지 같은 바디를 보낸다.
import 'dart:convert';

import 'package:chagocnote/core/error/api_exception.dart';
import 'package:chagocnote/core/proxy/api_client.dart';
import 'package:chagocnote/core/storage/token_store.dart';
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

Map<String, dynamic> _json(List<int>? body) => jsonDecode(utf8.decode(body!)) as Map<String, dynamic>;

VisitRequest _request({RepeatPlan? repeat}) => VisitRequest(
  customerId: 7,
  petIds: const [11],
  startsAt: '2026-10-02T14:00:00+09:00',
  durationMinutes: 90,
  menuIds: const [1],
  memo: null,
  repeat: repeat,
);

void main() {
  test('기본값과 미리 보기를 서버 모양 그대로 읽는다 — 모르는 근거는 매장이다', () {
    final d = RepeatDefaults.fromJson(repeatDefaultsJson(intervalWeeks: 5, source: 'cycle', petId: 11, cycleWeeks: 5));
    expect((d.intervalWeeks, d.source, d.petId, d.cycleWeeks, d.count), (5, RepeatSource.cycle, 11, 5, 6));
    expect(RepeatDefaults.fromJson(repeatDefaultsJson(source: 'fallback')).source, RepeatSource.shop);

    final p = RepeatPreview.fromJson(
      repeatPreviewJson(weeks: 1, count: 3, warnings: {2: ['closed_day']}, taken: {3}),
    );
    expect(p.occurrences.map((o) => o.index), [1, 2, 3]);
    expect(p.occurrences[1].startsAt.wall, DateTime(2026, 10, 9, 14));
    expect(p.occurrences[1].warnings, ['closed_day']);
    expect(p.occurrences[2].taken, isTrue);
    expect(p.beyondHorizon, 0);
  });

  test('반복이 없으면 등록 바디에 repeat 키가 없고, 있으면 뺀 번호를 차례대로 싣는다', () {
    expect(_request().toJson().containsKey('repeat'), isFalse);
    expect(
      _request(repeat: const RepeatPlan(intervalWeeks: 4, count: 6, skip: {3, 1})).toJson()['repeat'],
      {'interval_weeks': 4, 'count': 6, 'skip': [1, 3]},
    );
  });

  test('상세의 묶음과 초안의 새 칸 — 없거나 깨졌으면 null(예전 응답)', () {
    final detail = VisitDetail.fromJson(visitDetailJson(series: seriesBriefJson(position: 6)));
    expect((detail.series!.id, detail.series!.position, detail.series!.total, detail.series!.isLast), (31, 6, 6, true));
    expect(VisitDetail.fromJson(visitDetailJson()).series, isNull);
    expect(VisitDetail.fromJson(visitDetailJson(series: {'id': 'x'})).series, isNull);

    final old = NextVisitDraft.fromJson(nextDraftJson());
    expect((old.upcomingStartsAt, old.repeat), (null, null));
    final draft = NextVisitDraft.fromJson(
      nextDraftJson(
        upcomingStartsAt: '2026-12-18T14:00:00+09:00',
        repeat: {'interval_weeks': 4, 'count': 6, 'starts_at': '2026-11-27T14:00:00+09:00'},
      ),
    );
    expect(draft.upcomingStartsAt!.wall, DateTime(2026, 12, 18, 14));
    expect((draft.repeat!.intervalWeeks, draft.repeat!.count, draft.repeat!.startsAt.wall), (4, 6, DateTime(2026, 11, 27, 14)));
  });

  test('걸린 회차는 details.conflicts 에서 읽고 모양이 깨진 줄만 버린다', () {
    final error = ApiException.fromResponseData(
      statusCode: 409,
      data: seriesConflictJson([
        conflictJson(103, '2026-10-30T14:00:00+09:00'),
        {'visit_id': 'x'},
        conflictJson(104, '2026-11-06T14:00:00+09:00', reason: 'out_of_range', petId: null),
      ]),
    );
    final conflicts = seriesConflictsOf(error);
    expect(conflicts.map((c) => (c.visitId, c.petId, c.reason)), [(103, 11, 'taken'), (104, null, 'out_of_range')]);
    expect(conflicts.first.startsAt.wall, DateTime(2026, 10, 30, 14));
    expect(seriesConflictsOf(ApiException(statusCode: 409, code: 'VISIT_DUPLICATE', message: '')), isEmpty);
    expect(seriesConflictsOf(StateError('x')), isEmpty);
  });

  test('이 예약만이면 범위 칸을 싣지 않고, 이후 전부면 scope·family·skip 을 싣는다', () async {
    final s = _build((options, body) {
      return switch (options.path) {
        '/v1/shops/3/visits/transitions' => FakeResponse(
          statusCode: 200,
          data: {
            'visits': [visitJson(status: 'canceled')],
            'notice': [
              {'kind': 'series_cancel', 'text': '취소 안내 글'},
              {'kind': 'x'},
            ],
          },
        ),
        '/v1/shops/3/visits/reschedule' => FakeResponse(statusCode: 200, data: {...savedJson([visitJson()]), 'notice': []}),
        _ => FakeResponse(
          statusCode: 200,
          data: {'visit': visitJson(), 'warnings': <String>[], 'notice': [{'kind': 'series_change', 'text': '바뀐 글'}]},
        ),
      };
    });

    final canceled = await s.api.transition(
      3,
      visitIds: [101],
      action: VisitAction.cancel,
      cancelReason: CancelReason.shopReason,
      scope: SeriesScope.following,
      family: false,
    );
    expect(_json(s.adapter.lastBodyByPath['/v1/shops/3/visits/transitions']), {
      'visit_ids': [101],
      'action': 'cancel',
      'cancel_reason': 'shop_reason',
      'scope': 'following',
      'family': false,
      'skip_visit_ids': <int>[],
    });
    expect(canceled.notice.map((p) => p.kind), ['series_cancel']);

    await s.api.reschedule(3, visitIds: [101], startsAt: '2026-10-09T14:00:00+09:00');
    expect(_json(s.adapter.lastBodyByPath['/v1/shops/3/visits/reschedule']).keys, ['visit_ids', 'starts_at']);
    await s.api.reschedule(
      3,
      visitIds: [101],
      startsAt: '2026-10-09T14:00:00+09:00',
      scope: SeriesScope.following,
      skipVisitIds: [103],
    );
    expect(_json(s.adapter.lastBodyByPath['/v1/shops/3/visits/reschedule']), {
      'visit_ids': [101],
      'starts_at': '2026-10-09T14:00:00+09:00',
      'scope': 'following',
      'family': true,
      'skip_visit_ids': [103],
    });

    const update = VisitUpdate(
      startsAt: '2026-10-02T14:00:00+09:00',
      petId: 11,
      durationMinutes: 90,
      menuIds: [1],
      memo: '메모',
    );
    final updated = await s.api.update(3, 101, update, scope: SeriesScope.following);
    expect(_json(s.adapter.lastBodyByPath['/v1/shops/3/visits/101'])['scope'], 'following');
    expect(updated.notice.single.kind, 'series_change');
    await s.api.update(3, 101, update);
    expect(_json(s.adapter.lastBodyByPath['/v1/shops/3/visits/101']).containsKey('scope'), isFalse);
  });

  test('기본값·미리 보기·묶음은 정한 경로와 질의로 읽는다', () async {
    final s = _build((options, body) {
      return switch (options.path) {
        '/v1/shops/3/visits/repeat-defaults' => FakeResponse(statusCode: 200, data: repeatDefaultsJson()),
        '/v1/shops/3/visits/repeat-preview' => FakeResponse(statusCode: 200, data: repeatPreviewJson()),
        _ => FakeResponse(statusCode: 200, data: visitSeriesJson(visits: [visitJson()])),
      };
    });
    await s.api.repeatDefaults(3, customerId: 7, petIds: [11, 12]);
    final defaults = s.adapter.requests.last;
    expect(defaults.queryParameters, {'customer_id': 7, 'pet_ids': [11, 12]});

    await s.api.repeatPreview(
      3,
      customerId: 7,
      petIds: const [],
      startsAt: '2026-10-02T14:00:00+09:00',
      durationMinutes: 90,
      menuIds: const [1],
      intervalWeeks: 4,
      count: 6,
    );
    expect(s.adapter.requests.last.queryParameters, {
      'customer_id': 7,
      'starts_at': '2026-10-02T14:00:00+09:00',
      'duration_minutes': 90,
      'menu_ids': [1],
      'interval_weeks': 4,
      'count': 6,
    });

    final series = await s.api.visitSeries(3, 31);
    expect(s.adapter.requests.last.path, '/v1/shops/3/visit-series/31');
    expect(series.visits.single.visitId, 101);
  });
}
