/// 예약·방문 API 응답의 JSON 모양(백엔드 `visit` 스포크의 스키마 그대로).
///
/// 테스트가 필요한 칸만 바꿔 쓴다. 시각은 매장 시간대(`+09:00`)가 붙어 온다.
library;

Map<String, dynamic> menuBriefJson({int menuId = 1, String name = '목욕'}) => {
  'menu_id': menuId,
  'name': name,
};

Map<String, dynamic> visitCustomerJson({
  int customerId = 7,
  String? name = '이수진',
  String? phoneMasked = '010-12··-5678',
}) => {'customer_id': customerId, 'name': name, 'phone_masked': phoneMasked};

Map<String, dynamic> visitPetJson({
  int petId = 11,
  String? name = '두부',
  String species = 'dog',
  String breed = '말티푸',
  num weightKg = 4.2,
}) => {
  'pet_id': petId,
  'name': name,
  'species': species,
  'breed': breed,
  'weight_kg': weightKg,
};

/// 시각은 `HH:MM`만 받아 [date]에 붙인다.
Map<String, dynamic> visitJson({
  int visitId = 101,
  String date = '2026-10-02',
  String start = '14:00',
  int durationMinutes = 90,
  String status = 'reserved',
  Map<String, dynamic>? customer,
  Map<String, dynamic>? pet,
  bool ownerOnly = false,
  List<Map<String, dynamic>>? menus,
  String? memo = '발톱 짧게',
  String? cancelReason,
}) {
  final startParts = start.split(':').map(int.parse).toList();
  final endTotal = startParts[0] * 60 + startParts[1] + durationMinutes;
  String two(int n) => n.toString().padLeft(2, '0');
  final end = '${two(endTotal ~/ 60)}:${two(endTotal % 60)}';
  return {
    'visit_id': visitId,
    'customer': customer ?? visitCustomerJson(),
    'pet': ownerOnly ? null : (pet ?? visitPetJson()),
    'starts_at': '${date}T$start:00+09:00',
    'ends_at': '${date}T$end:00+09:00',
    'duration_minutes': durationMinutes,
    'status': status,
    'started_at': status == 'in_progress' || status == 'completed'
        ? '${date}T$start:00+09:00'
        : null,
    'completed_at': status == 'completed' ? '${date}T$end:00+09:00' : null,
    'canceled_at': status == 'canceled' ? '${date}T09:00:00+09:00' : null,
    'cancel_reason': status == 'canceled'
        ? (cancelReason ?? 'customer_request')
        : null,
    'memo': memo,
    'menus': menus ?? [menuBriefJson()],
    'status_changed_by_member_id': status == 'reserved' ? null : 1,
  };
}

Map<String, dynamic> dayItemJson(
  Map<String, dynamic> visit, {
  String? groupKey,
  bool overlapping = false,
  bool unresolved = false,
  bool hasRecord = false,
  String? cover,
  bool reportSent = false,
  int customerCheckCount = 0,
  int petCheckCount = 0,
  List<String>? marks,
}) => {
  'visit': visit,
  'group_key':
      groupKey ??
      '${(visit['customer'] as Map)['customer_id']}@${visit['starts_at']}',
  'overlapping': overlapping,
  'unresolved': unresolved,
  'has_record': hasRecord,
  'cover': cover,
  'report_sent': reportSent,
  'customer_check_count': customerCheckCount,
  'pet_check_count': petCheckCount,
  'marks': marks ?? [if (reportSent) 'report_sent'],
};

Map<String, dynamic> dayJson({
  String date = '2026-10-02',
  bool closedDay = false,
  List<Map<String, dynamic>> items = const [],
  int unpaid = 0,
  int reportUnsent = 0,
  int checks = 0,
}) {
  int count(String status) =>
      items.where((i) => (i['visit'] as Map)['status'] == status).length;
  return {
    'date': date,
    'closed_day': closedDay,
    'counts': {
      'visit_count':
          count('reserved') + count('in_progress') + count('completed'),
      'reserved': count('reserved'),
      'in_progress': count('in_progress'),
      'completed': count('completed'),
      'canceled': count('canceled'),
      'no_show': count('no_show'),
      'unresolved': items.where((i) => i['unresolved'] == true).length,
      'unpaid': unpaid,
      'report_unsent': reportUnsent,
      'checks': checks,
    },
    'items': items,
  };
}

