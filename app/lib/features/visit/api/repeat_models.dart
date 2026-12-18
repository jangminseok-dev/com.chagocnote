import '../../../core/error/api_exception.dart';
import 'visit_models.dart';

/// 반복 예약(⑭)의 모델 — 기본값, 회차 미리 보기, 등록의 반복 칸, 묶음, `이 예약만 / 이후 전부`, 걸린 회차.
/// 판정은 서버가 한다(결정 기록 017). 앱은 받은 값을 그린다.

/// 간격 기본값의 근거. 서버는 `cycle`(그 아이의 미용 주기)·`shop`(매장 기본 간격) 둘을 준다 — 모르는 값은 매장으로 본다.
enum RepeatSource {
  cycle,
  shop;

  static RepeatSource parse(Object? raw) => raw == 'cycle' ? cycle : shop;
}

/// `GET /visits/repeat-defaults` — 반복 시트의 처음 값.
class RepeatDefaults {
  const RepeatDefaults({
    required this.intervalWeeks,
    required this.source,
    required this.petId,
    required this.cycleWeeks,
    required this.count,
  });

  factory RepeatDefaults.fromJson(Map<String, dynamic> json) => RepeatDefaults(
    intervalWeeks: json['interval_weeks'] as int,
    source: RepeatSource.parse(json['source']),
    petId: json['pet_id'] as int?,
    cycleWeeks: json['cycle_weeks'] as int?,
    count: json['count'] as int,
  );

  /// 1~12 로 자른 간격.
  final int intervalWeeks;
  final RepeatSource source;

  /// [RepeatSource.cycle] 이면 그 주기의 아이와 자르기 전의 주기.
  final int? petId;
  final int? cycleWeeks;
  final int count;
}

/// 회차 하나. [index] 는 1 부터이고 등록의 `skip` 이 이 번호를 쓴다.
class RepeatOccurrence {
  const RepeatOccurrence({
    required this.index,
    required this.startsAt,
    required this.warnings,
    required this.taken,
  });

  factory RepeatOccurrence.fromJson(Map<String, dynamic> json) => RepeatOccurrence(
    index: json['index'] as int,
    startsAt: ShopTime.parse(json['starts_at'] as String),
    warnings: (json['warnings'] as List).cast<String>(),
    taken: json['taken'] as bool? ?? false,
  );

  final int index;
  final ShopTime startsAt;

  /// 휴무·겹침·영업시간 밖 — 막지 않는다.
  final List<String> warnings;

  /// 그 아이(아이가 없으면 보호자)에게 그 시각 예약이 이미 있다 — 등록하면 409 라 처음부터 뺀다.
  final bool taken;
}

/// `GET /visits/repeat-preview` — 1년 안의 회차만 오고 빠진 수는 [beyondHorizon].
class RepeatPreview {
  const RepeatPreview({
    required this.intervalWeeks,
    required this.count,
    required this.occurrences,
    required this.beyondHorizon,
  });

  factory RepeatPreview.fromJson(Map<String, dynamic> json) => RepeatPreview(
    intervalWeeks: json['interval_weeks'] as int,
    count: json['count'] as int,
    occurrences: [
      for (final raw in json['occurrences'] as List)
        RepeatOccurrence.fromJson(raw as Map<String, dynamic>),
    ],
    beyondHorizon: json['beyond_horizon'] as int? ?? 0,
  );

  final int intervalWeeks;
  final int count;
  final List<RepeatOccurrence> occurrences;
  final int beyondHorizon;
}

/// 등록에 싣는 반복 — [intervalWeeks] 주마다 [count] 번(첫 예약 포함), [skip] 은 빼는 회차 번호.
class RepeatPlan {
  const RepeatPlan({required this.intervalWeeks, required this.count, this.skip = const {}});

  final int intervalWeeks;
  final int count;
  final Set<int> skip;

  RepeatPlan copyWith({int? intervalWeeks, int? count, Set<int>? skip}) => RepeatPlan(
    intervalWeeks: intervalWeeks ?? this.intervalWeeks,
    count: count ?? this.count,
    skip: skip ?? this.skip,
  );

  Map<String, dynamic> toJson() => {
    'interval_weeks': intervalWeeks,
    'count': count,
    'skip': [...skip]..sort(),
  };

  @override
  bool operator ==(Object other) =>
      other is RepeatPlan &&
      other.intervalWeeks == intervalWeeks &&
      other.count == count &&
      other.skip.length == skip.length &&
      other.skip.containsAll(skip);

  @override
  int get hashCode => Object.hash(intervalWeeks, count, Object.hashAllUnordered(skip));
}

/// 방문 상세의 묶음 한 칸 — `4주마다, 6번 중 3번째`. 자리는 서버가 취소를 빼고 아이별로 센다.
class SeriesBrief {
  const SeriesBrief({
    required this.id,
    required this.intervalWeeks,
    required this.position,
    required this.total,
    required this.isLast,
  });

