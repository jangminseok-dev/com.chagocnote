import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/proxy/providers.dart';
import '../../auth/state/shop_scoped.dart';
import '../api/check_models.dart';
import '../api/media_api.dart';
import '../api/revisit_models.dart';
import '../api/program_models.dart';
import '../api/training_models.dart';
import '../api/visit_api.dart';
import '../api/visit_models.dart';

final mediaApiProvider = Provider<MediaApi>(
  (ref) => MediaApi(ref.watch(apiClientProvider)),
);

final visitApiProvider = Provider<VisitApi>(
  (ref) => VisitApi(ref.watch(apiClientProvider)),
);

typedef DayKey = ({int shopId, DateTime date});
typedef MonthKey = ({int shopId, DateTime month});
typedef VisitKey = ({int shopId, int visitId});
typedef MenusKey = ({int shopId, bool includeArchived});
typedef PetProgramsKey = ({int shopId, int petId});
typedef ProgramKey = ({int shopId, int programId});

/// 시간 칸 조회 조건. [exclude]는 옮길 방문 ID 를 쉼표로 이은 문자열이다 —
/// 목록은 값으로 비교되지 않아 family 키가 매번 달라진다.
typedef SlotsKey = ({
  int shopId,
  DateTime date,
  int duration,
  String? at,
  String exclude,
});

/// 모든 조회는 화면을 떠나면 버리고(autoDispose) 매장 범위 공통 처리를 거친다.
/// 쓰기가 끝나면 `VisitCommands`가 다시 불러오게 한다.
final dayVisitsProvider = FutureProvider.autoDispose.family<DayVisits, DayKey>(
  (ref, key) => runShopScoped(
    ref,
    () => ref.read(visitApiProvider).day(key.shopId, key.date),
  ),
);

/// 월 요약. 키의 [MonthKey.month]는 그달 1일이어야 한다([monthKeyOf]).
final calendarMonthProvider = FutureProvider.autoDispose
    .family<CalendarMonth, MonthKey>(
      (ref, key) => runShopScoped(
        ref,
        () => ref.read(visitApiProvider).calendar(key.shopId, key.month),
      ),
    );

MonthKey monthKeyOf(int shopId, DateTime date) =>
    (shopId: shopId, month: DateTime(date.year, date.month));

final visitSlotsProvider = FutureProvider.autoDispose
    .family<VisitSlots, SlotsKey>(
      (ref, key) => runShopScoped(
        ref,
        () => ref
            .read(visitApiProvider)
            .slots(
              key.shopId,
              date: key.date,
              durationMinutes: key.duration,
              at: key.at,
              exclude: [
                for (final id in key.exclude.split(','))
                  if (id.isNotEmpty) int.parse(id),
              ],
            ),
      ),
    );

/// 카톡 글의 해석(③-A3). 글이 키다 — 같은 글은 한 번만 묻고, 화면을 떠나면
/// 버린다. 서버는 저장하지 않는다.
final visitDraftProvider = FutureProvider.autoDispose
    .family<VisitDraft, ({int shopId, String text})>(
      (ref, key) => runShopScoped(
        ref,
        () => ref.read(visitApiProvider).parseDraft(key.shopId, key.text),
      ),
    );

final visitDetailProvider = FutureProvider.autoDispose
    .family<VisitDetail, VisitKey>(
      (ref, key) => runShopScoped(
        ref,
        () => ref.read(visitApiProvider).detail(key.shopId, key.visitId),
      ),
    );

final visitSettingsProvider = FutureProvider.autoDispose
    .family<VisitSettings, int>(
      (ref, shopId) =>
          runShopScoped(ref, () => ref.read(visitApiProvider).settings(shopId)),
    );

/// 교육 기록 양식(⑰). 기록 화면은 이것을 기다리지 않는다.
final trainingFormProvider = FutureProvider.autoDispose
    .family<TrainingForm, int>(
      (ref, shopId) => runShopScoped(
        ref,
        () => ref.read(visitApiProvider).trainingForm(shopId),
      ),
    );

/// 방문의 교육 부분 초안(⑰).
final trainingDraftProvider = FutureProvider.autoDispose
    .family<TrainingDraft, VisitKey>(
      (ref, key) => runShopScoped(
        ref,
        () => ref.read(visitApiProvider).trainingDraft(key.shopId, key.visitId),
      ),
    );