/// 그달의 모든 날. [days]에 준 날만 수·사진을 채운다(`{day: {...}}` — `cover`·`covers`도 여기서 준다).
Map<String, dynamic> calendarJson({
  int year = 2026,
  int month = 9,
  Map<int, Map<String, Object>> days = const {},
  Set<int> closedDays = const {},
  int unresolvedTotal = 0,
  String? oldestUnresolvedDate,
}) {
  final last = DateTime(year, month + 1, 0).day;
  String two(int n) => n.toString().padLeft(2, '0');
  return {
    'month': '$year-${two(month)}',
    'days': [
      for (var d = 1; d <= last; d++)
        {
          'date': '$year-${two(month)}-${two(d)}',
          'visit_count': days[d]?['visit_count'] ?? 0,
          'completed_count': days[d]?['completed_count'] ?? 0,
          'open_count': days[d]?['open_count'] ?? 0,
          'unresolved_count': days[d]?['unresolved_count'] ?? 0,
          'unpaid_count': days[d]?['unpaid_count'] ?? 0,
          'report_unsent_count': days[d]?['report_unsent_count'] ?? 0,
          'closed_day': closedDays.contains(d),
          'cover': days[d]?['cover'],
          'covers': days[d]?['covers'] ?? const <String>[],
        },
    ],
    'unresolved_total': unresolvedTotal,
    'oldest_unresolved_date': oldestUnresolvedDate,
  };
}

/// 정시 칸. [warnings]에 준 시(時)만 경고를 단다(`{14: ['overlap']}`).
Map<String, dynamic> slotsJson({
  String date = '2026-10-02',
  int durationMinutes = 90,
  bool closedDay = false,
  int fromHour = 10,
  int toHour = 19,
  Map<int, List<String>> warnings = const {},
}) {
  String two(int n) => n.toString().padLeft(2, '0');
  return {
    'date': date,
    'duration_minutes': durationMinutes,
    'closed_day': closedDay,
    'slots': [
      for (var h = fromHour; h < toHour; h++)
        {
          'starts_at': '${date}T${two(h)}:00:00+09:00',
          'warnings': warnings[h] ?? const <String>[],
        },
    ],
  };
}

/// `at` 하나를 물었을 때의 응답.
Map<String, dynamic> slotAtJson({
  String date = '2026-10-02',
  String at = '14:00',
  int durationMinutes = 90,
  List<String> warnings = const [],
}) => {
  'date': date,
  'duration_minutes': durationMinutes,
  'closed_day': warnings.contains('closed_day'),
  'slots': [
    {'starts_at': '${date}T$at:00+09:00', 'warnings': warnings},
  ],
};

Map<String, dynamic> defaultsJson({
  int? sourceVisitId = 90,
  int durationMinutes = 90,
  List<Map<String, dynamic>>? menus,
}) => {
  'source_visit_id': sourceVisitId,
  'duration_minutes': durationMinutes,
  'menus': menus ?? [menuBriefJson()],
};

Map<String, dynamic> visitDetailJson({
  Map<String, dynamic>? visit,
  List<Map<String, dynamic>>? group,
  Map<String, dynamic>? previousVisit = const {
    'visit_id': 90,
    'starts_at': '2026-09-02T14:00:00+09:00',
  },
  int noShowCount = 0,
  Map<String, dynamic>? record,
  Map<String, dynamic>? report,
  List<Map<String, dynamic>> checks = const [],
  List<String> marks = const [],
  bool reportSkipped = false,
  Map<String, dynamic>? series,
}) {
  final v = visit ?? visitJson();
  return {
    'visit': v,
    // 서버 계약 — group 은 같은 묶음의 다른 방문(자기 제외)이다.
    'group': group ?? [],
    'previous_visit': previousVisit,
    'no_show_count': noShowCount,
    'record': record,
    'cover': null,
    'report': report ?? reportLinkJson(),
    'checks': checks,
    'marks': marks,
    'report_skipped': reportSkipped,
    'series': series,
  };
}

/// 기록에 붙은 사진 하나. URL 은 서명 URL 모양이다.
Map<String, dynamic> recordMediaJson({
  int mediaId = 51,
  String phase = 'before',
  int sortOrder = 0,
  String kind = 'photo',
  int? durationSeconds,
}) => {
  'media_id': mediaId,
  'kind': kind,
  'phase': phase,
  'sort_order': sortOrder,
  'original_url': 'http://media.test/b/original/shops/3/$mediaId.jpg?sig=a',
  'display_url': 'http://media.test/b/display/shops/3/$mediaId.jpg?sig=a',
  'thumb_url': 'http://media.test/b/thumb/shops/3/$mediaId.jpg?sig=a',
  'width': 3000,
  'height': 2000,
  'duration_seconds': durationSeconds,
};

