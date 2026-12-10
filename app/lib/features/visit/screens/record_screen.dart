import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show ScrollCacheExtent;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/error/api_exception.dart';
import '../../../core/error/async_body.dart';
import '../../../core/error/error_messages.dart';
import '../../../core/proxy/speech_recognizer.dart';
import '../../../core/router/screen_keys.dart';
import '../../../design/app_theme.dart';
import '../../../design/tokens/app_colors.dart';
import '../../../design/tokens/app_spacing.dart';
import '../../../design/tokens/app_typography.dart';
import '../../../design/widgets/leave_guard.dart';
import '../../../design/widgets/app_back_button.dart';
import '../../../design/widgets/app_button.dart';
import '../../../design/widgets/app_card.dart';
import '../../../design/widgets/app_choice_chip.dart';
import '../../../design/widgets/app_error_retry.dart';
import '../../../design/widgets/app_mic_button.dart';
import '../../../design/widgets/app_sheet.dart';
import '../../../design/widgets/app_snack_bar.dart';
import '../../../l10n/app_strings.dart';
import '../../auth/state/shop_selection.dart';
import '../../customer/state/customer_input.dart';
import '../api/record_models.dart';
import '../api/training_models.dart';
import '../api/visit_models.dart';
import '../state/dictation.dart';
import '../state/record_rules.dart';
import '../state/training_rules.dart';
import '../state/visit_commands.dart';
import '../state/visit_providers.dart';
import 'program_sheets.dart';
import 'record_field_inputs.dart';
import 'record_photos.dart';
import 'record_training_section.dart';
import 'record_training_sheets.dart';
import 'record_training_state.dart';
import 'visit_labels.dart';

/// 폼의 목록이 화면 밖에도 미리 그려 두는 길이 — 폼 전체보다 길다.
const _wholeForm = 100000.0;

/// 미용 기록 — 완료 흐름과 [기록 수정]이 같은 폼이다(설계 10.1 ④).
///
/// 사진 줄(붙은 사진 · 올리는 중 · 추가), 몸무게, 실제 메뉴와 금액, 총액, 결제 수단, 케어 메모, 내부 메모.
/// [completing]이면 저장 버튼이 "완료하기"(기록 저장 → 같은 묶음 완료)이고 맨 아래 "나중에 적고 완료"가
/// 있다. 완료했으면 `true`로 닫힌다 — 부른 화면이 다음 예약 시트를 띄운다.
///
/// 케어 메모·내부 메모는 제목 줄의 마이크로 받아쓴다(④-3b). 한 번에 한 칸만 듣고, 다른 칸으로 옮기거나
/// 화면을 나가거나 앱이 뒤로 가면 듣던 것을 `cancel` 한다(회색 글은 굳혀 둔다).
///
/// 올리는 중이어도 저장을 막지 않는다. 저장은 이미 붙은 사진만 보내고 남은 사진은 대기열이 덧붙인다.
/// 그 사이 붙은 사진 때문에 버전이 어긋나면(409) 다시 읽어 새 사진만 더하고 한 번 더 보낸다(설계 8절).
class RecordScreen extends ConsumerStatefulWidget {
  const RecordScreen({
    super.key,
    required this.visitId,
    this.completing = false,
  });

  final int visitId;
  final bool completing;

  @override
  ConsumerState<RecordScreen> createState() => _RecordScreenState();
}

class _RecordScreenState extends ConsumerState<RecordScreen> {
  bool _started = false;
  final _weight = TextEditingController();
  final _total = TextEditingController();
  late final DictationSlot _care;
  late final DictationSlot _internal;
  late final RecordTrainingState _t;
  late final AppLifecycleListener _lifecycle;

  /// 칸마다 마지막으로 스낵바에 띄운 오류 — 알림이 거듭 와도 한 번만 띄운다.
  final _shownErrors = <Dictation, SpeechErrorCode>{};

  /// 고른 메뉴(고른 순서)와 메뉴마다의 금액 칸.
  final _lines = <({int menuId, String name})>[];
  final _amounts = <int, TextEditingController>{};

  /// 총액을 직접 고쳤는지. 고치기 전에는 항목 합을 따라간다.
  bool _totalTouched = false;
  PaymentMethod? _payment;
  List<FormMedia> _media = const [];
  final _removed = <int>{};
  int? _version;

  /// 사진·영상마다 화면이 처음 본 전/후 — 나갈 때 묻기가 "바꾼 것"만 세게 한다(대기열이 새로 붙인
  /// 사진은 이미 저장된 것이다).
  final _firstPhase = <int, MediaPhase>{};

  /// 교육 부분을 열지 닫아 둘지 화면이 저절로 정한 횟수 — 그때의 값이 교육 부분의 처음 값이다.
  int _trainingEpoch = 0;

  bool _busy = false;
  String? _errorText;

  /// 완료 전이를 이미 보냈다 — 기록 저장이 뒤에 실패해 다시 누르면 저장만 한다.
  bool _completed = false;
  Map<String, String> _fieldErrors = const {};

  int? get _shopId => ref.read(selectedShopIdProvider);

