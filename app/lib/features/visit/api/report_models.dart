/// 미용 알림장(⑤)의 응답·요청 모델. 화면이 쓰는 칸만 읽는다. 메모와 링크 주소(토큰이 들어 있다)가
/// 로그에 찍히지 않도록 `toString`을 오버라이드하지 않는다.
library;

import '../../../core/time/shop_time.dart';
import 'record_models.dart';

ShopTime? _time(Object? value) =>
    value == null ? null : ShopTime.parse(value as String);

/// 알림장 링크의 상태(방문 상세의 `report`, 미리보기의 `link`). 살아 있지 않으면 나머지는 null.
class ReportLink {
  const ReportLink({
    required this.live,
    required this.url,
    required this.expiresAt,
    required this.firstViewedAt,
    required this.createdAt,
    this.showReview,
  });

  factory ReportLink.fromJson(Map<String, dynamic> json) => ReportLink(
    live: json['status'] == 'live',
    url: json['url'] as String?,
    expiresAt: _time(json['expires_at']),
    firstViewedAt: _time(json['first_viewed_at']),
    createdAt: _time(json['created_at']),
    showReview: json['show_review'] is bool
        ? json['show_review'] as bool
        : null,
  );

  /// 보호자가 열 수 있는 링크가 있다('보냄').
  final bool live;

  /// 공유 시트에 넘길 주소. 토큰이 들어 있다 — 로그·오류 문구에 싣지 않는다.
  final String? url;

  /// null 이면 기간이 없다(계속).
  final ShopTime? expiresAt;

  /// 보호자가 처음 연 시각. 아직 안 열었으면 null.
  final ShopTime? firstViewedAt;

  /// 링크를 만든 시각 — '보냄'의 시점이다.
  final ShopTime? createdAt;

  /// 이 알림장에 리뷰 남기기 줄을 넣는가(⑫). 링크가 없거나 예전 서버면 null.
  final bool? showReview;
}

/// 미리보기 격자의 사진·영상 하나.
class ReportMedia {
  const ReportMedia({
    required this.mediaId,
    required this.kind,
    required this.phase,
    required this.hidden,
    required this.durationSeconds,
    required this.thumbUrl,
  });

  factory ReportMedia.fromJson(Map<String, dynamic> json) => ReportMedia(
    mediaId: json['media_id'] as int,
    kind: MediaKind.fromCode(json['kind'] as String),
    phase: MediaPhase.fromCode(json['phase'] as String),
    hidden: json['hidden'] as bool,
    durationSeconds: json['duration_seconds'] as int?,
    thumbUrl: json['thumb_url'] as String,
  );

  final int mediaId;
  final MediaKind kind;
  final MediaPhase phase;

  /// 알림장에서 뺀 것.
  final bool hidden;
  final int? durationSeconds;

  /// 영상이면 포스터.
  final String thumbUrl;
}

/// 알림장 설정. 요청은 일곱 칸 전체 교체(⑫ 의 리뷰 주소·문구 포함), 응답에는 기본 문구가 더 있다.
class ReportSettings {
  const ReportSettings({
    required this.linkDays,
    required this.showMenus,
    required this.showShopInfo,
    required this.showWeight,
    required this.showAmount,
    this.reviewUrl,
    this.reviewText,
    this.reviewTextDefault,
  });

  factory ReportSettings.fromJson(Map<String, dynamic> json) => ReportSettings(
    linkDays: json['link_days'] as int?,
    showMenus: json['show_menus'] as bool,
    showShopInfo: json['show_shop_info'] as bool,
    showWeight: json['show_weight'] as bool,
    showAmount: json['show_amount'] as bool,
    reviewUrl: json['review_url'] as String?,
    reviewText: json['review_text'] as String?,
    reviewTextDefault: json['review_text_default'] as String?,
  );

  /// 링크 기간(일) — 7·30, null 이면 무기한.
  final int? linkDays;
  final bool showMenus;
  final bool showShopInfo;
  final bool showWeight;
  final bool showAmount;