/// 미용 기록(설계 9절 응답).
Map<String, dynamic> recordJson({
  int visitId = 101,
  double? weightKg,
  String? careNote,
  String? internalNote,
  String? paymentMethod,
  int? totalAmount,
  List<Map<String, dynamic>> items = const [],
  List<Map<String, dynamic>> media = const [],
  int version = 1,
  Map<String, dynamic>? training,
  List<Map<String, dynamic>>? fieldValues,
}) => {
  'visit_id': visitId,
  'weight_kg': weightKg,
  'care_note': careNote,
  'internal_note': internalNote,
  'payment_method': paymentMethod,
  'total_amount': totalAmount,
  'items': items,
  'media': media,
  'version': version,
  // 줄 때만 싣는다 — 키가 없는 예전 응답과 같은 모양이다.
  'training': ?training,
  'field_values': ?fieldValues,
};

/// 기록의 교육 부분 응답(⑰).
Map<String, dynamic> trainingJson({
  int? programId,
  String? programTitle,
  int? sessionNo,
  String? goal,
  List<Map<String, dynamic>> activities = const [],
  List<Map<String, dynamic>> reactions = const [],
  int? tension,
  bool stopped = false,
  String? note,
  String? nextPlan,
  String? homework,
}) => {
  'program_id': programId,
  'program_title': programTitle,
  'session_no': sessionNo,
  'goal': goal,
  'activities': activities,
  'reactions': reactions,
  'tension': tension,
  'stopped': stopped,
  'note': note,
  'next_plan': nextPlan,
  'homework': homework,
};

/// 기록의 매장 칸 값 응답(⑰).
Map<String, dynamic> fieldValueJson({
  int fieldId = 7,
  String section = 'grooming',
  String label = '털 길이',
  String kind = 'number',
  String? unit,
  String? text,
  num? number,
  bool? checked,
}) => {
  'field_id': fieldId,
  'section': section,
  'label': label,
  'kind': kind,
  'unit': unit,
  'text': text,
  'number': number,
  'checked': checked,
};

Map<String, dynamic> _optionJson(
  int id,
  String label,
  int position, {
  String? code,
  bool hidden = false,
}) => {
  'id': id,
  'code': code,
  'label': label,
  'position': position,
  'hidden': hidden,
};

/// 교육 기록 양식 응답(⑰). 기본은 단계 여섯, 기본 칸 아홉이 켜져 있고 매장 칸은 없다.
Map<String, dynamic> trainingFormJson({
  List<Map<String, dynamic>>? levels,
  List<Map<String, dynamic>>? fields,
  List<Map<String, dynamic>>? activities,
  List<Map<String, dynamic>>? situations,
  List<Map<String, dynamic>> groomingFields = const [],
  List<Map<String, dynamic>> trainingFields = const [],
}) {
  const levelNames = ['편안함', '약간 긴장', '긴장', '불안', '심함', '공격'];
  const labels = {
    'program': '프로그램',
    'goal': '오늘의 목표',
    'activities': '오늘 한 교육',
    'reactions': '상황별 긴장 정도',
    'tension': '긴장 정도',
    'stopped': '멈춤',
    'note': '교육 메모',
    'next_plan': '다음에 할 것',
    'homework': '집에서 해 볼 것',
  };
  return {
    'levels':
        levels ??
        [
          for (var i = 0; i < 6; i++)
            {'value': i, 'name': levelNames[i], 'text': '${levelNames[i]}의 뜻'},
        ],
    'fields':
        fields ??
        [
          for (final e in labels.entries)
            {
              'code': e.key,
              'label': e.value,
              'default_label': e.value,
              'hidden': false,
              'hideable': e.key != 'program',
              'report_visible': false,
              'reportable': e.key != 'note' && e.key != 'next_plan',
            },
        ],
    'options': {
      'activity':
          activities ??
          [_optionJson(1, '매트', 1), _optionJson(2, '욕조', 2), _optionJson(3, '놀이', 3)],
      'situation':
          situations ??
          [_optionJson(11, '목욕', 1), _optionJson(12, '드라이', 2), _optionJson(13, '발톱', 3)],
    },
    'record_fields': {'grooming': groomingFields, 'training': trainingFields},
  };
}

/// 양식의 매장 칸 정의 하나(`record_fields` 안).
Map<String, dynamic> recordFieldJson({
  int id = 7,
  String label = '털 길이',
  String kind = 'number',
  String? unit,
  bool reportVisible = false,
  int position = 1,
}) => {
  'id': id,
  'label': label,
  'kind': kind,
  'unit': unit,
  'report_visible': reportVisible,
  'position': position,
};

