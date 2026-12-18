import '../../../core/proxy/api_client.dart';
import 'check_models.dart';
import 'feed_models.dart';
import 'program_models.dart';
import 'record_models.dart';
import 'revisit_models.dart';
import 'training_models.dart';
import 'visit_models.dart';
import 'wrap_up_models.dart';

/// 예약·방문·매장 일정·메뉴표 API. 경로는 모두 `/v1/shops/{shopId}` 아래다.
class VisitApi {
  VisitApi(this._client);

  final ApiClient _client;

  Future<Map<String, dynamic>> _get(
    String path, [
    Map<String, dynamic>? query,
  ]) async =>
      await _client.get(path, queryParameters: query) as Map<String, dynamic>;

  /// 하루 목록(취소·노쇼 포함).
  Future<DayVisits> day(int shopId, DateTime date) async => DayVisits.fromJson(
    await _get('/v1/shops/$shopId/visits', {'date': isoDay(date)}),
  );

  /// 월 요약. [month]는 그달의 아무 날.
  Future<CalendarMonth> calendar(int shopId, DateTime month) async =>
      CalendarMonth.fromJson(
        await _get('/v1/shops/$shopId/visits/calendar', {
          'month': isoMonth(month),
        }),
      );

  /// 완료 방문을 최신순으로 한 쪽씩(설계 9절). [petId]를 주면 그 아이만.
  Future<VisitFeed> feed(int shopId, {String? cursor, int? petId}) async =>
      VisitFeed.fromJson(
        await _get('/v1/shops/$shopId/visits/feed', {
          'cursor': ?cursor,
          'pet_id': ?petId,
        }),
      );

  /// 시간 칸의 경고. [at](`HH:MM`)을 주면 그 한 시각만, 없으면 영업시간 안의
  /// 정시 칸 전부. [exclude]는 옮길 방문(자기 자신과 겹치지 않게).
  Future<VisitSlots> slots(
    int shopId, {
    required DateTime date,
    required int durationMinutes,
    String? at,
    List<int> exclude = const [],
  }) async => VisitSlots.fromJson(
    await _get('/v1/shops/$shopId/visits/slots', {
      'date': isoDay(date),
      'duration': durationMinutes,
      'at': ?at,
      if (exclude.isNotEmpty) 'exclude': exclude,
    }),
  );

  Future<VisitDefaults> defaults(int shopId, int petId) async =>
      VisitDefaults.fromJson(
        await _get('/v1/shops/$shopId/visits/defaults', {'pet_id': petId}),
      );

  Future<SavedVisits> register(int shopId, VisitRequest request) async =>
      SavedVisits.fromJson(
        await _client.post('/v1/shops/$shopId/visits', data: request.toJson())
            as Map<String, dynamic>,
      );

  Future<VisitDetail> detail(int shopId, int visitId) async =>
      VisitDetail.fromJson(await _get('/v1/shops/$shopId/visits/$visitId'));

  /// 예약을 잡기 전의 확인할 것(③-B). [petIds]가 비면 보호자 항목만 온다.
  Future<VisitChecksPreview> checks(
    int shopId, {
    required int customerId,
    required List<int> petIds,
    required DateTime date,
  }) async => VisitChecksPreview.fromJson(
    await _get('/v1/shops/$shopId/visit-checks', {
      'customer_id': customerId,
      if (petIds.isNotEmpty) 'pet_ids': petIds,
      'date': isoDay(date),
    }),
  );

  /// 기록 전체 교체(설계 8절). 버전이 다르면 409 `RECORD_VERSION_CONFLICT`.
  Future<VisitRecord> putRecord(
    int shopId,
    int visitId,
    RecordInput input,
  ) async => VisitRecord.fromJson(
    await _client.put(
          '/v1/shops/$shopId/visits/$visitId/record',
          data: input.toJson(),
        )
        as Map<String, dynamic>,
  );

