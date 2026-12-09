/// 미용 기록(④)의 응답·요청 모델. 메모·금액이 로그에 찍히지 않도록 `toString`을 오버라이드하지 않는다.
library;

/// 결제 수단. 서버에는 [code]를 보낸다.
enum PaymentMethod {
  card('card'),
  cash('cash'),
  transfer('transfer');

  const PaymentMethod(this.code);

  final String code;

  static PaymentMethod? fromCode(String? code) =>
      code == null ? null : values.firstWhere((m) => m.code == code);
}

/// 사진이 미용 전인지 후인지.
enum MediaPhase {
  before('before'),
  after('after');

  const MediaPhase(this.code);

  final String code;

  static MediaPhase fromCode(String code) =>
      values.firstWhere((p) => p.code == code);
}

/// 사진·영상. 영상은 ④-3 에서 올리고, 지금은 받아서 보여 주기만 한다.
enum MediaKind {
  photo('photo'),
  video('video');

  const MediaKind(this.code);

  final String code;

  static MediaKind fromCode(String code) =>
      values.firstWhere((k) => k.code == code);
}

/// 기록의 실제 메뉴와 받은 금액.
class RecordItem {
  const RecordItem({
    required this.menuId,
    required this.name,
    required this.amount,
  });

  factory RecordItem.fromJson(Map<String, dynamic> json) => RecordItem(
    menuId: json['menu_id'] as int,
    name: json['name'] as String,
    amount: json['amount'] as int,
  );

  final int menuId;
  final String name;
  final int amount;
}

/// 기록에 붙은 사진·영상 하나. URL 은 서명 URL 이라 하루 뒤 바뀐다(캐시 키는 사진 로더가 정한다).
class RecordMedia {
  const RecordMedia({
    required this.mediaId,
    required this.kind,
    required this.phase,
    required this.sortOrder,
    required this.originalUrl,
    required this.displayUrl,
    required this.thumbUrl,
    required this.width,
    required this.height,
    required this.durationSeconds,
  });

  factory RecordMedia.fromJson(Map<String, dynamic> json) => RecordMedia(
    mediaId: json['media_id'] as int,
    kind: MediaKind.fromCode(json['kind'] as String),
    phase: MediaPhase.fromCode(json['phase'] as String),
    sortOrder: json['sort_order'] as int,
    originalUrl: json['original_url'] as String,
    displayUrl: json['display_url'] as String?,
    thumbUrl: json['thumb_url'] as String,
    width: json['width'] as int,
    height: json['height'] as int,
    durationSeconds: json['duration_seconds'] as int?,
  );

  final int mediaId;
  final MediaKind kind;
  final MediaPhase phase;
  final int sortOrder;
  final String originalUrl;

  /// 영상이면 null.
  final String? displayUrl;

  /// 영상이면 포스터.
  final String thumbUrl;
  final int width;
  final int height;
  final int? durationSeconds;
}

/// 방문 하나의 미용 기록. [version]은 다음 전체 교체에 그대로 보낸다(설계 8절).
class VisitRecord {
  const VisitRecord({
    required this.visitId,
    required this.weightKg,
    required this.careNote,
    required this.internalNote,
    required this.paymentMethod,
    required this.totalAmount,
    required this.items,
    required this.media,
    required this.version,
    this.training,
    this.fieldValues = const [],
  });

  factory VisitRecord.fromJson(Map<String, dynamic> json) => VisitRecord(
    visitId: json['visit_id'] as int,
    weightKg: (json['weight_kg'] as num?)?.toDouble(),
    careNote: json['care_note'] as String?,
    internalNote: json['internal_note'] as String?,
    paymentMethod: PaymentMethod.fromCode(json['payment_method'] as String?),
    totalAmount: json['total_amount'] as int?,
    items: [
      for (final e in json['items'] as List)
        RecordItem.fromJson(e as Map<String, dynamic>),
    ],
    media: [
      for (final e in json['media'] as List)
        RecordMedia.fromJson(e as Map<String, dynamic>),
    ],
    version: json['version'] as int,
    // 키가 없는 예전 응답은 교육 부분이 없고 칸 값이 비어 있다.
    training: json['training'] == null
        ? null
        : RecordTraining.fromJson(json['training'] as Map<String, dynamic>),
    fieldValues: [
      for (final e in (json['field_values'] as List?) ?? const [])
        ?RecordFieldValue.tryParse(e),
    ],
  );

  final int visitId;
  final double? weightKg;