  /// 듣기를 끊을 칸들 — 교육 글 칸은 교육 부분이 열려 있을 때만(닫혀 있으면 칸이 화면에 없다).
  List<Dictation> get _dictations => [
    _care.dictation,
    _internal.dictation,
    if (_t.open) for (final s in _t.slots) s.dictation,
  ];

  @override
  void initState() {
    super.initState();
    final recognizer = ref.read(speechRecognizerProvider);
    _care = DictationSlot(recognizer, maxLength: maxNoteLength);
    _internal = DictationSlot(recognizer, maxLength: maxNoteLength);
    _t = RecordTrainingState(recognizer);
    for (final slot in [_care, _internal, ..._t.slots]) {
      slot.listen(() => _showError(slot.dictation));
    }
    _lifecycle = AppLifecycleListener(onHide: _cancelDictations);
  }

  void _cancelDictations() {
    for (final d in _dictations) {
      unawaited(d.cancel());
    }
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _cancelDictations();
    _care.dispose();
    _internal.dispose();
    _t.dispose();
    for (final c in [_weight, _total, ..._amounts.values]) {
      c.dispose();
    }
    super.dispose();
  }

  /// 마이크 — 듣는 중이면 끝내고, 아니면 모든 칸을 cancel 한 뒤 지원·권한을 확인하고 이 칸에서 듣는다.
  Future<void> _toggleDictation(Dictation dictation, FocusNode focus) async {
    if (dictation.listening) return dictation.stop();
    // 앞 칸의 cancel 을 기다리는 사이 화면이 닫힐 수 있다 — ref 는 기다리기 전에 읽는다.
    final recognizer = ref.read(speechRecognizerProvider);
    // 이 칸 자신까지 cancel 한다 — stop 뒤 네이티브가 보낼 늦은 final 이 새 세션에 섞이지 않는다
    // (메서드 결과는 앞서 보낸 이벤트보다 늦게 오므로 기다린 뒤에는 늦은 이벤트가 없다).
    for (final d in _dictations) {
      await d.cancel();
    }
    if (!mounted) return;
    final availability = await recognizer.availability();
    if (!mounted) return;
    if (!availability.supported) {
      return AppSnackBar.show(context, AppStrings.dictationUnsupported);
    }
    final permission = await recognizer.requestPermission();
    if (!mounted) return;
    if (permission == SpeechPermission.denied) return _showDenied();
    focus.requestFocus();
    await dictation.start();
  }

  /// 스낵바는 화면이 닫혀도 남는다 — 인식기를 지금 잡아 두고 [설정 열기]는 그것으로 연다.
  void _showDenied() {
    final recognizer = ref.read(speechRecognizerProvider);
    AppSnackBar.show(
      context,
      AppStrings.dictationDenied,
      action: SnackBarAction(
        label: AppStrings.openSettings,
        textColor: AppColors.white,
        onPressed: () => unawaited(recognizer.openSettings()),
      ),
    );
  }

  /// 세션을 끝낸 오류를 알린다. 새로 시작하면 오류가 비워져 다음 오류는 다시 띄운다.
  void _showError(Dictation dictation) {
    final error = dictation.lastError;
    if (error == null) {
      _shownErrors.remove(dictation);
      return;
    }
    if (!mounted || _shownErrors[dictation] == error) return;
    _shownErrors[dictation] = error;
    switch (error) {
      case SpeechErrorCode.denied:
        _showDenied();
      case SpeechErrorCode.unsupported:
        AppSnackBar.show(context, AppStrings.dictationUnsupported);
      case SpeechErrorCode.noSpeech:
        AppSnackBar.show(context, AppStrings.dictationNoSpeech);
      case SpeechErrorCode.failed:
        AppSnackBar.show(context, AppStrings.dictationFailed);
    }
  }

  /// 처음 한 번 폼을 채운다(설계 10.1 ④의 미리 채움 — `recordFormStart`).
  void _start(VisitDetail detail, List<Menu> menus) {
    final start = recordFormStart(detail, menus);
    final weight = start.weightKg;
    _weight.text = weight == null ? '' : weightText(weight);
    for (final line in start.lines) {
      _lines.add((menuId: line.menuId, name: line.name));
      _amounts[line.menuId] = TextEditingController(
        text: line.amount?.toString() ?? '',
      );
    }
    final total = start.totalAmount;
    _totalTouched = total != null && '$total' != sumText(start.lines);
    _total.text = total == null ? sumText(start.lines) : '$total';
    _payment = start.payment;
    _care.controller.text = start.careNote;
    _internal.controller.text = start.internalNote;
    _media = start.media;
    _rememberPhases();
    _version = start.version;
    _started = true;
  }

  void _rememberPhases() {
    for (final m in _media) {
      _firstPhase.putIfAbsent(m.mediaId, () => m.phase);
    }
  }

  /// 나갈 때 묻기([LeaveGuard])가 견주는 값 — 미용 부분. 처음 값과 같으면 고친 것이 없다.
  Object? _groomValues() => [
    _weight.text,
    [
      for (final l in _lines) [l.menuId, _amounts[l.menuId]?.text],
    ],
    _total.text,
    _payment,
    _care.controller.text,
    _internal.controller.text,
    {..._removed},
    {
      for (final m in _media)
        if (_firstPhase[m.mediaId] != m.phase) m.mediaId: m.phase,
    },
  ];

