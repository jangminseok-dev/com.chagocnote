import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/plugs/care_marks_plug.dart';
import '../../customer/api/consent_models.dart';
import '../../customer/state/consent_commands.dart';
import '../../customer/state/consent_providers.dart';
import '../../customer/state/customer_commands.dart';
import '../../customer/state/customer_list_controller.dart';
import '../../customer/state/customer_providers.dart';
import '../../auth/state/shop_scoped.dart';
import '../api/program_models.dart';
import '../api/record_models.dart';
import '../api/revisit_models.dart';
import '../api/training_models.dart';
import '../api/visit_api.dart';
import '../api/visit_models.dart';
import '../../../core/error/api_exception.dart';
import 'feed_controller.dart';
import 'program_rules.dart';
import 'visit_providers.dart';

/// 방문·일정·메뉴 쓰기. 모든 호출은 매장 범위 공통 처리(`NOT_A_MEMBER` →
/// 내 정보 재조회)를 거친다.
///
/// 방문 쓰기는 **성공하든 실패하든** 하루 목록·월 요약·상세·시간 칸을 다시
/// 불러오게 한다 — 낙관적 갱신을 하지 않고, 409 가 나면 화면이 서버와 어긋나
/// 있다는 뜻이라 새로 읽어야 한다(설계 9.2). 고객 쪽(목록의 최근 방문순, 고객
/// 상세의 노쇼 횟수·다가오는 예약)도 방문에 따라 바뀌므로 함께 다시 부른다.
class VisitCommands {
  VisitCommands(this._ref);

  final Ref _ref;

  VisitApi get _api => _ref.read(visitApiProvider);

  Future<SavedVisits> register(int shopId, VisitRequest request) =>
      _visitWrite(() => _api.register(shopId, request));

  Future<SavedVisits> update(
    int shopId,
    int visitId,
    VisitUpdate update, {
    SeriesScope scope = SeriesScope.thisOnly,
    bool family = true,
    List<int> skipVisitIds = const [],
  }) => _visitWrite(
    () => _api.update(
      shopId,
      visitId,
      update,
      scope: scope,
      family: family,
      skipVisitIds: skipVisitIds,
    ),
  );

  Future<SavedVisits> reschedule(
    int shopId, {
    required List<int> visitIds,
    required String startsAt,
    SeriesScope scope = SeriesScope.thisOnly,
    bool family = true,
    List<int> skipVisitIds = const [],
  }) => _visitWrite(
    () => _api.reschedule(
      shopId,
      visitIds: visitIds,
      startsAt: startsAt,
      scope: scope,
      family: family,
      skipVisitIds: skipVisitIds,
    ),
  );

  Future<TransitionResult> transition(
    int shopId, {
    required List<int> visitIds,
    required VisitAction action,
    CancelReason? cancelReason,
    SeriesScope scope = SeriesScope.thisOnly,
    bool family = true,
  }) => _visitWrite(
    () => _api.transition(
      shopId,
      visitIds: visitIds,
      action: action,
      cancelReason: cancelReason,
      scope: scope,
      family: family,
    ),
  );

  /// 반복 시트의 처음 값(⑭).
  Future<RepeatDefaults> repeatDefaults(
    int shopId, {
    required int customerId,
    required List<int> petIds,
  }) => runShopScoped(
    _ref,
    () => _api.repeatDefaults(shopId, customerId: customerId, petIds: petIds),
  );

  /// 기록 저장(전체 교체). 몸무게가 반려동물의 현재 몸무게로 넘어갈 수 있어 고객 쪽도 다시 부른다.
  Future<VisitRecord> saveRecord(int shopId, int visitId, RecordInput input) =>
      _visitWrite(() => _api.putRecord(shopId, visitId, input));

  Future<void> deleteRecord(int shopId, int visitId) =>
      _visitWrite(() => _api.deleteRecord(shopId, visitId));

  /// "지난번처럼" — 반려동물을 고를 때 한 번 읽는다(다시 부르지 않는다).
  Future<VisitDefaults> defaults(int shopId, int petId) =>
      runShopScoped(_ref, () => _api.defaults(shopId, petId));

  /// 다음 예약 초안(저장하지 않는다 — 읽기라 아무것도 다시 부르지 않는다).
  Future<NextVisitDraft> nextDraft(int shopId, int visitId) =>
      runShopScoped(_ref, () => _api.nextDraft(shopId, visitId));

  /// 카톡 초안(저장하지 않는다 — 읽기라 아무것도 다시 부르지 않는다).
  Future<VisitDraft> parseDraft(int shopId, String text) =>
      runShopScoped(_ref, () => _api.parseDraft(shopId, text));

  Future<VisitSettings> updateSettings(int shopId, VisitSettings settings) =>
      _scheduleWrite(() => _api.updateSettings(shopId, settings));

  Future<ClosedDate> addClosedDate(int shopId, DateTime date, {String? note}) =>
      _scheduleWrite(() => _api.addClosedDate(shopId, date, note: note));

  Future<void> deleteClosedDate(int shopId, DateTime date) =>
      _scheduleWrite(() => _api.deleteClosedDate(shopId, date));