  /// 알림장 끝의 리뷰 남기기 줄(⑫). null 이면 줄이 없다.
  final String? reviewUrl;

  /// 매장이 고친 리뷰 문구. null 이면 기본 문구가 나간다.
  final String? reviewText;

  /// 서버의 기본 문구(읽기 전용 — 보내지 않는다). 예전 서버면 null.
  final String? reviewTextDefault;

  /// 무기한(null)도 칸을 그대로 보낸다. 리뷰 두 칸도 늘 싣는다 — 빠지면 서버가 지금 값을 두지만(예전 앱),
  /// 이 앱은 화면이 보이는 값 그대로 보낸다. null 은 지우기다.
  Map<String, dynamic> toJson() => {
    'link_days': linkDays,
    'show_menus': showMenus,
    'show_shop_info': showShopInfo,
    'show_weight': showWeight,
    'show_amount': showAmount,
    'review_url': reviewUrl,
    'review_text': reviewText,
  };
}

/// 가족과 함께 보기 설정(⑫ — `guardian-settings`). 고객 한 명당 함께 볼 수 있는 가족 수(0~10, 0 이면 초대가 없다).
class GuardianSettings {
  const GuardianSettings({
    required this.familyMax,
    required this.defaultFamilyMax,
  });

  factory GuardianSettings.fromJson(
    Map<String, dynamic> json,
  ) => GuardianSettings(
    familyMax: json['family_max'] as int,
    defaultFamilyMax:
        (json['defaults'] as Map<String, dynamic>?)?['family_max'] as int? ?? 3,
  );

  /// 범위 — 서버와 같다.
  static const min = 0;
  static const max = 10;

  final int familyMax;
  final int defaultFamilyMax;
}

/// 알림장 교육 부분의 글 한 줄(목표·멈춤·집에서 해 볼 것).
class ReportTrainingLine {
  const ReportTrainingLine({required this.label, required this.text});

  final String label;
  final String text;

  static ReportTrainingLine? tryParse(Object? json) {
    if (json is! Map) return null;
    final label = json['label'];
    final text = json['text'];
    return label is String && text is String
        ? ReportTrainingLine(label: label, text: text)
        : null;
  }
}

/// 한 것처럼 여러 낱말을 잇는 줄. 빈 목록은 줄이 아니다.
class ReportTrainingList {
  const ReportTrainingList({required this.label, required this.items});

  final String label;
  final List<String> items;

  static ReportTrainingList? tryParse(Object? json) {
    if (json is! Map) return null;
    final label = json['label'];
    final items = json['items'];
    if (label is! String || items is! List || items.isEmpty) return null;
    if (items.any((e) => e is! String)) return null;
    return ReportTrainingList(label: label, items: items.cast<String>());
  }
}

/// 긴장 정도 한 줄. 상황별의 한 줄이면 [label] 이 상황 이름이다.
class ReportTrainingLevel {
  const ReportTrainingLevel({
    required this.label,
    required this.level,
    required this.name,
  });

  final String label;
  final int level;
  final String name;

  static ReportTrainingLevel? tryParse(Object? json) {
    if (json is! Map) return null;
    final label = json['label'];
    final level = json['level'];
    final name = json['name'];
    return label is String && level is int && name is String
        ? ReportTrainingLevel(label: label, level: level, name: name)
        : null;
  }
}

/// 상황별 긴장 정도. 깨진 상황은 버리고, 남은 것이 없으면 줄이 아니다.
class ReportTrainingReactions {
  const ReportTrainingReactions({required this.label, required this.items});

  final String label;
  final List<ReportTrainingLevel> items;

  static ReportTrainingReactions? tryParse(Object? json) {
    if (json is! Map) return null;
    final label = json['label'];
    final raw = json['items'];
    if (label is! String || raw is! List) return null;
    final items = [for (final e in raw) ?ReportTrainingLevel.tryParse(e)];
    return items.isEmpty
        ? null
        : ReportTrainingReactions(label: label, items: items);
  }
}

/// 매장 칸 하나의 이름과 값(알림장에 보이는 것).
class ReportExtra {
  const ReportExtra({required this.label, required this.value});