  /// 사진 하나를 그 칸 맨 뒤에 붙인다. 같은 사진을 다시 보내도 한 번만 붙는다.
  Future<VisitRecord> appendRecordMedia(
    int shopId,
    int visitId, {
    required int mediaId,
    required MediaPhase phase,
  }) async => VisitRecord.fromJson(
    await _client.post(
          '/v1/shops/$shopId/visits/$visitId/record/media',
          data: {'media_id': mediaId, 'phase': phase.code},
        )
        as Map<String, dynamic>,
  );

  Future<void> deleteRecord(int shopId, int visitId) async {
    await _client.delete('/v1/shops/$shopId/visits/$visitId/record');
  }

  /// 방문 하나 수정. 응답은 `{visit, warnings, notice}` — 방문 하나를 [SavedVisits]로 감싼다.
  /// [scope] 가 `이후 전부` 면 같은 묶음의 뒤 예약도 메뉴·소요·메모를 같게 하고 시각 차이만큼 민다(⑭).
  Future<SavedVisits> update(
    int shopId,
    int visitId,
    VisitUpdate update, {
    SeriesScope scope = SeriesScope.thisOnly,
    bool family = true,
    List<int> skipVisitIds = const [],
  }) async {
    final data =
        await _client.put(
              '/v1/shops/$shopId/visits/$visitId',
              data: {
                ...update.toJson(),
                ...seriesScopeJson(scope, family: family, skipVisitIds: skipVisitIds),
              },
            )
            as Map<String, dynamic>;
    return SavedVisits(
      visits: [Visit.fromJson(data['visit'] as Map<String, dynamic>)],
      warnings: (data['warnings'] as List).cast<String>(),
      notice: noticeOf(data['notice']),
    );
  }

  /// 묶음 한 번에 상태 전이. [cancelReason]은 취소일 때만. [scope] 의 `이후 전부` 는 취소에만 쓴다(⑭).
  Future<TransitionResult> transition(
    int shopId, {
    required List<int> visitIds,
    required VisitAction action,
    CancelReason? cancelReason,
    SeriesScope scope = SeriesScope.thisOnly,
    bool family = true,
  }) async {
    final data =
        await _client.post(
              '/v1/shops/$shopId/visits/transitions',
              data: {
                'visit_ids': visitIds,
                'action': action.code,
                'cancel_reason': ?cancelReason?.code,
                ...seriesScopeJson(scope, family: family),
              },
            )
            as Map<String, dynamic>;
    return TransitionResult(
      visits: (data['visits'] as List)
          .map((e) => Visit.fromJson(e as Map<String, dynamic>))
          .toList(),
      notice: noticeOf(data['notice']),
    );
  }

  /// 묶음 한 번에 옮기기. [startsAt]은 서버가 준 시각 문자열 그대로. [scope] 가 `이후 전부` 면 같은 묶음의
  /// 뒤 예약도 같은 차이만큼 민다 — 걸린 회차가 있으면 409 `VISIT_SERIES_CONFLICT`(⑭).
  Future<SavedVisits> reschedule(
    int shopId, {
    required List<int> visitIds,
    required String startsAt,
    SeriesScope scope = SeriesScope.thisOnly,
    bool family = true,
    List<int> skipVisitIds = const [],
  }) async => SavedVisits.fromJson(
    await _client.post(
          '/v1/shops/$shopId/visits/reschedule',
          data: {
            'visit_ids': visitIds,
            'starts_at': startsAt,
            ...seriesScopeJson(scope, family: family, skipVisitIds: skipVisitIds),
          },
        )
        as Map<String, dynamic>,
  );

  /// 반복 시트의 처음 값(⑭) — 간격과 그 근거, 횟수.
  Future<RepeatDefaults> repeatDefaults(
    int shopId, {
    required int customerId,
    required List<int> petIds,
  }) async => RepeatDefaults.fromJson(
    await _get('/v1/shops/$shopId/visits/repeat-defaults', {
      'customer_id': customerId,
      if (petIds.isNotEmpty) 'pet_ids': petIds,
    }),
  );