  Future<Menu> createMenu(
    int shopId, {
    required String name,
    int? defaultDurationMinutes,
    int? price,
    bool isTraining = false,
  }) => _menuWrite(
    () => _api.createMenu(
      shopId,
      name: name,
      defaultDurationMinutes: defaultDurationMinutes,
      price: price,
      isTraining: isTraining,
    ),
  );

  Future<Menu> updateMenu(
    int shopId,
    int menuId, {
    required String name,
    required int? defaultDurationMinutes,
    required int sortOrder,
    required int? price,
    bool? isTraining,
  }) => _menuWrite(
    () => _api.updateMenu(
      shopId,
      menuId,
      name: name,
      defaultDurationMinutes: defaultDurationMinutes,
      sortOrder: sortOrder,
      price: price,
      isTraining: isTraining,
    ),
  );

  /// 한 것·상황 목록에 항목을 더한다(⑰). 성공하든 실패하든 양식을 다시 읽게 한다.
  Future<TrainingOption> addTrainingOption(
    int shopId, {
    required TrainingList list,
    required String label,
  }) async {
    try {
      return await runShopScoped(
        _ref,
        () => _api.addTrainingOption(shopId, list: list, label: label),
      );
    } finally {
      _ref.invalidate(trainingFormProvider(shopId));
    }
  }

  Future<TrainingProgram> createProgram(
    int shopId,
    int petId,
    ProgramCreate input,
  ) => _programWrite(() => _api.createProgram(shopId, petId, input));

  /// 바꾼 칸만 [base] 위에 얹어 보낸다. 409 면 다시 읽어 같은 [patch] 를 새 값 위에 한 번 더 보낸다.
  Future<TrainingProgram> updateProgram(
    int shopId,
    TrainingProgram base,
    ProgramPatch patch,
  ) => _programWrite(() async {
    try {
      return await _api.updateProgram(
        shopId,
        base.id,
        programUpdateOf(base, patch),
      );
    } on ApiException catch (e) {
      if (e.code != 'PROGRAM_VERSION_CONFLICT') rethrow;
      final fresh = await _api.program(shopId, base.id);
      return _api.updateProgram(
        shopId,
        base.id,
        programUpdateOf(fresh, patch),
      );
    }
  });

  Future<void> deleteProgram(int shopId, int programId) =>
      _programWrite(() => _api.deleteProgram(shopId, programId));

  /// 프로그램 쓰기는 성공하든 실패하든 목록·프로그램·초안·방문 상세를 다시 읽게 한다.
  Future<T> _programWrite<T>(Future<T> Function() action) async {
    try {
      return await runShopScoped(_ref, action);
    } finally {
      _ref.invalidate(petProgramsProvider);
      _ref.invalidate(trainingProgramProvider);
      _ref.invalidate(trainingDraftProvider);
      _ref.invalidate(visitDetailProvider);
    }
  }

  Future<Menu> archiveMenu(int shopId, int menuId) =>
      _menuWrite(() => _api.archiveMenu(shopId, menuId));

  /// 방문 상세의 [받았어요] — 그 아이의 미용 동의를 오늘로 적는다(③-B). 쓰기는 customer 의
  /// 명령이 하고(목록·상세를 다시 읽는다), 여기서는 성공하든 실패하든 확인할 것을 다시 읽는다.
  Future<void> consentReceived(int shopId, int petId) async {
    try {
      await _ref.read(customerCommandsProvider).setGroomingConsent(shopId, petId);
    } finally {
      _ref.invalidate(visitDetailProvider);
      _ref.invalidate(dayVisitsProvider);
      _ref.invalidate(visitChecksProvider);
    }
  }

  /// 방문 상세의 [동의서 보내기] — 그 아이의 동의서 링크를 만든다(있으면 같은 링크, ⑪). [forDate] 는 방문의
  /// 날이다 — 그날에 유효한 동의를 받는다. 성공하든 실패하든 확인할 것을 다시 읽는다(보낸 날이 실린다).
  Future<FormLink> consentFormLink(int shopId, int petId, {required DateTime forDate}) async {
    try {
      return await _ref.read(consentCommandsProvider).send(shopId, [petId], forDate: forDate);
    } finally {
      refreshChecks();
    }
  }

  /// 보호자에게 보낼 글의 토막들(⑪-B). 동의서 링크가 이때 만들어질 수 있다 — 성공하든 실패하든 확인할 것
  /// (보낸 날)과 보낸 서류를 다시 읽는다.
  Future<SendBundle> sendBundle(int shopId, int visitId) async {
    try {
      return await runShopScoped(_ref, () => _api.sendBundle(shopId, visitId));
    } finally {
      refreshChecks();
      _ref.invalidate(sentFormsProvider);
    }
  }

  /// 보낼 것 시트를 보내지 않고 닫았을 때 — 그 시트가 새로 만든 동의서 링크를 끊는다. 실패해도 조용히 끝난다
  /// (링크가 남을 뿐이다 — 보낸 서류에서 끊을 수 있다).
  Future<void> dropUnsentLink(int shopId, int formId) async {
    try {
      await _ref.read(consentCommandsProvider).revoke(shopId, formId);
    } catch (_) {
      // 알리지 않는다 — 사장이 한 일이 아니다.
    } finally {
      refreshChecks();
    }
  }