/// 교육 부분 초안 응답(⑰). 기본은 전부 비어 있다.
Map<String, dynamic> trainingDraftJson({
  List<Map<String, dynamic>> programs = const [],
  int? programId,
  String? goal,
  List<int> activityIds = const [],
  List<int> situationIds = const [],
}) => {
  'programs': programs,
  'program_id': programId,
  'goal': goal,
  'activity_ids': activityIds,
  'situation_ids': situationIds,
};

/// 초안의 프로그램 하나.
Map<String, dynamic> draftProgramJson({
  int id = 31,
  String title = '입질 없는 미용',
  int nextSessionNo = 5,
}) => {'id': id, 'title': title, 'next_session_no': nextSessionNo};

/// 썸네일 서명 URL 모양 — 사진 로더는 서명을 뺀 주소로 캐시한다.
String thumbUrl(int mediaId) =>
    'http://media.test/b/thumb/shops/3/$mediaId.jpg?sig=a';

/// 피드 한 장(설계 9절). 시각은 `HH:MM`만 받아 [date]에 붙인다.
Map<String, dynamic> feedItemJson({
  int visitId = 101,
  String date = '2026-10-02',
  String completedAt = '15:30',
  Map<String, dynamic>? customer,
  Map<String, dynamic>? pet,
  bool ownerOnly = false,
  String? cover,
  List<String> menus = const ['목욕'],
  String? careNote = '귀 청소했어요',
  int mediaCount = 0,
  bool reportSent = false,
  List<String>? marks,
}) => {
  'visit_id': visitId,
  'customer': customer ?? visitCustomerJson(),
  'pet': ownerOnly ? null : (pet ?? visitPetJson()),
  'completed_at': '${date}T$completedAt:00+09:00',
  'cover': cover,
  'menus': menus,
  'care_note': careNote,
  'media_count': mediaCount,
  'report_sent': reportSent,
  'marks': marks ?? [if (reportSent) 'report_sent'],
};

Map<String, dynamic> feedJson({
  List<Map<String, dynamic>> items = const [],
  String? nextCursor,
}) => {'items': items, 'next_cursor': nextCursor};

/// 알림장 링크의 상태(방문 상세의 `report`, 미리보기의 `link`). 안 보냈으면 나머지 칸은 null 이다.
/// 주소는 가짜다 — 진짜 링크에는 토큰이 들어 있어 테스트에 옮겨 적지 않는다.
///
/// [showReview] 는 그 링크에 리뷰 줄을 넣는가(⑫) — 링크가 없으면 null 이다.
Map<String, dynamic> reportLinkJson({
  bool live = false,
  String? firstViewedAt,
  String? expiresAt = '2026-11-01T15:30:00+09:00',
  bool showReview = true,
}) => {
  'show_review': live ? showReview : null,
  'status': live ? 'live' : 'none',
  'url': live ? 'http://127.0.0.1:3010/r/TEST-TOKEN' : null,
  'expires_at': live ? expiresAt : null,
  'first_viewed_at': live ? firstViewedAt : null,
  'created_at': live ? '2026-10-02T15:30:00+09:00' : null,
};

/// 알림장 미리보기의 사진·영상 하나. 뺀 것도 `hidden: true`로 함께 온다.
Map<String, dynamic> reportMediaJson({
  int mediaId = 51,
  String kind = 'photo',
  String phase = 'after',
  bool hidden = false,
  int? durationSeconds,
}) => {
  'media_id': mediaId,
  'kind': kind,
  'phase': phase,
  'hidden': hidden,
  'width': 3000,
  'height': 2000,
  'duration_seconds': durationSeconds,
  'display_url': 'http://media.test/b/display/shops/3/$mediaId.jpg?sig=a',
  'thumb_url': thumbUrl(mediaId),
  'download_url': 'http://media.test/b/original/shops/3/$mediaId.jpg?sig=a',
};

/// 서버의 리뷰 줄 기본 문구(⑫).
const reviewTextDefault = '미용이 마음에 드셨다면 후기를 남겨 주세요';

/// 알림장 설정(응답 모양 — 요청은 `review_text_default` 를 뺀 일곱 칸). 기본값은 서버의 기본값이다.
Map<String, dynamic> reportSettingsJson({
  int? linkDays = 30,
  bool showMenus = true,
  bool showShopInfo = true,
  bool showWeight = false,
  bool showAmount = false,
  String? reviewUrl,
  String? reviewText,
}) => {
  'link_days': linkDays,
  'show_menus': showMenus,
  'show_shop_info': showShopInfo,
  'show_weight': showWeight,
  'show_amount': showAmount,
  'review_url': reviewUrl,
  'review_text': reviewText,
  'review_text_default': reviewTextDefault,
};