  /// 반복 회차 미리 보기(⑭) — 저장하지 않는다.
  Future<RepeatPreview> repeatPreview(
    int shopId, {
    required int customerId,
    required List<int> petIds,
    required String startsAt,
    required int? durationMinutes,
    required List<int> menuIds,
    required int intervalWeeks,
    required int count,
  }) async => RepeatPreview.fromJson(
    await _get('/v1/shops/$shopId/visits/repeat-preview', {
      'customer_id': customerId,
      if (petIds.isNotEmpty) 'pet_ids': petIds,
      'starts_at': startsAt,
      'duration_minutes': ?durationMinutes,
      if (menuIds.isNotEmpty) 'menu_ids': menuIds,
      'interval_weeks': intervalWeeks,
      'count': count,
    }),
  );

  /// 반복 묶음의 예약 목록(⑭).
  Future<VisitSeries> visitSeries(int shopId, int seriesId) async =>
      VisitSeries.fromJson(await _get('/v1/shops/$shopId/visit-series/$seriesId'));

  /// 완료한 방문의 다음 예약 초안(저장하지 않는다).
  /// 그 예약에 보호자에게 보낼 글의 토막들(⑪-B) — 예약 안내와, 필요하면 동의서 링크. 링크가 없으면 이때
  /// 만들어진다(다시 불러도 같은 링크). 예약 상태가 아니면 빈 목록이다. 모르는 kind 도 글 그대로 싣는다.
  Future<SendBundle> sendBundle(int shopId, int visitId) async => SendBundle.fromJson(
    await _client.post('/v1/shops/$shopId/visits/$visitId/send-bundle') as Map<String, dynamic>,
  );

  Future<NextVisitDraft> nextDraft(int shopId, int visitId) async =>
      NextVisitDraft.fromJson(
        await _get('/v1/shops/$shopId/visits/$visitId/next-draft'),
      );

  /// 카톡 글 → 예약 초안(③-A3). 서버는 글을 저장하지 않는다.
  Future<VisitDraft> parseDraft(int shopId, String text) async =>
      VisitDraft.fromJson(
        await _client.post(
              '/v1/shops/$shopId/visit-drafts',
              data: {'text': text},
            )
            as Map<String, dynamic>,
      );

  Future<VisitSettings> settings(int shopId) async =>
      VisitSettings.fromJson(await _get('/v1/shops/$shopId/visit-settings'));

  Future<VisitSettings> updateSettings(
    int shopId,
    VisitSettings settings,
  ) async => VisitSettings.fromJson(
    await _client.put(
          '/v1/shops/$shopId/visit-settings',
          data: settings.toJson(),
        )
        as Map<String, dynamic>,
  );