  /// 교육 부분. 처음 값은 화면이 열지 닫아 둘지 저절로 정한 때의 것이다([_trainingEpoch]).
  Object? _trainingValues() => [
    _t.open,
    _t.edit.programId,
    [..._t.edit.activityIds],
    [..._t.edit.reactions],
    _t.edit.tension,
    _t.edit.tensionTouched,
    _t.edit.stopped,
    _t.goal.controller.text,
    _t.note.controller.text,
    _t.nextPlan.controller.text,
    _t.homework.controller.text,
  ];

  /// 매장 칸. 처음 값은 양식이 처음 온 때의 것이다.
  Object? _fieldValues() => [
    {
      for (final e in _t.fieldControllers.entries)
        if (e.value.text.isNotEmpty) e.key: e.value.text,
    },
    {..._t.checked},
  ];

  int? _amountOf(int menuId) => int.tryParse(_amounts[menuId]?.text ?? '');

  List<FormLine> get _formLines => [
    for (final l in _lines)
      FormLine(menuId: l.menuId, name: l.name, amount: _amountOf(l.menuId)),
  ];

  void _followSum() {
    if (_totalTouched) return;
    _total.text = sumText(_formLines);
  }

  void _toggleMenu(Menu menu) {
    setState(() {
      final i = _lines.indexWhere((l) => l.menuId == menu.menuId);
      if (i >= 0) {
        _lines.removeAt(i);
        _amounts.remove(menu.menuId)?.dispose();
      } else {
        _lines.add((menuId: menu.menuId, name: menu.name));
        _amounts[menu.menuId] = TextEditingController(
          text: menu.price?.toString() ?? '',
        );
      }
      _followSum();
    });
  }

  void _togglePhase(FormMedia media) => setState(() {
    _media = [
      for (final m in _media)
        if (m.mediaId == media.mediaId)
          FormMedia(
            m.media,
            m.phase == MediaPhase.before ? MediaPhase.after : MediaPhase.before,
          )
        else
          m,
    ];
  });

  void _removeMedia(FormMedia media) => setState(() {
    _removed.add(media.mediaId);
    _media = [
      for (final m in _media)
        if (m.mediaId != media.mediaId) m,
    ];
  });

  /// 보낼 값. 칸이 틀렸으면 문구를 달고 null.
  RecordInput? _input(VisitDetail detail) {
    final errors = <String, String>{};
    double? weight;
    if (detail.visit.pet != null && _weight.text.trim().isNotEmpty) {
      weight = parseWeight(_weight.text);
      if (weight == null) errors['weight'] = AppStrings.weightInvalid;
    }
    final total = int.tryParse(_total.text);
    final amounts = [for (final l in _lines) _amountOf(l.menuId) ?? 0];
    if ((total ?? 0) > maxAmount || amounts.any((a) => a > maxAmount)) {
      errors['amount'] = AppStrings.amountTooLarge;
    }
    // 양식을 읽지 못했으면(읽는 중·실패) 교육 부분·매장 칸을 보내지 않는다 — 서버가 지금 값을 둔다.
    // 프로바이더의 지금 값이 아니라 화면이 동기화를 마친 양식만 쓴다(그 사이 build 가 없었을 수 있다).
    // 보호자만의 방문(아이 없음)은 매장 칸만 싣고 교육 부분의 키는 싣지 않는다.
    final form = _t.form;
    final bad = form == null
        ? const <int>{}
        : badNumberFields(form, _t.fieldEdits, trainingOpen: _t.open);
    setState(() {
      _fieldErrors = errors;
      _t.badNumbers = bad;
    });
    if (errors.isNotEmpty || bad.isNotEmpty) return null;
    final TrainingPatch? training;
    if (form == null || detail.visit.pet == null) {
      training = null;
    } else if (_t.open) {
      training = TrainingPatch.set(
        trainingInputOf(
          _t.edit,
          _t.texts,
          tensionHidden: form.isHidden(fieldTension),
        ),
      );
    } else if (_t.decided && _t.hadSaved) {
      training = const TrainingPatch.remove();
    } else {
      training = null;
    }
    return RecordInput(
      version: _version,
      weightKg: weight,
      careNote: noteOrNull(_care.controller.text),
      internalNote: noteOrNull(_internal.controller.text),
      training: training,
      fieldValues: fieldValueInputs(
        form: form,
        record: detail.record,
        edits: _t.fieldEdits,
        trainingOpen: _t.open,
      ),
      paymentMethod: _payment,
      totalAmount: total,
      items: [
        for (var i = 0; i < _lines.length; i++)
          (menuId: _lines[i].menuId, amount: amounts[i]),
      ],
      media: placementsOf(_media),
    );
  }