/// 가족과 함께 보기 설정(⑫, `guardian-settings`).
Map<String, dynamic> guardianSettingsJson({int familyMax = 3}) => {
  'family_max': familyMax,
  'defaults': {'family_max': 3},
};

/// 알림장 미리보기(GET·PUT 응답). 앱은 `report` 에서 미디어와 케어 메모만 읽는다 — 나머지 칸은
/// 서버가 주는 모양대로 채워 둔다(끈 항목은 null).
///
/// 리뷰 줄(⑫)의 두 칸은 매장이 주소를 넣었을 때만 있다([reviewUrl]) — 미리보기는 그 알림장이 뺐어도 준다.
Map<String, dynamic> visitReportJson({
  List<Map<String, dynamic>> media = const [],
  String? careNote,
  Map<String, dynamic>? link,
  Map<String, dynamic>? settings,
  String? reviewUrl,
  String reviewText = reviewTextDefault,
  Map<String, dynamic>? training,
  List<Map<String, dynamic>>? extras,
}) => {
  'report': {
    'review_url': ?reviewUrl,
    // 줄 때만 싣는다 — 키가 없는 예전 응답과 같은 모양이다(⑰).
    'training': ?training,
    'extras': ?extras,
    if (reviewUrl != null) 'review_text': reviewText,
    'pet_name': '두부',
    'visit_date': '2026-10-02',
    'care_note': careNote,
    'media': media,
    'cover': null,
    'menus': [
      {'name': '목욕', 'amount': null},
    ],
    'total_amount': null,
    'weight_kg': null,
    'shop': {'name': 'Hiss Haus', 'phone': null, 'address': null},
  },
  'link': link ?? reportLinkJson(),
  'settings': settings ?? reportSettingsJson(),
};

/// 알림톡 설정 여덟 칸(overview 의 `settings`). 기본값은 서버가 연동할 때 만드는 값이다.
Map<String, dynamic> notificationSettingsJson({
  bool confirmEnabled = true,
  bool reminderEnabled = true,
  bool reportEnabled = true,
  bool changeEnabled = true,
  bool nextVisitEnabled = false,
  String reminderTime = '18:00',
  int? nextVisitAfterWeeks,
  int nextVisitCooldownDays = 30,
}) => {
  'confirm_enabled': confirmEnabled,
  'reminder_enabled': reminderEnabled,
  'report_enabled': reportEnabled,
  'change_enabled': changeEnabled,
  'next_visit_enabled': nextVisitEnabled,
  'reminder_time': reminderTime,
  'next_visit_after_weeks': nextVisitAfterWeeks,
  'next_visit_cooldown_days': nextVisitCooldownDays,
};

Map<String, dynamic> notificationTemplateJson({
  String kind = 'confirm',
  String status = 'approved',
  String? rejectedReason,
}) => {
  'kind': kind,
  'status': status,
  'rejected_reason': rejectedReason,
  'requested_at': '2026-10-14T10:00:00+09:00',
  'decided_at': status == 'pending' ? null : '2026-10-15T10:00:00+09:00',
};

/// 알림톡 한눈에 보기. 기본은 연동된 매장(설정 기본값, 기본 다섯 종류 승인). 연동되지 않은
/// [channel](none·token_requested·unlinked)이면 설정은 null, 템플릿은 빈 목록이다.
Map<String, dynamic> notificationOverviewJson({
  String channel = 'linked',
  bool senderVerified = false,
  bool smsFallback = false,
  String? senderNumber,
  Map<String, dynamic>? settings,
  List<Map<String, dynamic>>? templates,
}) {
  final linked = channel == 'linked';
  return {
    'channel': {
      'status': channel,
      'linked_at': linked ? '2026-10-14T10:00:00+09:00' : null,
      'sender_number': senderVerified ? (senderNumber ?? '0212345678') : null,
      'sender_verified': senderVerified,
      'sms_fallback_enabled': smsFallback,
    },
    'settings': linked ? (settings ?? notificationSettingsJson()) : null,
    'templates': linked
        ? (templates ??
              [
                for (final kind in const [
                  'confirm',
                  'reminder',
                  'report',
                  'change',
                  'cancel',
                ])
                  notificationTemplateJson(kind: kind),
              ])
        : <Map<String, dynamic>>[],
  };
}

/// 방문의 알림 줄 하나(칸 열 개). `share_text` 는 실패한 줄에만 온다 — 테스트의 글은 가짜다.
Map<String, dynamic> notificationMessageJson({
  int messageId = 1,
  String kind = 'confirm',
  String status = 'sent',
  String? errorKind,
  String? shareText,
  String scheduledAt = '2026-10-02T14:02:00+09:00',
  String? sentAt,
  String? channelUsed,
}) => {
  'message_id': messageId,
  'kind': kind,
  'status': status,
  'channel_used': channelUsed,
  'scheduled_at': scheduledAt,
  'sent_at': sentAt,
  'error_kind': errorKind,
  'canceled_reason': status == 'canceled' ? 'visit_canceled' : null,
  'requested_by_member_id': null,
  'share_text': shareText,
};