  Future<List<ClosedDate>> closedDates(
    int shopId, {
    required DateTime from,
    required DateTime to,
  }) async {
    final data = await _get('/v1/shops/$shopId/closed-dates', {
      'from': isoDay(from),
      'to': isoDay(to),
    });
    return (data['items'] as List)
        .map((e) => ClosedDate.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  /// 임시 휴무 추가. 이미 있으면 서버가 그대로 200 을 준다.
  Future<ClosedDate> addClosedDate(
    int shopId,
    DateTime date, {
    String? note,
  }) async => ClosedDate.fromJson(
    await _client.post(
          '/v1/shops/$shopId/closed-dates',
          data: {'date': isoDay(date), 'note': note},
        )
        as Map<String, dynamic>,
  );

  Future<void> deleteClosedDate(int shopId, DateTime date) async {
    await _client.delete('/v1/shops/$shopId/closed-dates/${isoDay(date)}');
  }

  Future<List<Menu>> menus(int shopId, {bool includeArchived = false}) async {
    final data = await _get('/v1/shops/$shopId/menus', {
      'include_archived': includeArchived,
    });
    return (data['items'] as List)
        .map((e) => Menu.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<Menu> createMenu(
    int shopId, {
    required String name,
    int? defaultDurationMinutes,
    int? price,
    bool isTraining = false,
  }) async => Menu.fromJson(
    await _client.post(
          '/v1/shops/$shopId/menus',
          data: {
            'name': name,
            'default_duration_minutes': defaultDurationMinutes,
            'price': price,
            // 거짓이면 싣지 않는다 — 서버의 기본값이 거짓이라 뜻이 같다.
            if (isTraining) 'is_training': true,
          },
        )
        as Map<String, dynamic>,
  );

  Future<Menu> updateMenu(
    int shopId,
    int menuId, {
    required String name,
    required int? defaultDurationMinutes,
    required int sortOrder,
    required int? price,
    bool? isTraining,
  }) async => Menu.fromJson(
    // 전체 교체다 — 정가를 빼면 서버가 가격 미정으로 바꾼다. 순서만 바꿀 때도 정가를 그대로 보낸다.
    await _client.put(
          '/v1/shops/$shopId/menus/$menuId',
          data: {
            'name': name,
            'default_duration_minutes': defaultDurationMinutes,
            'sort_order': sortOrder,
            'price': price,
            // 모르면 보내지 않는다 — 서버가 지금 값을 둔다.
            'is_training': ?isTraining,
          },
        )
        as Map<String, dynamic>,
  );

  Future<Menu> archiveMenu(int shopId, int menuId) async => Menu.fromJson(
    await _client.post('/v1/shops/$shopId/menus/$menuId/archive')
        as Map<String, dynamic>,
  );

  /// 매장의 교육 기록 양식(⑰) — 단계·칸 설정·항목·매장 칸.
  Future<TrainingForm> trainingForm(int shopId) async =>
      TrainingForm.fromJson(await _get('/v1/shops/$shopId/training-form'));

  /// 방문의 교육 부분을 처음 열 때의 초안(읽기).
  Future<TrainingDraft> trainingDraft(int shopId, int visitId) async =>
      TrainingDraft.fromJson(
        await _get('/v1/shops/$shopId/visits/$visitId/training-draft'),
      );

  /// 한 것·상황 목록에 항목을 더한다.
  Future<TrainingOption> addTrainingOption(
    int shopId, {
    required TrainingList list,
    required String label,
  }) async => TrainingOption.fromJson(
    await _client.post(
          '/v1/shops/$shopId/training-options',
          data: {'list': list.name, 'label': label},
        )
        as Map<String, dynamic>,
  );

  /// 기본 칸 아홉의 설정을 통째로 바꾼다 — 보내지 않은 칸은 기본값으로 돌아간다.
  Future<List<TrainingFieldSetting>> updateTrainingFields(
    int shopId,
    List<TrainingFieldSetting> fields,
  ) async {
    final json =
        await _client.put(
              '/v1/shops/$shopId/training-form/fields',
              data: {'fields': [for (final f in fields) f.toRequestJson()]},
            )
            as Map<String, dynamic>;
    return [
      for (final e in json['fields'] as List)
        TrainingFieldSetting.fromJson(e as Map<String, dynamic>),
    ];
  }

  Future<TrainingOption> updateTrainingOption(
    int shopId,
    int optionId, {
    required String label,
    required int position,
    required bool hidden,
  }) async => TrainingOption.fromJson(
    await _client.put(
          '/v1/shops/$shopId/training-options/$optionId',
          data: {'label': label, 'position': position, 'hidden': hidden},
        )
        as Map<String, dynamic>,
  );

  Future<void> removeTrainingOption(int shopId, int optionId) async {
    await _client.delete('/v1/shops/$shopId/training-options/$optionId');
  }

  /// 매장 칸을 더한다. 응답이 깨졌으면 [FormatException].
  Future<RecordField> addRecordField(
    int shopId, {
    required FieldSection section,
    required FieldKind kind,
    required String label,
    String? unit,
    bool reportVisible = false,
  }) async => _recordField(
    await _client.post(
      '/v1/shops/$shopId/record-fields',
      data: {
        'section': section.name,
        'kind': kind.name,
        'label': label,
        'unit': unit,
        'report_visible': reportVisible,
      },
    ),
  );

  Future<RecordField> updateRecordField(
    int shopId,
    int fieldId, {
    required String label,
    required String? unit,
    required bool reportVisible,
    required int position,
  }) async => _recordField(
    await _client.put(
      '/v1/shops/$shopId/record-fields/$fieldId',
      data: {
        'label': label,
        'unit': unit,
        'report_visible': reportVisible,
        'position': position,
      },
    ),
  );

  Future<void> removeRecordField(int shopId, int fieldId) async {
    await _client.delete('/v1/shops/$shopId/record-fields/$fieldId');
  }

  RecordField _recordField(Object? json) =>
      RecordField.tryParse(json) ??
      (throw const FormatException('매장 칸 응답이 깨졌어요.'));

  /// 한 아이의 교육 프로그램 목록(⑰-3b).
  Future<ProgramList> petPrograms(int shopId, int petId) async =>
      ProgramList.fromJson(
        await _get('/v1/shops/$shopId/pets/$petId/training-programs'),
      );

  Future<TrainingProgram> program(int shopId, int programId) async =>
      TrainingProgram.fromJson(
        await _get('/v1/shops/$shopId/training-programs/$programId'),
      );

  Future<TrainingProgram> createProgram(
    int shopId,
    int petId,
    ProgramCreate input,
  ) async => TrainingProgram.fromJson(
    await _client.post(
          '/v1/shops/$shopId/pets/$petId/training-programs',
          data: input.toJson(),
        )
        as Map<String, dynamic>,
  );

  Future<TrainingProgram> updateProgram(
    int shopId,
    int programId,
    ProgramUpdate input,
  ) async => TrainingProgram.fromJson(
    await _client.put(
          '/v1/shops/$shopId/training-programs/$programId',
          data: input.toJson(),
        )
        as Map<String, dynamic>,
  );

  Future<void> deleteProgram(int shopId, int programId) async {
    await _client.delete('/v1/shops/$shopId/training-programs/$programId');
  }

  /// 다시 올 때가 된 아이 한 쪽(⑬, 20개). 지남은 오래 지난 순, 곧은 가까운 순.
  Future<RevisitPage> revisits(
    int shopId,
    RevisitBucket bucket, {
    String? cursor,
  }) async => RevisitPage.fromJson(
    await _get('/v1/shops/$shopId/revisits', {
      'bucket': bucket.code,
      'cursor': ?cursor,
    }),
  );

  /// 곧·지남의 수(⑬). 캘린더 탭이 달력과 따로 읽는다.
  Future<RevisitCounts> revisitCounts(int shopId) async =>
      RevisitCounts.fromJson(await _get('/v1/shops/$shopId/revisits/counts'));

  /// 하루 마무리의 장(⑬). 앞날은 빈 목록이다.
  Future<DayWrapUp> dayWrapUp(int shopId, DateTime day) async => DayWrapUp.fromJson(
    await _get('/v1/shops/$shopId/days/${isoDay(day)}/wrap-up'),
  );

  /// 알림장을 보내지 않음으로 넘긴다(⑬ — 완료이고 기록이 있는 방문만, 아니면 409).
  Future<void> skipReport(int shopId, int visitId) async {
    await _client.put('/v1/shops/$shopId/visits/$visitId/report-skip');
  }

  /// 넘긴 것을 되돌린다(방문 상세).
  Future<void> unskipReport(int shopId, int visitId) async {
    await _client.delete('/v1/shops/$shopId/visits/$visitId/report-skip');
  }

  Future<RevisitSettings> revisitSettings(int shopId) async =>
      RevisitSettings.fromJson(await _get('/v1/shops/$shopId/revisit-settings'));

  /// 매장의 다시 올 때 설정 — 보낸 칸만 바뀐다(빠진 칸은 서버가 지금 값으로 둔다).
  /// `revisit_message: null` 은 처음 글로 돌아가기다.
  Future<RevisitSettings> updateRevisitSettings(
    int shopId,
    Map<String, Object?> changes,
  ) async => RevisitSettings.fromJson(
    await _client.put('/v1/shops/$shopId/revisit-settings', data: changes)
        as Map<String, dynamic>,
  );
}