  static SeriesBrief? tryParse(Object? raw) {
    if (raw is! Map<String, dynamic>) return null;
    final id = raw['id'];
    final interval = raw['interval_weeks'];
    final position = raw['position'];
    final total = raw['total'];
    if (id is! int || interval is! int || position is! int || total is! int) return null;
    return SeriesBrief(
      id: id,
      intervalWeeks: interval,
      position: position,
      total: total,
      isLast: raw['is_last'] as bool? ?? position == total,
    );
  }

  final int id;
  final int intervalWeeks;
  final int position;
  final int total;
  final bool isLast;
}

/// `GET /visit-series/{id}` — 묶음의 예약 전부(상태와 상관없이).
class VisitSeries {
  const VisitSeries({required this.id, required this.intervalWeeks, required this.visits});

  factory VisitSeries.fromJson(Map<String, dynamic> json) => VisitSeries(
    id: json['id'] as int,
    intervalWeeks: json['interval_weeks'] as int,
    visits: [
      for (final raw in json['visits'] as List) Visit.fromJson(raw as Map<String, dynamic>),
    ],
  );

  final int id;
  final int intervalWeeks;
  final List<Visit> visits;
}

/// 다음 예약 초안의 이어 잡기 — 이 방문이 묶음의 마지막이면 같은 간격으로 [count] 번.
class RepeatDraft {
  const RepeatDraft({required this.intervalWeeks, required this.count, required this.startsAt});

  static RepeatDraft? tryParse(Object? raw) {
    if (raw is! Map<String, dynamic>) return null;
    final interval = raw['interval_weeks'];
    final count = raw['count'];
    final startsAt = raw['starts_at'];
    if (interval is! int || count is! int || startsAt is! String) return null;
    return RepeatDraft(intervalWeeks: interval, count: count, startsAt: ShopTime.parse(startsAt));
  }

  final int intervalWeeks;
  final int count;
  final ShopTime startsAt;
}

/// 완료 시트의 [같은 조건으로 N번 더 잡기] — 예약 화면을 [draft] 의 아이·메뉴·소요와 [repeat] 의 간격·횟수로
/// 연다. 첫 회차는 [RepeatDraft.startsAt] 이다(초안의 날짜가 아니다).
class ContinueSeriesDraft {
  const ContinueSeriesDraft(this.draft, this.repeat);

  final NextVisitDraft draft;
  final RepeatDraft repeat;

  RepeatPlan get plan => RepeatPlan(intervalWeeks: repeat.intervalWeeks, count: repeat.count);
}

/// 묶음 예약을 바꿀 때의 범위. [thisOnly] 면 요청에 범위 칸을 싣지 않는다(예전 요청과 같다).
enum SeriesScope { thisOnly, following }

/// 요청에 붙이는 범위 칸 — `이후 전부` 일 때만 싣는다. [family] 가 거짓이면 그 아이의 뒤 회차만이다.
Map<String, dynamic> seriesScopeJson(
  SeriesScope scope, {
  bool family = true,
  List<int> skipVisitIds = const [],
}) => scope == SeriesScope.thisOnly
    ? const {}
    : {'scope': 'following', 'family': family, 'skip_visit_ids': skipVisitIds};

/// 옮기기·고치기에서 걸린 회차(409 `VISIT_SERIES_CONFLICT`). [startsAt] 은 옮겨 갈 시각.
class SeriesConflict {
  const SeriesConflict({
    required this.visitId,
    required this.petId,
    required this.startsAt,
    required this.reason,
  });

  final int visitId;
  final int? petId;
  final ShopTime startsAt;

  /// `taken` · `out_of_range` · `crosses_midnight` — 모르는 값도 그대로 둔다(문구가 일반 글이 된다).
  final String reason;
}

/// 걸린 회차의 목록. 그 오류가 아니거나 모양이 깨졌으면 빈 목록이고, 깨진 줄만 버린다.
List<SeriesConflict> seriesConflictsOf(Object error) {
  if (error is! ApiException || error.code != 'VISIT_SERIES_CONFLICT') return const [];
  final raw = error.details?['conflicts'];
  if (raw is! List) return const [];
  return [
    for (final item in raw)
      if (item is Map<String, dynamic> &&
          item['visit_id'] is int &&
          item['starts_at'] is String &&
          item['reason'] is String)
        SeriesConflict(
          visitId: item['visit_id'] as int,
          petId: item['pet_id'] as int?,
          startsAt: ShopTime.parse(item['starts_at'] as String),
          reason: item['reason'] as String,
        ),
  ];
}

/// 상태 전이의 결과 — 바뀐 방문과, `이후 전부` 취소 뒤 보호자에게 보낼 글.
class TransitionResult {
  const TransitionResult({required this.visits, this.notice = const []});

  final List<Visit> visits;
  final List<BundlePart> notice;
}

/// 보낼 글 토막 목록(`notice`) — 없거나 깨진 토막은 버린다.
List<BundlePart> noticeOf(Object? raw) => [
  if (raw is List)
    for (final part in raw) ?BundlePart.tryParse(part),
];