/// 사진 발급 응답(설계 7.1).
Map<String, dynamic> issuedUploadJson({int mediaId = 51}) => {
  'media_id': mediaId,
  'puts': {
    'original': 'http://media.test/b/original/shops/3/$mediaId.jpg?put=1',
    'display': 'http://media.test/b/display/shops/3/$mediaId.jpg?put=1',
    'thumb': 'http://media.test/b/thumb/shops/3/$mediaId.jpg?put=1',
  },
  'expires_at': '2026-09-25T10:15:00+09:00',
};

Map<String, dynamic> savedJson(
  List<Map<String, dynamic>> visits, {
  List<String> warnings = const [],
}) => {'visits': visits, 'warnings': warnings};

Map<String, dynamic> nextDraftJson({
  int customerId = 7,
  List<int> petIds = const [11],
  String startsAt = '2026-10-30T14:00:00+09:00',
  int durationMinutes = 90,
  List<Map<String, dynamic>>? menus,
  int intervalWeeks = 4,
  int? cycleWeeks,
  String cycleSource = 'none',
  String? upcomingStartsAt,
  Map<String, dynamic>? repeat,
}) => {
  'customer_id': customerId,
  'pet_ids': petIds,
  'starts_at': startsAt,
  'duration_minutes': durationMinutes,
  'menus': menus ?? [menuBriefJson()],
  'interval_weeks': cycleWeeks ?? intervalWeeks,
  'cycle_weeks': cycleWeeks ?? intervalWeeks,
  'cycle_source': cycleSource,
  'upcoming_starts_at': upcomingStartsAt,
  'repeat': repeat,
};

// ── 반복 예약(⑭) ──

Map<String, dynamic> repeatDefaultsJson({
  int intervalWeeks = 4,
  String source = 'shop',
  int? petId,
  int? cycleWeeks,
  int count = 6,
}) => {
  'interval_weeks': intervalWeeks,
  'source': source,
  'pet_id': petId,
  'cycle_weeks': cycleWeeks,
  'count': count,
};

Map<String, dynamic> occurrenceJson(
  int index,
  String date, {
  String at = '14:00',
  List<String> warnings = const [],
  bool taken = false,
}) => {
  'index': index,
  'starts_at': '${date}T$at:00+09:00',
  'warnings': warnings,
  'taken': taken,
};

/// [first] 부터 [weeks] 주마다 [count] 번 — 날짜만 만들고 경고·막힘은 [warnings]·[taken] 의 번호로 준다.
Map<String, dynamic> repeatPreviewJson({
  String first = '2026-10-02',
  String at = '14:00',
  int weeks = 4,
  int count = 6,
  Map<int, List<String>> warnings = const {},
  Set<int> taken = const {},
  int beyondHorizon = 0,
}) {
  final start = DateTime.parse(first);
  String day(int i) {
    final d = DateTime(start.year, start.month, start.day + 7 * weeks * (i - 1));
    return '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
  }

  return {
    'interval_weeks': weeks,
    'count': count,
    'occurrences': [
      for (var i = 1; i <= count - beyondHorizon; i++)
        occurrenceJson(i, day(i), at: at, warnings: warnings[i] ?? const [], taken: taken.contains(i)),
    ],
    'beyond_horizon': beyondHorizon,
  };
}

Map<String, dynamic> seriesBriefJson({
  int id = 31,
  int intervalWeeks = 4,
  int position = 3,
  int total = 6,
  bool? isLast,
}) => {
  'id': id,
  'interval_weeks': intervalWeeks,
  'position': position,
  'total': total,
  'is_last': isLast ?? position == total,
};

Map<String, dynamic> visitSeriesJson({
  int id = 31,
  int intervalWeeks = 4,
  required List<Map<String, dynamic>> visits,
}) => {'id': id, 'interval_weeks': intervalWeeks, 'visits': visits};

/// 409 `VISIT_SERIES_CONFLICT` 의 바디.
Map<String, dynamic> seriesConflictJson(List<Map<String, dynamic>> conflicts) => {
  'code': 'VISIT_SERIES_CONFLICT',
  'message': '옮길 수 없는 회차가 있어요.',
  'details': {'conflicts': conflicts},
};