  /// 양식이 왔으면 매장 칸의 컨트롤러를 맞추고, 처음 한 번 교육 부분을 열지 정한다(적던 것은 덮지 않는다).
  /// 메뉴로 여는 경우는 초안이 온 뒤에 정한다 — 초안을 읽지 못하면 닫힌 채다.
  /// 보호자만의 방문은 초안을 읽지 않아([draft] 가 null) 교육 부분 없이 매장 칸만 맞춘다.
  void _syncTraining(
    VisitDetail detail,
    List<Menu> menus,
    TrainingForm form,
    AsyncValue<TrainingDraft>? draft,
  ) {
    if (_t.form == null) _t.hadSaved = detail.record?.training != null;
    _t.form = form;
    _t.syncFields(form, detail.record);
    if (_t.decided) return;
    final saved = detail.record?.training;
    if (draft == null) {
      _t.decided = true;
    } else if (saved != null) {
      _t.openSaved(saved);
    } else if (!opensByMenu(detail, menus)) {
      _t.decided = true;
    } else if (draft.value != null) {
      _t.openDraft(draft.value!, goalHidden: form.isHidden(fieldGoal));
    } else if (draft.hasError) {
      _t.decided = true;
    }
    if (_t.decided) _trainingEpoch++;
  }

  /// 초안 — 읽는 중이면 기다리고, 실패해 있으면 한 번 다시 읽는다. 다시 읽기도 실패하면 던진다.
  Future<TrainingDraft> _readDraft(VisitKey key) async {
    final provider = trainingDraftProvider(key);
    try {
      return await ref.read(provider.future);
    } catch (_) {
      ref.invalidate(provider);
      return ref.read(provider.future);
    }
  }

  /// 닫힌 줄을 눌렀다 — 초안이 오면(읽는 중이면 기다리고, 실패해 있으면 한 번 다시 읽어) 연다.
  Future<void> _openTraining(VisitKey key) async {
    if (_busy || _t.opening || _t.open) return;
    setState(() => _t.opening = true);
    TrainingDraft? draft;
    Object? failure;
    try {
      draft = await _readDraft(key);
    } catch (e) {
      failure = e;
    }
    if (!mounted) return;
    setState(() {
      _t.opening = false;
      if (draft != null && !_t.open) {
        _t.openDraft(draft, goalHidden: _t.form?.isHidden(fieldGoal) ?? false);
      }
    });
    if (failure != null) AppSnackBar.show(context, loadMessageFor(failure));
  }

  /// 열린 교육 부분에서 초안을 모르는 채(읽는 중·실패) 프로그램 줄을 눌렀다 — 초안을 기다리거나 다시 읽어
  /// 돌려준다. 다시 읽기도 실패하면 알리고 null 이다. 기다리는 동안 다시 누른 것은 받지 않는다(null).
  Future<TrainingDraft?> _loadDraftForPrograms(VisitKey key) async {
    if (_busy || _t.opening) return null;
    setState(() => _t.opening = true);
    try {
      return await _readDraft(key);
    } catch (e) {
      if (mounted) AppSnackBar.show(context, loadMessageFor(e));
      return null;
    } finally {
      if (mounted) setState(() => _t.opening = false);
    }
  }

  /// 프로그램 보기 — 그 프로그램을 지우고 돌아오면(`true`) 이음을 풀고 화면이 든 제목도 버린다
  /// (지운 프로그램을 가리킨 채 저장하지 않게). 어떻게 돌아오든 초안을 다시 읽어, 이어 둔 프로그램이
  /// 진행 중 목록에도 없고 저장된 기록의 프로그램도 아니면(끝냈다·다른 기기에서 지웠다·404 로 닫혔다)
  /// 이음을 푼다. 초안을 읽지 못하면 그대로 둔다.
  Future<void> _openProgram(int id) async {
    final shopId = _shopId;
    final deleted = await context.push<bool>('/training-programs/$id');
    if (!mounted || shopId == null) return;
    if (deleted == true) _unlink(id);
    final linked = _t.edit.programId;
    if (linked == null) return;
    final key = (shopId: shopId, visitId: widget.visitId);
    final TrainingDraft draft;
    try {
      ref.invalidate(trainingDraftProvider(key));
      draft = await _readDraft(key);
    } catch (_) {
      return;
    }
    // 기다리는 사이 화면이 닫혔거나 다른 프로그램을 골랐으면 그 결정을 둔다.
    if (!mounted || _t.edit.programId != linked) return;
    final saved = ref
        .read(visitDetailProvider(key))
        .value
        ?.record
        ?.training
        ?.programId;
    if (linked == saved || draft.programs.any((p) => p.id == linked)) return;
    _unlink(linked);
  }

  /// 이음을 풀고(그 프로그램을 이어 두었을 때만) 화면이 든 제목도 버린다.
  void _unlink(int id) => setState(() {
    _t.createdPrograms.remove(id);
    if (_t.edit.programId == id) _t.edit = _t.edit.withProgram(null);
  });

  /// [빼기] — 적은 것이 있으면 한 번 묻는다.
  Future<void> _removeTraining() async {
    if (hasTrainingContent(_t.edit, _t.texts)) {
      final ok = await confirmRemoveTraining(context);
      if (!ok || !mounted) return;
    }
    setState(_t.close);
  }