  final String label;
  final String value;

  static ReportExtra? tryParse(Object? json) {
    if (json is! Map) return null;
    final label = json['label'];
    final value = json['value'];
    return label is String && value is String
        ? ReportExtra(label: label, value: value)
        : null;
  }
}

List<ReportExtra> _extras(Object? json) => json is List
    ? [for (final e in json) ?ReportExtra.tryParse(e)]
    : const [];

/// 알림장의 교육 부분. 나가지 않는 줄은 null 이다. 글이 로그에 찍히지 않도록 `toString` 을 쓰지 않는다.
class ReportTraining {
  const ReportTraining({
    this.program,
    this.goal,
    this.activities,
    this.tension,
    this.reactions,
    this.stopped,
    this.homework,
    this.extras = const [],
  });

  final String? program;
  final ReportTrainingLine? goal;
  final ReportTrainingList? activities;
  final ReportTrainingLevel? tension;
  final ReportTrainingReactions? reactions;
  final ReportTrainingLine? stopped;
  final ReportTrainingLine? homework;
  final List<ReportExtra> extras;

  /// 모양이 깨진 줄은 그 줄만 null. 남은 줄이 하나도 없으면 null.
  static ReportTraining? tryParse(Object? json) {
    if (json is! Map) return null;
    final program = json['program'];
    final training = ReportTraining(
      program: program is String ? program : null,
      goal: ReportTrainingLine.tryParse(json['goal']),
      activities: ReportTrainingList.tryParse(json['activities']),
      tension: ReportTrainingLevel.tryParse(json['tension']),
      reactions: ReportTrainingReactions.tryParse(json['reactions']),
      stopped: ReportTrainingLine.tryParse(json['stopped']),
      homework: ReportTrainingLine.tryParse(json['homework']),
      extras: _extras(json['extras']),
    );
    final empty =
        training.program == null &&
        training.goal == null &&
        training.activities == null &&
        training.tension == null &&
        training.reactions == null &&
        training.stopped == null &&
        training.homework == null &&
        training.extras.isEmpty;
    return empty ? null : training;
  }
}

/// 미리보기(GET·PUT 응답 `{report, link, settings}`).
class VisitReportPreview {
  const VisitReportPreview({
    required this.media,
    required this.careNote,
    required this.link,
    required this.settings,
    this.reviewUrl,
    this.reviewText,
    this.training,
    this.extras = const [],
  });

  factory VisitReportPreview.fromJson(Map<String, dynamic> json) {
    final report = json['report'] as Map<String, dynamic>;
    return VisitReportPreview(
      media: [
        for (final e in report['media'] as List)
          ReportMedia.fromJson(e as Map<String, dynamic>),
      ],
      careNote: report['care_note'] as String?,
      link: ReportLink.fromJson(json['link'] as Map<String, dynamic>),
      settings: ReportSettings.fromJson(
        json['settings'] as Map<String, dynamic>,
      ),
      reviewUrl: report['review_url'] as String?,
      reviewText: report['review_text'] as String?,
      training: ReportTraining.tryParse(report['training']),
      extras: _extras(report['extras']),
    );
  }

  /// 후 → 전, 그 안에서 순서대로. 뺀 것도 `hidden: true`로 함께 온다.
  final List<ReportMedia> media;
  final String? careNote;
  final ReportLink link;

  /// 지금 매장 설정 — "함께 보이는 항목"과 기간 안내를 이것으로 그린다.
  final ReportSettings settings;

  /// 매장이 넣은 리뷰 주소(⑫) — 넣었을 때만 있다(그 알림장이 뺐어도 미리보기에는 온다).
  final String? reviewUrl;

  /// 리뷰 줄의 문구(서버가 기본 문구를 채워 준다). [reviewUrl] 이 없으면 null.
  final String? reviewText;

  /// 나갈 교육 줄(⑰). 나갈 줄이 없거나 예전 서버면 null.
  final ReportTraining? training;

  /// 미용 부분의 매장 칸 가운데 보이는 것(⑰).
  final List<ReportExtra> extras;
}