Map<String, dynamic> conflictJson(
  int visitId,
  String startsAt, {
  int? petId = 11,
  String reason = 'taken',
}) => {'visit_id': visitId, 'pet_id': petId, 'starts_at': startsAt, 'reason': reason};

/// 다시 올 때가 된 아이 한 줄(⑬). 안내 글은 가짜다 — 진짜 글을 테스트에 옮겨 적지 않는다.
Map<String, dynamic> revisitItemJson({
  int petId = 11,
  String name = '두부',
  String? photoUrl,
  String lastVisitDate = '2026-10-01',
  int lastVisitId = 501,
  int cycleWeeks = 6,
  String cycleSource = 'computed',
  int? lastIntervalWeeks = 6,
  String dueDate = '2026-11-12',
  bool estimated = false,
  String? nudgedOn,
  String message = '안내 글',
}) => {
  'pet': {'pet_id': petId, 'name': name, 'photo_url': photoUrl},
  'last_visit_date': lastVisitDate,
  'last_visit_id': lastVisitId,
  'cycle_weeks': cycleWeeks,
  'cycle_source': cycleSource,
  'last_interval_weeks': lastIntervalWeeks,
  'due_date': dueDate,
  'estimated': estimated,
  'nudged_on': nudgedOn,
  'message': message,
};

Map<String, dynamic> revisitPageJson({
  List<Map<String, dynamic>> items = const [],
  String? nextCursor,
}) => {'items': items, 'next_cursor': nextCursor};

/// 하루 마무리의 한 장(⑬). [paymentMethod]·[totalAmount] 는 결제 장의 채움 값이다.
Map<String, dynamic> wrapUpCardJson({
  String kind = 'unpaid',
  Map<String, dynamic>? visit,
  String? photoUrl,
  int? totalAmount,
  String? paymentMethod,
}) => {
  'kind': kind,
  'visit': visit ?? visitJson(status: kind == 'unresolved' ? 'reserved' : 'completed'),
  'photo_url': photoUrl,
  'prefill': kind == 'unpaid'
      ? {'total_amount': totalAmount, 'payment_method': paymentMethod}
      : null,
};

Map<String, dynamic> wrapUpJson({
  String date = '2026-10-02',
  List<Map<String, dynamic>> cards = const [],
}) => {'date': date, 'cards': cards};

const defaultRevisitMessage =
    '안녕하세요, {매장}에서 연락드려요.\n{아이} 미용한 지 {주}주가 됐어요.\n편하신 날 알려 주시면 예약 잡아 드릴게요.';

Map<String, dynamic> revisitSettingsJson({
  int defaultWeeks = 4,
  int soonDays = 7,
  String? message,
  bool countUnsent = true,
  int sampleVisits = 6,
  int minGapDays = 7,
  bool? autoRest = true,
  int restMonths = 6,
}) => {
  if (autoRest != null) ...{
    'auto_rest': autoRest,
    'rest_after_months': restMonths,
  },
  'default_cycle_weeks': defaultWeeks,
  'revisit_soon_days': soonDays,
  'revisit_message': message,
  'count_unsent_reports': countUnsent,
  'cycle_sample_visits': sampleVisits,
  'cycle_min_gap_days': minGapDays,
  'defaults': {
    'default_cycle_weeks': 4,
    'revisit_soon_days': 7,
    'revisit_message': defaultRevisitMessage,
    'count_unsent_reports': true,
    'cycle_sample_visits': 6,
    'cycle_min_gap_days': 7,
  },
};

Map<String, dynamic> settingsJson({
  String opensAt = '10:00:00',
  String closesAt = '19:00:00',
  int defaultDurationMinutes = 120,
  List<int> closedWeekdays = const [0],
}) => {
  'opens_at': opensAt,
  'closes_at': closesAt,
  'default_duration_minutes': defaultDurationMinutes,
  'closed_weekdays': closedWeekdays,
};

Map<String, dynamic> menuJson({
  int menuId = 1,
  String name = '목욕',
  int? defaultDurationMinutes = 60,
  int sortOrder = 1,
  bool archived = false,
  int? price,
  bool isTraining = false,
}) => {
  'menu_id': menuId,
  'name': name,
  'default_duration_minutes': defaultDurationMinutes,
  'sort_order': sortOrder,
  'archived': archived,
  'price': price,
  'is_training': isTraining,
};

/// 기본 메뉴 다섯(서버가 매장을 처음 쓸 때 넣는 것).
List<Map<String, dynamic>> defaultMenusJson() => [
  menuJson(menuId: 1, name: '목욕', defaultDurationMinutes: 60, sortOrder: 1),
  menuJson(menuId: 2, name: '위생', defaultDurationMinutes: 60, sortOrder: 2),
  menuJson(menuId: 3, name: '부분 미용', defaultDurationMinutes: 90, sortOrder: 3),
  menuJson(menuId: 4, name: '전체 미용', defaultDurationMinutes: 150, sortOrder: 4),
  menuJson(menuId: 5, name: '스포팅', defaultDurationMinutes: 120, sortOrder: 5),
];