  /// 알림장(⑤)에 그대로 실리는 공개 메모.
  final String? careNote;

  /// 매장만 보는 메모.
  final String? internalNote;
  final PaymentMethod? paymentMethod;

  /// 받은 돈 — 항목 합과 따로 저장한다(할인은 이 값을 고쳐 표현한다).
  final int? totalAmount;
  final List<RecordItem> items;

  /// 전 → 후, 칸마다 순서대로.
  final List<RecordMedia> media;
  final int version;

  /// 교육 부분(⑰). 있으면 열려 있는 것이다. 없으면 null.
  final RecordTraining? training;

  /// 매장이 더한 칸의 값(두 부분 모두). 읽지 못하는 종류는 버렸다.
  final List<RecordFieldValue> fieldValues;
}

/// 한 것·상황의 항목 하나(이름은 그때의 이름이다).
class TrainingOptionRef {
  const TrainingOptionRef({required this.id, required this.label});

  factory TrainingOptionRef.fromJson(Map<String, dynamic> json) =>
      TrainingOptionRef(id: json['id'] as int, label: json['label'] as String);

  final int id;
  final String label;
}

/// 상황 하나의 긴장 정도(0~5).
class TrainingReaction {
  const TrainingReaction({
    required this.optionId,
    required this.label,
    required this.level,
  });

  factory TrainingReaction.fromJson(Map<String, dynamic> json) =>
      TrainingReaction(
        optionId: json['option_id'] as int,
        label: json['label'] as String,
        level: json['level'] as int,
      );

  final int optionId;
  final String label;
  final int level;
}

/// 기록의 교육 부분(⑰). 글이 로그에 찍히지 않도록 `toString`을 오버라이드하지 않는다.
class RecordTraining {
  const RecordTraining({
    required this.programId,
    required this.programTitle,
    required this.sessionNo,
    required this.goal,
    required this.activities,
    required this.reactions,
    required this.tension,
    required this.stopped,
    required this.note,
    required this.nextPlan,
    required this.homework,
  });

  factory RecordTraining.fromJson(Map<String, dynamic> json) => RecordTraining(
    programId: json['program_id'] as int?,
    programTitle: json['program_title'] as String?,
    sessionNo: json['session_no'] as int?,
    goal: json['goal'] as String?,
    activities: [
      for (final e in json['activities'] as List)
        TrainingOptionRef.fromJson(e as Map<String, dynamic>),
    ],
    reactions: [
      for (final e in json['reactions'] as List)
        TrainingReaction.fromJson(e as Map<String, dynamic>),
    ],
    tension: json['tension'] as int?,
    stopped: json['stopped'] as bool,
    note: json['note'] as String?,
    nextPlan: json['next_plan'] as String?,
    homework: json['homework'] as String?,
  );

  final int? programId;
  final String? programTitle;
  final int? sessionNo;
  final String? goal;
  final List<TrainingOptionRef> activities;
  final List<TrainingReaction> reactions;

  /// 0 과 null 은 다르다.
  final int? tension;
  final bool stopped;
  final String? note;
  final String? nextPlan;
  final String? homework;
}

/// 매장 칸의 종류. 서버 글자는 `text`·`number`·`check`.
enum FieldKind {
  text,
  number,
  check;

  static FieldKind? tryCode(String? code) {
    for (final k in values) {
      if (k.name == code) return k;
    }
    return null;
  }
}

/// 매장 칸이 놓인 부분.
enum FieldSection {
  grooming,
  training;

  static FieldSection? tryCode(String? code) {
    for (final s in values) {
      if (s.name == code) return s;
    }
    return null;
  }
}

/// 매장 칸 하나의 저장된 값. 값은 종류에 맞는 칸 하나만 찬다.
class RecordFieldValue {
  const RecordFieldValue({
    required this.fieldId,
    required this.section,
    required this.label,
    required this.kind,
    required this.unit,
    required this.text,
    required this.number,
    required this.checked,
  });

  final int fieldId;
  final FieldSection section;
  final String label;
  final FieldKind kind;
  final String? unit;
  final String? text;
  final double? number;
  final bool? checked;