  /// 항목 더하기 — 성공하면 그 항목을 골라 둔다(이미 스무 개를 골랐으면 고르지 않는다).
  Future<void> _addOption(TrainingList list) async {
    final shopId = _shopId;
    if (shopId == null) return;
    final commands = ref.read(visitCommandsProvider);
    final option = await AppSheet.show<TrainingOption>(
      context,
      builder: (_) => TrainingOptionSheet(
        submit: (label) =>
            commands.addTrainingOption(shopId, list: list, label: label),
      ),
    );
    if (option == null || !mounted) return;
    final edit = _t.edit;
    setState(() {
      _t.addedLabels[option.id] = option.label;
      _t.edit = switch (list) {
        TrainingList.activity =>
          edit.activityIds.length >= 20
              ? edit
              : edit.toggleActivity(option.id),
        TrainingList.situation =>
          edit.reactions.length >= 20 ? edit : edit.toggleSituation(option.id),
      };
    });
  }

  /// 프로그램 만들기 — 만들면 그 프로그램을 골라 두고 머문다. 제목은 화면이 들고 있어 초안을 다시
  /// 읽기 전에도 보인다. 그만두거나 실패하면 아무것도 바뀌지 않는다(실패의 까닭은 시트가 보인다).
  Future<void> _createProgram(VisitDetail detail) async {
    final shopId = _shopId;
    if (shopId == null || _busy) return;
    final program = await showProgramCreateSheet(
      context,
      shopId: shopId,
      petId: detail.visit.pet!.petId,
    );
    if (program == null || !mounted) return;
    setState(() {
      _t.createdPrograms[program.id] = program.title;
      _t.edit = _t.edit.withProgram(program.id);
    });
  }

  /// 저장. 버전이 어긋나면 다시 읽어 새 사진만 더하고 한 번 더 보낸다.
  Future<void> _put(int shopId, VisitDetail detail) async {
    final commands = ref.read(visitCommandsProvider);
    final input = _input(detail);
    if (input == null) throw const _Invalid();
    VisitRecord saved;
    try {
      saved = await commands.saveRecord(shopId, widget.visitId, input);
    } on ApiException catch (e) {
      if (e.code != 'RECORD_VERSION_CONFLICT') rethrow;
      // 저장이 상세를 무효화했다 — 다시 읽으면 `build`의 `ref.listen`이 새 사진을 폼에 더한다.
      final fresh = await ref.read(
        visitDetailProvider((shopId: shopId, visitId: widget.visitId)).future,
      );
      _version = fresh.record?.version;
      final again = _input(detail);
      if (again == null) throw const _Invalid();
      saved = await commands.saveRecord(shopId, widget.visitId, again);
    }
    _version = saved.version;
  }