/// 한 아이의 교육 프로그램 목록(⑰-3b).
final petProgramsProvider = FutureProvider.autoDispose
    .family<ProgramList, PetProgramsKey>(
      (ref, key) => runShopScoped(
        ref,
        () => ref.read(visitApiProvider).petPrograms(key.shopId, key.petId),
      ),
    );

/// 교육 프로그램 한 개(⑰-3b).
final trainingProgramProvider = FutureProvider.autoDispose
    .family<TrainingProgram, ProgramKey>(
      (ref, key) => runShopScoped(
        ref,
        () => ref.read(visitApiProvider).program(key.shopId, key.programId),
      ),
    );

final menusProvider = FutureProvider.autoDispose.family<List<Menu>, MenusKey>(
  (ref, key) => runShopScoped(
    ref,
    () => ref
        .read(visitApiProvider)
        .menus(key.shopId, includeArchived: key.includeArchived),
  ),
);

/// 오늘부터 1년 안의 임시 휴무.
final closedDatesProvider = FutureProvider.autoDispose
    .family<List<ClosedDate>, ({int shopId, DateTime from})>(
      (ref, key) => runShopScoped(
        ref,
        () => ref
            .read(visitApiProvider)
            .closedDates(
              key.shopId,
              from: key.from,
              to: DateTime(key.from.year + 1, key.from.month, key.from.day),
            ),
      ),
    );

/// 미리 보기 조회 조건. [petIds]는 `petIdsKey`로 이은 글자다(목록은 값으로 비교되지 않는다).
typedef ChecksKey = ({int shopId, int customerId, String petIds, DateTime date});

/// 예약 등록의 확인할 것 미리 보기(③-B). 아이·날짜가 바뀌면 키가 바뀌어 앞 선택의 응답이
/// 지금 선택에 보이지 않는다.
final visitChecksProvider = FutureProvider.autoDispose
    .family<VisitChecksPreview, ChecksKey>(
      (ref, key) => runShopScoped(
        ref,
        () => ref
            .read(visitApiProvider)
            .checks(
              key.shopId,
              customerId: key.customerId,
              petIds: [
                for (final id in key.petIds.split(','))
                  if (id.isNotEmpty) int.parse(id),
              ],
              date: key.date,
            ),
      ),
    );

/// 다시 올 때가 된 아이의 곧·지남 수(⑬) — 캘린더 탭의 줄과 목록 화면의 세그먼트.
final revisitCountsProvider = FutureProvider.autoDispose.family<RevisitCounts, int>(
  (ref, shopId) =>
      runShopScoped(ref, () => ref.read(visitApiProvider).revisitCounts(shopId)),
);

/// 매장의 다시 올 때 설정(⑬).
final revisitSettingsProvider = FutureProvider.autoDispose
    .family<RevisitSettings, int>(
      (ref, shopId) => runShopScoped(
        ref,
        () => ref.read(visitApiProvider).revisitSettings(shopId),
      ),
    );

/// 반복 회차 미리 보기의 조건(⑭). 목록은 `petIdsKey` 처럼 쉼표로 이은 글자다(값으로 비교되게).
typedef RepeatPreviewKey = ({
  int shopId,
  int customerId,
  String petIds,
  String startsAt,
  int? duration,
  String menuIds,
  int interval,
  int count,
});

List<int> _ids(String joined) => [
  for (final id in joined.split(','))
    if (id.isNotEmpty) int.parse(id),
];

/// 반복 회차 미리 보기(⑭) — 첫 시각·간격·횟수·소요가 바뀌면 키가 바뀐다.
final repeatPreviewProvider = FutureProvider.autoDispose
    .family<RepeatPreview, RepeatPreviewKey>(
      (ref, key) => runShopScoped(
        ref,
        () => ref
            .read(visitApiProvider)
            .repeatPreview(
              key.shopId,
              customerId: key.customerId,
              petIds: _ids(key.petIds),
              startsAt: key.startsAt,
              durationMinutes: key.duration,
              menuIds: _ids(key.menuIds),
              intervalWeeks: key.interval,
              count: key.count,
            ),
      ),
    );

/// 반복 묶음의 예약 목록(⑭).
final visitSeriesProvider = FutureProvider.autoDispose
    .family<VisitSeries, ({int shopId, int seriesId})>(
      (ref, key) => runShopScoped(
        ref,
        () => ref.read(visitApiProvider).visitSeries(key.shopId, key.seriesId),
      ),
    );