  /// 모르는 `kind`·`section` 과 깨진 모양은 null(버린다) — 서버가 종류를 더해도 옛 앱이 죽지 않게.
  static RecordFieldValue? tryParse(Object? json) {
    if (json is! Map) return null;
    final id = json['field_id'];
    final section = FieldSection.tryCode(json['section'] as String?);
    final kind = FieldKind.tryCode(json['kind'] as String?);
    final label = json['label'];
    final number = json['number'];
    if (id is! int ||
        section == null ||
        kind == null ||
        label is! String ||
        json['unit'] is! String? ||
        json['text'] is! String? ||
        number is! num? ||
        json['checked'] is! bool?) {
      return null;
    }
    return RecordFieldValue(
      fieldId: id,
      section: section,
      label: label,
      kind: kind,
      unit: json['unit'] as String?,
      text: json['text'] as String?,
      number: number?.toDouble(),
      checked: json['checked'] as bool?,
    );
  }
}

/// 교육 부분을 저장할 때 보내는 값. 글이 로그에 찍히지 않도록 `toString`을 오버라이드하지 않는다.
class TrainingInput {
  const TrainingInput({
    required this.programId,
    required this.goal,
    required this.note,
    required this.nextPlan,
    required this.homework,
    required this.activityIds,
    required this.reactions,
    required this.tension,
    required this.stopped,
  });

  final int? programId;
  final String? goal;
  final String? note;
  final String? nextPlan;
  final String? homework;
  final List<int> activityIds;
  final List<({int optionId, int level})> reactions;
  final int? tension;
  final bool stopped;

  Map<String, dynamic> toJson() => {
    'program_id': programId,
    'goal': goal,
    'note': note,
    'next_plan': nextPlan,
    'homework': homework,
    'activity_ids': activityIds,
    'reactions': [
      for (final r in reactions) {'option_id': r.optionId, 'level': r.level},
    ],
    'tension': tension,
    'stopped': stopped,
  };
}

/// 매장 칸 값 하나를 저장할 때 보내는 값 — `field_id` 와 채운 칸 하나만 싣는다.
class FieldValueInput {
  const FieldValueInput({
    required this.fieldId,
    this.text,
    this.number,
    this.checked,
  });

  final int fieldId;
  final String? text;
  final double? number;
  final bool? checked;

  Map<String, dynamic> toJson() => {
    'field_id': fieldId,
    'text': ?text,
    'number': ?number,
    'checked': ?checked,
  };
}

/// 교육 부분을 저장에서 어떻게 할지. [TrainingPatch.set] 은 이 값으로 바꾸고,
/// [TrainingPatch.remove] 는 지운다. 주지 않으면(null) 서버가 지금 값을 둔다.
class TrainingPatch {
  const TrainingPatch.set(TrainingInput this.value);
  const TrainingPatch.remove() : value = null;

  final TrainingInput? value;
}

/// 기록 안에서 사진 하나의 자리.
class MediaPlacement {
  const MediaPlacement({
    required this.mediaId,
    required this.phase,
    required this.sortOrder,
  });

  final int mediaId;
  final MediaPhase phase;
  final int sortOrder;

  Map<String, dynamic> toJson() => {
    'media_id': mediaId,
    'phase': phase.code,
    'sort_order': sortOrder,
  };
}

/// 기록 전체 교체 요청. 비운 칸은 지운다. [version]은 읽은 기록의 버전(기록이 없었으면 null).
class RecordInput {
  const RecordInput({
    required this.version,
    required this.weightKg,
    required this.careNote,
    required this.internalNote,
    required this.paymentMethod,
    required this.totalAmount,
    required this.items,
    required this.media,
    this.training,
    this.fieldValues,
  });

  final int? version;
  final double? weightKg;
  final String? careNote;
  final String? internalNote;
  final PaymentMethod? paymentMethod;
  final int? totalAmount;

  /// (메뉴 ID, 금액).
  final List<({int menuId, int amount})> items;
  final List<MediaPlacement> media;

  /// null 이면 키를 싣지 않는다 — 서버가 지금 값을 둔다(모르면 보내지 않는다).
  final TrainingPatch? training;

  /// null 이면 키를 싣지 않는다. 빈 목록이면 서버가 칸 값을 모두 지운다.
  final List<FieldValueInput>? fieldValues;

  Map<String, dynamic> toJson() => {
    'version': ?version,
    'weight_kg': weightKg,
    'care_note': careNote,
    'internal_note': internalNote,
    'payment_method': paymentMethod?.code,
    'total_amount': totalAmount,
    'items': [
      for (final i in items) {'menu_id': i.menuId, 'amount': i.amount},
    ],
    'media': [for (final m in media) m.toJson()],
    if (training != null) 'training': training!.value?.toJson(),
    if (fieldValues != null)
      'field_values': [for (final v in fieldValues!) v.toJson()],
  };
}