  /// 틀린 수 칸이 있으면 화면에서 첫 칸(교육 부분의 칸이 미용 부분의 칸보다 위다)이 보이게 굴린다.
  /// 문구가 그려진 다음 프레임에 굴린다. [저장]이 맨 아래라 칸은 화면 위쪽으로 벗어나 있다.
  void _revealBadNumber() {
    final form = _t.form;
    final bad = _t.badNumbers;
    if (form == null || bad.isEmpty) return;
    final first = [
      ...form.trainingFields,
      ...form.groomingFields,
    ].map((f) => f.id).firstWhere(bad.contains);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final target = _t.fieldKeys[first]?.currentContext;
      if (!mounted || target == null) return;
      Scrollable.ensureVisible(
        target,
        alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtStart,
      );
    });
  }

  /// 같은 묶음에서 이 방문과 상태가 같은 방문들 — 가족은 함께 끝낸다. 기록은 이 방문에만 쓴다.
  List<int> _sameStatusIds(VisitDetail detail) => [
    detail.visit.visitId,
    for (final v in detail.group)
      if (v.status == detail.visit.status) v.visitId,
  ];

  Future<void> _submit(VisitDetail detail, {required bool withRecord}) async {
    final shopId = _shopId;
    if (shopId == null || _busy) return;
    setState(() {
      _busy = true;
      _errorText = null;
    });
    Future<void> complete() async {
      if (!widget.completing || _completed) return;
      await ref
          .read(visitCommandsProvider)
          .transition(
            shopId,
            visitIds: _sameStatusIds(detail),
            action: VisitAction.complete,
          );
      _completed = true;
    }

    try {
      // 칸이 틀렸으면 완료 전이도 보내지 않는다 — 먼저 완료한 뒤 멈추면 기록 없는 완료로 남는다.
      if (withRecord && _input(detail) == null) throw const _Invalid();
      // 예약됨에서 바로 완료하면 먼저 완료한다 — 기록은 미용 중·완료 방문에만 쓴다(설계 8절).
      if (detail.visit.status == VisitStatus.reserved) await complete();
      if (withRecord) await _put(shopId, detail);
      await complete();
      if (mounted) context.pop(widget.completing);
    } on _Invalid {
      if (mounted) {
        setState(() => _busy = false);
        _revealBadNumber();
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _errorText = messageFor(e);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final shopId = _shopId;
    final key = (shopId: shopId ?? 0, visitId: widget.visitId);
    final detail = shopId == null
        ? const AsyncValue<VisitDetail>.loading()
        : ref.watch(visitDetailProvider(key));
    final menus = shopId == null
        ? const AsyncValue<List<Menu>>.loading()
        : ref.watch(menusProvider((shopId: shopId, includeArchived: false)));
    // 대기열이 사진을 붙이면 상세를 다시 읽는다 — 새 사진을 폼에 더한다(고친 칸은 그대로).
    ref.listen(visitDetailProvider(key), (_, next) {
      final fresh = next.value;
      if (!_started || fresh == null) return;
      setState(() {
        _media = withNewMedia(_media, _removed, fresh.record);
        _rememberPhases();
      });
    });
    final d = detail.value;
    final m = menus.value;
    if (!_started && d != null && m != null) _start(d, m);
    // 교육 양식·초안은 폼을 기다리게 하지 않는다. 양식(매장 칸)은 모든 방문이, 초안은 아이가 있는
    // 방문만 읽는다 — 보호자만의 방문에도 미용 부분의 매장 칸을 적는다.
    final hasPet = d != null && d.visit.pet != null;
    final formAsync = shopId == null || d == null
        ? null
        : ref.watch(trainingFormProvider(shopId));
    final draftAsync = shopId == null || !hasPet
        ? null
        : ref.watch(trainingDraftProvider(key));
    final form = formAsync?.value;
    if (_started && form != null) _syncTraining(d!, m!, form, draftAsync);
    return LeaveGuard(busy: _busy, child: _screen(key, detail, menus, formAsync, draftAsync));
  }

  /// 나갈 때 묻기가 견줄 값들 — 폼을 감싸지 않고 형제 자리에 둔다(처음 값을 다시 잡아도 폼이 흔들리지 않게).
  List<Widget> _editTrackers() => [
    if (_started)
      EditTracker(
        watch: Listenable.merge([
          _weight,
          _total,
          _care.controller,
          _internal.controller,
          ..._amounts.values,
        ]),
        values: _groomValues,
      ),
    if (_t.form != null) ...[
      EditTracker(
        watch: Listenable.merge(_t.fieldControllers.values),
        values: _fieldValues,
      ),
      EditTracker(
        key: ValueKey(_trainingEpoch),
        watch: Listenable.merge([for (final s in _t.slots) s.controller]),
        values: _trainingValues,
      ),
    ],
  ];

  Widget _screen(
    VisitKey key,
    AsyncValue<VisitDetail> detail,
    AsyncValue<List<Menu>> menus,
    AsyncValue<TrainingForm>? formAsync,
    AsyncValue<TrainingDraft>? draftAsync,
  ) {
    final d = detail.value;
    final m = menus.value;
    return Scaffold(
      key: ScreenKeys.visitRecord,
      body: AppBackground(
        child: SafeArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.lg,
                  AppSpacing.sm,
                  AppSpacing.lg,
                  0,
                ),
                child: Row(
                  children: [
                    // 저장 중에는 시스템 뒤로 가기도 뒤로 버튼도 닫지 않는다 — 닫히면 저장 뒤의 완료가
                    // 조용히 끊긴다. PopScope 는 경로 안 어디에 있어도 경로 전체에 걸린다.
                    PopScope(
                      canPop: !_busy,
                      child: IgnorePointer(
                        ignoring: _busy,
                        child: const AppBackButton(),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Text(
                      widget.completing
                          ? AppStrings.completeRecordTitle
                          : AppStrings.recordTitle,
                      style: AppTypography.titleKo,
                    ),
                  ],
                ),
              ),
              Expanded(
                // 방문 상세와 메뉴를 하나로 묶어 불러오기 틀에 넘긴다. 폼은 한 번 채운 뒤(_started)
                // 다시 읽기에 흔들리지 않는다.
                child: AsyncBody<void>(
                  value: switch ((detail, menus)) {
                    (AsyncError(:final error), _) ||
                    (_, AsyncError(:final error)) when !_started => AsyncError(
                      error,
                      StackTrace.empty,
                    ),
                    _ when !_started => const AsyncLoading(),
                    _ => const AsyncData(null),
                  },
                  onRetry: () {
                    ref.invalidate(visitDetailProvider(key));
                    ref.invalidate(menusProvider);
                  },
                  builder: (_) => _form(d!, m!, formAsync, draftAsync),
                ),
              ),
              ..._editTrackers(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _mic(String label, Dictation dictation, FocusNode focus) =>
      ListenableBuilder(
        listenable: dictation,
        builder: (_, _) => AppMicButton(
          listening: dictation.listening,
          semanticLabel: '$label ${AppStrings.micLabel}',
          onTap: () => unawaited(_toggleDictation(dictation, focus)),
        ),
      );

  Widget _training(
    VisitDetail detail,
    AsyncValue<TrainingForm>? formAsync,
    AsyncValue<TrainingDraft>? draftAsync,
  ) {
    final form = formAsync?.value;
    if (formAsync == null) return const SizedBox.shrink();
    if (form == null) {
      if (!formAsync.hasError) return const SizedBox.shrink();
      return Padding(
        padding: const EdgeInsets.only(bottom: AppSpacing.sm),
        child: AppErrorRetry.row(
          message: AppStrings.trainingLoadFailed,
          onRetry: () {
            ref.invalidate(trainingFormProvider(_shopId!));
            ref.invalidate(
              trainingDraftProvider((
                shopId: _shopId!,
                visitId: widget.visitId,
              )),
            );
          },
        ),
      );
    }
    final key = (shopId: _shopId!, visitId: widget.visitId);
    if (!_t.open) {
      return TrainingClosedRow(
        programLine: draftProgramLine(draftAsync?.value),
        busy: _t.opening,
        onTap: () => unawaited(_openTraining(key)),
      );
    }
    TrainingTextSlot slot(String label, DictationSlot s) => TrainingTextSlot(
      controller: s.controller,
      focusNode: s.focus,
      mic: _mic(label, s.dictation, s.focus),
    );
    return RecordTrainingSection(
      form: form,
      draft: draftAsync?.value,
      saved: detail.record?.training,
      edit: _t.edit,
      onChanged: _busy ? null : (next) => setState(() => _t.edit = next),
      onRemove: () => unawaited(_removeTraining()),
      onAddOption: (list) => _addOption(list),
      extraLabels: _t.addedLabels,
      onCreateProgram: _busy ? null : () => unawaited(_createProgram(detail)),
      onLoadDraft: () => _loadDraftForPrograms(key),
      // 적던 것은 그대로 두고 쌓아 연다 — 듣던 칸은 고르기 시트가 뜰 때 포커스를 잃어 이미 끝났다.
      onOpenProgram: (id) => unawaited(_openProgram(id)),
      createdPrograms: _t.createdPrograms,
      goal: slot(
        form.labelOf(fieldGoal, AppStrings.trainingGoalLabel),
        _t.goal,
      ),
      note: slot(
        form.labelOf(fieldNote, AppStrings.trainingNoteLabel),
        _t.note,
      ),
      nextPlan: slot(
        form.labelOf(fieldNextPlan, AppStrings.trainingNextPlanLabel),
        _t.nextPlan,
      ),
      homework: slot(
        form.labelOf(fieldHomework, AppStrings.trainingHomeworkLabel),
        _t.homework,
      ),
      fields: form.trainingFields.isEmpty ? null : _fieldInputs(form.trainingFields),
    );
  }

  Widget _fieldInputs(List<RecordField> fields) => Padding(
    padding: const EdgeInsets.only(top: AppSpacing.md),
    child: RecordFieldInputs(
      fields: fields,
      controllers: _t.fieldControllers,
      checked: _t.checked,
      onChecked: (id, on) =>
          setState(() => on ? _t.checked.add(id) : _t.checked.remove(id)),
      badNumbers: _t.badNumbers,
      enabled: !_busy,
      fieldKeys: _t.fieldKeys,
    ),
  );

  Widget _form(
    VisitDetail detail,
    List<Menu> menus,
    AsyncValue<TrainingForm>? formAsync,
    AsyncValue<TrainingDraft>? draftAsync,
  ) {
    final visit = detail.visit;
    final selected = {for (final l in _lines) l.menuId};
    final active = {for (final menu in menus) menu.menuId};
    // 보관된 메뉴가 기록에 있으면 이름만 보이고 뺄 수 있게 한다.
    final chips = [
      for (final menu in menus) menu,
      for (final l in _lines)
        if (!active.contains(l.menuId))
          Menu(
            menuId: l.menuId,
            name: l.name,
            defaultDurationMinutes: null,
            sortOrder: 0,
            archived: true,
            price: null,
          ),
    ];
    return ListView(
      padding: const EdgeInsets.all(AppSpacing.lg),
      // 폼 전체를 늘 그려 둔다 — 게으르게 그리면 화면에서 먼 칸은 아직 없어, 틀린 수 칸으로 굴릴 곳을
      // 모른다(_revealBadNumber).
      scrollCacheExtent: const ScrollCacheExtent.pixels(_wholeForm),
      children: [
        Text(visitsTitle([visit]), style: AppTypography.caption),
        const SizedBox(height: AppSpacing.md),
        RecordPhotoStrip(
          visitId: widget.visitId,
          media: _media,
          onTapMedia: _busy ? null : _togglePhase,
          onRemoveMedia: _busy ? null : _removeMedia,
          onAdd: _busy
              ? null
              : () => addPhotos(
                  context,
                  ref,
                  shopId: _shopId!,
                  visitId: widget.visitId,
                  phase: MediaPhase.after,
                  // 폼에서 뺀 사진도 저장 전까지는 서버 자리를 차지한다.
                  attached: detail.record?.media ?? const [],
                ),
        ),
        const SizedBox(height: AppSpacing.lg),
        if (visit.pet != null)
          _Section(
            label: AppStrings.weightLabel,
            child: TextField(
              controller: _weight,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              inputFormatters: [
                FilteringTextInputFormatter.allow(RegExp(r'[0-9.]')),
                LengthLimitingTextInputFormatter(5),
              ],
              decoration: InputDecoration(
                hintText: AppStrings.weightHint,
                suffixText: AppStrings.weightUnit,
                errorText: _fieldErrors['weight'],
              ),
            ),
          ),
        if (visit.pet != null) _training(detail, formAsync, draftAsync),
        _Section(
          label: AppStrings.recordMenusLabel,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: AppSpacing.sm,
                runSpacing: AppSpacing.sm,
                children: [
                  for (final menu in chips)
                    AppChoiceChip(
                      label: menu.name,
                      selected: selected.contains(menu.menuId),
                      onTap: _busy ? null : () => _toggleMenu(menu),
                    ),
                ],
              ),
              for (final l in _lines)
                Row(
                  children: [
                    Expanded(child: Text(l.name, style: AppTypography.body)),
                    SizedBox(
                      width: 140,
                      child: TextField(
                        key: ValueKey('amount-${l.menuId}'),
                        controller: _amounts[l.menuId],
                        keyboardType: TextInputType.number,
                        textAlign: TextAlign.end,
                        inputFormatters: [
                          FilteringTextInputFormatter.digitsOnly,
                          LengthLimitingTextInputFormatter(9),
                        ],
                        decoration: const InputDecoration(
                          hintText: AppStrings.amountHint,
                          suffixText: AppStrings.wonUnit,
                        ),
                        onChanged: (_) => setState(_followSum),
                      ),
                    ),
                  ],
                ),
            ],
          ),
        ),
        _Section(
          label: AppStrings.totalLabel,
          child: TextField(
            key: const ValueKey('total'),
            controller: _total,
            keyboardType: TextInputType.number,
            inputFormatters: [
              FilteringTextInputFormatter.digitsOnly,
              LengthLimitingTextInputFormatter(9),
            ],
            decoration: InputDecoration(
              suffixText: AppStrings.wonUnit,
              errorText: _fieldErrors['amount'],
            ),
            onChanged: (_) => _totalTouched = true,
          ),
        ),
        _Section(
          label: AppStrings.paymentLabel,
          child: Wrap(
            spacing: AppSpacing.sm,
            children: [
              for (final method in PaymentMethod.values)
                AppChoiceChip(
                  label: paymentLabel(method),
                  selected: _payment == method,
                  onTap: _busy
                      ? null
                      : () => setState(
                          () => _payment = _payment == method ? null : method,
                        ),
                ),
            ],
          ),
        ),
        _Section(
          label: AppStrings.careNoteLabel,
          trailing: _mic(
            AppStrings.careNoteLabel,
            _care.dictation,
            _care.focus,
          ),
          child: TextField(
            key: const ValueKey('careNote'),
            controller: _care.controller,
            focusNode: _care.focus,
            maxLines: null,
            inputFormatters: [LengthLimitingTextInputFormatter(maxNoteLength)],
            decoration: const InputDecoration(
              hintText: AppStrings.careNoteHint,
            ),
          ),
        ),
        _Section(
          label: AppStrings.internalNoteLabel,
          trailing: _mic(
            AppStrings.internalNoteLabel,
            _internal.dictation,
            _internal.focus,
          ),
          child: TextField(
            key: const ValueKey('internalNote'),
            controller: _internal.controller,
            focusNode: _internal.focus,
            maxLines: null,
            inputFormatters: [LengthLimitingTextInputFormatter(maxNoteLength)],
            decoration: const InputDecoration(
              hintText: AppStrings.internalNoteHint,
            ),
          ),
        ),
        if ((formAsync?.value?.groomingFields ?? const []).isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.sm),
            child: SizedBox(
              width: double.infinity,
              child: AppCard(
                child: _fieldInputs(formAsync!.value!.groomingFields),
              ),
            ),
          ),
        if (_errorText != null)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.sm),
            child: Text(_errorText!, style: AppTypography.caption),
          ),
        AppButton(
          label: widget.completing
              ? AppStrings.completeWithRecord
              : AppStrings.save,
          filled: true,
          busy: _busy,
          onPressed: _busy ? null : () => _submit(detail, withRecord: true),
        ),
        if (widget.completing) ...[
          const SizedBox(height: AppSpacing.sm),
          AppButton(
            label: AppStrings.completeWithoutRecord,
            onPressed: _busy ? null : () => _submit(detail, withRecord: false),
          ),
        ],
      ],
    );
  }
}

/// 칸이 틀려 보내지 않았다 — 문구는 칸 아래에 이미 달았다.
class _Invalid implements Exception {
  const _Invalid();
}

class _Section extends StatelessWidget {
  const _Section({required this.label, required this.child, this.trailing});

  final String label;
  final Widget child;

  /// 제목 줄 오른쪽(마이크).
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: AppSpacing.sm),
    child: SizedBox(
      width: double.infinity,
      child: AppCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (trailing == null)
              Text(label, style: AppTypography.caption)
            else
              Row(
                children: [
                  Expanded(child: Text(label, style: AppTypography.caption)),
                  trailing!,
                ],
              ),
            const SizedBox(height: AppSpacing.xs),
            child,
          ],
        ),
      ),
    ),
  );
}