  /// 확인할 것을 다시 읽는다 — 서명 화면에서 돌아왔을 때.
  void refreshChecks() {
    _ref.invalidate(visitDetailProvider);
    _ref.invalidate(dayVisitsProvider);
    _ref.invalidate(visitChecksProvider);
  }

  /// 알림장을 보내지 않음으로 넘긴다(⑬ 하루 마무리). 남은 일의 수가 바뀐다.
  Future<void> skipReport(int shopId, int visitId) =>
      _visitWrite(() => _api.skipReport(shopId, visitId));

  /// 넘긴 것을 되돌린다(방문 상세).
  Future<void> unskipReport(int shopId, int visitId) =>
      _visitWrite(() => _api.unskipReport(shopId, visitId));

  /// 매장의 다시 올 때 설정(⑬) — 보낸 칸만 바뀐다. 사장만(서버가 403). 묶음·남은 일의 수·하루 마무리가
  /// 이 값으로 정해지므로 **성공하든 실패하든** 함께 다시 읽는다.
  Future<RevisitSettings> updateRevisitSettings(
    int shopId,
    Map<String, Object?> changes,
  ) async {
    try {
      return await runShopScoped(
        _ref,
        () => _api.updateRevisitSettings(shopId, changes),
      );
    } finally {
      _ref.invalidate(revisitSettingsProvider);
      _ref.invalidate(revisitCountsProvider);
      _ref.invalidate(dayVisitsProvider);
      _ref.invalidate(calendarMonthProvider);
      // 자동 전환·개월 수가 바뀌면 고객 탭과 상세의 '쉬는 아이'가 달라진다.
      _ref.invalidate(customerListControllerProvider);
      _ref.invalidate(petDetailProvider);
    }
  }

  Future<T> _visitWrite<T>(Future<T> Function() action) async {
    try {
      return await runShopScoped(_ref, action);
    } finally {
      _ref.invalidate(dayVisitsProvider);
      _ref.invalidate(calendarMonthProvider);
      // 다시 올 때의 수(⑬)가 방문에 따라 바뀐다. 목록은 무효화하지 않는다 — 목록 화면이 다녀오면 스스로
      // reload() 한다(무효화하면 [더 보기]로 이어 읽은 줄이 첫 쪽으로 준다).
      _ref.invalidate(revisitCountsProvider);
      _ref.invalidate(visitDetailProvider);
      // 반복 묶음의 목록(⑭) — 옮기기·취소가 회차의 시각과 상태를 바꾼다.
      _ref.invalidate(visitSeriesProvider);
      _ref.invalidate(repeatPreviewProvider);
      // 기록 쓰기는 프로그램의 회차·처음과 지금도 바꾼다(⑰-3b).
      _ref.invalidate(petProgramsProvider);
      _ref.invalidate(trainingProgramProvider);
      _ref.invalidate(visitSlotsProvider);
      _ref.invalidate(feedControllerProvider);
      _ref.invalidate(customerListControllerProvider);
      _ref.invalidate(customerDetailProvider);
      // 프로필 사진은 가장 최근 완료 기록의 대표 사진이다.
      _ref.invalidate(petDetailProvider);
    }
  }

  /// 영업시간·쉬는 요일·임시 휴무는 시간 칸의 경고와 달력·하루의 휴무 표시를 바꾼다.
  Future<T> _scheduleWrite<T>(Future<T> Function() action) async {
    final result = await runShopScoped(_ref, action);
    _ref.invalidate(visitSettingsProvider);
    _ref.invalidate(closedDatesProvider);
    _ref.invalidate(visitSlotsProvider);
    _ref.invalidate(dayVisitsProvider);
    _ref.invalidate(calendarMonthProvider);
    return result;
  }

  Future<T> _menuWrite<T>(Future<T> Function() action) async {
    final result = await runShopScoped(_ref, action);
    _ref.invalidate(menusProvider);
    return result;
  }
}

final visitCommandsProvider = Provider<VisitCommands>(
  (ref) => VisitCommands(ref),
);

/// 확인할 것·다시 올 때를 다시 읽게 한다 — 미용 동의·주의 표시가 바뀌면 방문 상세의 묶음, 하루 목록의 수,
/// 미리 보기가 낡고, 아이의 주기·안내한 날(⑬)이 바뀌면 다시 올 때의 수가 낡는다(목록은 목록 화면이 다녀오면
/// 스스로 reload() 한다 — 무효화하면 이어 읽은 줄이 첫 쪽으로 준다).
/// `app.dart`가 `careMarksChangedPlugProvider`에 꽂는다(customer 는 visit 를 import 하지 않는다).
CareMarksChanged careMarksChanged(Ref ref) => () {
  ref.invalidate(visitDetailProvider);
  ref.invalidate(dayVisitsProvider);
  ref.invalidate(visitChecksProvider);
  ref.invalidate(revisitCountsProvider);
};