/// 카톡 예약 초안 응답(③-A3). 후보가 없으면 `candidates: []`.
Map<String, dynamic> visitDraftJson({
  String? date = '2026-10-02',
  String? time = '14:00',
  List<Map<String, dynamic>>? candidates,
  List<int> petIds = const [11],
  List<int> menuIds = const [1],
  bool guessedDate = false,
  bool guessedTime = false,
  bool guessedWho = false,
  bool guessedMenu = false,
}) => {
  'date': date,
  'time': time,
  'customer_candidates': candidates ?? [draftCandidateJson()],
  'pet_ids': petIds,
  'menu_ids': menuIds,
  'guessed': {
    'date': guessedDate,
    'time': guessedTime,
    'who': guessedWho,
    'menu': guessedMenu,
  },
};

Map<String, dynamic> draftCandidateJson({
  int customerId = 7,
  String name = '이수진',
  String phoneMasked = '010-12··-5678',
  List<Map<String, dynamic>>? pets,
  List<int> matchedPetIds = const [11],
}) => {
  'customer_id': customerId,
  'name': name,
  'phone_masked': phoneMasked,
  'pets': pets ?? [draftPetJson()],
  'matched_pet_ids': matchedPetIds,
};

Map<String, dynamic> draftPetJson({int petId = 11, String name = '두부'}) => {
  'pet_id': petId,
  'name': name,
};

/// 확인할 것 한 줄(③-B) — `{code, scope, detail}`.
Map<String, dynamic> checkJson(
  String code, {
  String scope = 'customer',
  Map<String, dynamic> detail = const {},
}) => {'code': code, 'scope': scope, 'detail': detail};

/// 예약 등록의 미리 보기 응답.
Map<String, dynamic> checksPreviewJson({
  List<Map<String, dynamic>> customer = const [],
  Map<int, List<Map<String, dynamic>>> pets = const {},
}) => {
  'customer': customer,
  'pets': [
    for (final e in pets.entries) {'pet_id': e.key, 'checks': e.value},
  ],
};

Map<String, dynamic> programSummaryJson({
  int id = 31,
  String title = '입질 없는 미용',
  bool active = true,
  String startedOn = '2026-11-01',
  String? endedOn,
  int sessionCount = 0,
  String? lastSessionOn,
}) => {
  'id': id,
  'title': title,
  'active': active,
  'started_on': startedOn,
  'ended_on': endedOn,
  'session_count': sessionCount,
  'last_session_on': lastSessionOn,
};

Map<String, dynamic> programListJson({
  List<Map<String, dynamic>> programs = const [],
  int unlinkedCount = 0,
}) => {'programs': programs, 'unlinked_count': unlinkedCount};

Map<String, dynamic> programReactionJson({
  int optionId = 5,
  String label = '드라이기',
  int level = 3,
}) => {'option_id': optionId, 'label': label, 'level': level};

Map<String, dynamic> programProgressJson({
  int optionId = 5,
  String label = '드라이기',
  int first = 5,
  int? now,
}) => {'option_id': optionId, 'label': label, 'first': first, 'now': now};

Map<String, dynamic> programSessionJson({
  int visitId = 101,
  int sessionNo = 1,
  String date = '2026-11-05',
  List<String> activities = const [],
  int? tension,
  bool stopped = false,
  String? noteHead,
}) => {
  'visit_id': visitId,
  'session_no': sessionNo,
  'date': date,
  'activities': activities,
  'tension': tension,
  'stopped': stopped,
  'note_head': noteHead,
};

Map<String, dynamic> programJson({
  int id = 31,
  int petId = 11,
  String title = '입질 없는 미용',
  String? name = '입질 없는 미용',
  String? goal,
  String? background,
  String startedOn = '2026-11-01',
  String? endedOn,
  String? endNote,
  int version = 1,
  List<Map<String, dynamic>> baseline = const [],
  List<Map<String, dynamic>> progress = const [],
  List<Map<String, dynamic>> sessions = const [],
}) => {
  'id': id,
  'pet_id': petId,
  'title': title,
  'name': name,
  'goal': goal,
  'background': background,
  'started_on': startedOn,
  'ended_on': endedOn,
  'end_note': endNote,
  'active': endedOn == null,
  'version': version,
  'baseline': baseline,
  'progress': progress,
  'sessions': sessions,
};
