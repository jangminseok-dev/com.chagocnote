import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/error/async_body.dart';
import '../../../core/error/error_messages.dart';
import '../../../core/proxy/share_sheet.dart';
import '../../../core/router/screen_keys.dart';
import '../../../design/app_theme.dart';
import '../../../design/tokens/app_spacing.dart';
import '../../../design/tokens/app_typography.dart';
import '../../../design/widgets/app_back_button.dart';
import '../../../design/widgets/app_button.dart';
import '../../../design/widgets/app_sheet.dart';
import '../../../design/widgets/app_sheet_action.dart';
import '../../../design/widgets/app_snack_bar.dart';
import '../../../design/widgets/pressable.dart';
import '../../../l10n/app_strings.dart';
import '../../auth/state/shop_selection.dart';
import '../api/visit_models.dart';
import '../state/report_commands.dart';
import '../state/visit_commands.dart';
import '../state/visit_providers.dart';
import 'send_bundle_sheet.dart';
import 'visit_actions.dart';
import 'visit_detail_body.dart';

/// 방문 하나 — 기울어진 사진 넘기기(누르면 크게 보기)와 그 위 이름 카드(이름·품종·몸무게·상태), 보호자, 사진 줄과 [사진 추가](미용 중·완료),
/// "오늘의 케어"(기록)와 [기록 수정], 날짜·메뉴·메모·지난 방문·노쇼 횟수, 상태에 맞는 버튼
/// (설계 9.1, ④ 설계 10.1 ③). `···`에 수정·되돌리기·바로 완료·다음 예약 잡기·기록 삭제(사장)가 있다.
///
/// 완료한 방문에는 알림장(⑤ 설계 9.1)이 붙는다 — 보내기 전에는 "알림장" 줄과 [알림장 보내기],
/// 보낸 뒤에는 꼬리표 "완료 · 알림장 보냄"·확인 카드·[다시 공유], `···`에 [보낼 사진 고르기]·[링크 끊기].
///
/// 버튼은 같은 묶음에서 이 방문과 상태가 같은 방문들을 한 번에 바꾼다 —
/// 두 마리가 함께 왔으면 함께 시작하고 함께 끝낸다.
class VisitDetailScreen extends ConsumerStatefulWidget {
  const VisitDetailScreen({super.key, required this.visitId});

  final int visitId;

  @override
  ConsumerState<VisitDetailScreen> createState() => _VisitDetailScreenState();
}

class _VisitDetailScreenState extends ConsumerState<VisitDetailScreen> {
  bool _busy = false;
  // 완료 흐름(기록 화면 → 다음 예약 시트)이나 다른 시트가 떠 있는 동안의
  // 재진입을 막는다. "보내는 중"이 아니므로 버튼에 스피너를 켜지 않는다 —
  // `_busy`와는 다른 신호다.
  bool _asking = false;
  String? _errorText;

  int? get _shopId => ref.read(selectedShopIdProvider);

  /// 앵커(이 방문) + 같은 묶음에서 상태가 같은 형제. 서버의 `group`은 자기를
  /// 뺀 형제만 주므로 앵커를 먼저 넣는다.
  List<int> _sameStatusIds(VisitDetail detail) => [
    detail.visit.visitId,
    for (final v in detail.group)
      if (v.status == detail.visit.status) v.visitId,
  ];

  Future<void> _act(VisitDetail detail, VisitAction action) async {
    final shopId = _shopId;
    if (shopId == null || _busy || _asking) return;
    setState(() => _asking = true);
    VisitChoice? choice;
    try {
      choice = await askVisitAction(
        context,
        ref,
        shopId: shopId,
        action: action,
        anchorVisitId: detail.visit.visitId,
      );
    } finally {
      if (mounted) setState(() => _asking = false);
    }
    if (choice == null || !mounted) return;
    setState(() {
      _busy = true;
      _errorText = null;
    });
    try {
      await sendVisitAction(
        ref,
        shopId: shopId,
        choice: choice,
        ids: _sameStatusIds(detail),
      );
      if (mounted) setState(() => _busy = false);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _errorText = messageFor(e);
      });
    }
  }

  Future<void> _openMore(VisitDetail detail) async {
    final status = detail.visit.status;
    final choice = await AppSheet.show<_More>(
      context,
      builder: (context) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (status != VisitStatus.canceled && status != VisitStatus.noShow)
            AppSheetAction(
              label: AppStrings.edit,
              onTap: () => Navigator.of(context).pop(_More.edit),
            ),
          // 예약 안내와 동의서 링크를 한 번에(⑪-B) — 저장할 때 보내지 않았거나 다시 보낼 때.
          if (status == VisitStatus.reserved)
            AppSheetAction(
              label: AppStrings.actionSendToGuardian,
              onTap: () => Navigator.of(context).pop(_More.sendToGuardian),
            ),
          if (status == VisitStatus.reserved)
            AppSheetAction(
              label: AppStrings.actionCompleteNow,
              onTap: () => Navigator.of(context).pop(_More.completeNow),
            ),
          if (status != VisitStatus.reserved)
            AppSheetAction(
              label: AppStrings.actionRevert,
              onTap: () => Navigator.of(context).pop(_More.revert),
            ),
          if (status == VisitStatus.completed)
            AppSheetAction(
              label: AppStrings.actionNextReservation,
              onTap: () => Navigator.of(context).pop(_More.next),
            ),
          // 보낸 알림장 — 뺄 사진을 다시 고르거나 링크를 끊는다(record:write — 직원도 한다).
          if (detail.report.live) ...[
            AppSheetAction(
              label: AppStrings.reportPickMedia,
              onTap: () => Navigator.of(context).pop(_More.pickReportMedia),
            ),
            AppSheetAction(
              label: AppStrings.reportRevoke,
              onTap: () => Navigator.of(context).pop(_More.revokeReport),
            ),
          ],
          // 기록 삭제는 record:delete — 사장만(설계 9절).
          if (detail.record != null && ref.read(isOwnerProvider))
            AppSheetAction(
              label: AppStrings.deleteRecord,
              onTap: () => Navigator.of(context).pop(_More.deleteRecord),
            ),
        ],
      ),
    );
    if (choice == null || !mounted) return;
    switch (choice) {
      case _More.edit:
        context.push('/visits/${detail.visit.visitId}/edit');
      case _More.sendToGuardian:
        final shopId = ref.read(selectedShopIdProvider);
        if (shopId == null) return;
        await openSendBundle(
          context,
          ref,
          shopId: shopId,
          visitId: detail.visit.visitId,
          tellWhy: true,
        );
      case _More.next:
        await _openNext(detail);
      case _More.completeNow:
        await _act(detail, VisitAction.complete);
      case _More.revert:
        await _act(detail, VisitAction.revert);
      case _More.pickReportMedia:
        context.push('/visits/${detail.visit.visitId}/report?pick=1');
      case _More.revokeReport:
        await _confirmThen(
          question: AppStrings.reportRevokeConfirm,
          label: AppStrings.reportRevoke,
          send: (shopId) => ref
              .read(reportCommandsProvider)
              .revoke(shopId, detail.visit.visitId),
        );
      case _More.deleteRecord:
        await _confirmThen(
          question: AppStrings.deleteRecordConfirm,
          label: AppStrings.deleteRecord,
          send: (shopId) => ref
              .read(visitCommandsProvider)
              .deleteRecord(shopId, detail.visit.visitId),
        );
    }
  }

  /// 되돌릴 수 없는 일(기록 삭제·링크 끊기)은 한 번 묻고 보낸다. 시트를 닫으면 보내지 않는다.
  Future<void> _confirmThen({
    required String question,
    required String label,
    required Future<void> Function(int shopId) send,
  }) async {
    final shopId = _shopId;
    if (shopId == null || _busy) return;
    final confirmed = await AppSheet.show<bool>(
      context,
      builder: (context) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            question,
            style: AppTypography.body,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: AppSpacing.lg),
          AppButton(
            label: label,
            filled: true,
            onPressed: () => Navigator.of(context).pop(true),
          ),
          const SizedBox(height: AppSpacing.sm),
          AppButton(
            label: AppStrings.cancel,
            onPressed: () => Navigator.of(context).pop(false),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() {
      _busy = true;
      _errorText = null;
    });
    try {
      await send(shopId);
      if (mounted) setState(() => _busy = false);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _errorText = messageFor(e);
      });
    }
  }

  /// [다시 공유] — 서버를 부르지 않는다. 방문 상세가 읽은 주소를 그대로 공유 시트에 넘긴다(보내기
  /// PUT 을 다시 부르면 뺀 표시를 건드린다). 살아 있는 동안은 같은 링크다.
  Future<void> _shareReport(VisitDetail detail, Rect origin) async {
    try {
      await ref
          .read(shareSheetProvider)
          .shareText(detail.report.url!, origin: origin);
    } on Exception {
      if (mounted) AppSnackBar.show(context, AppStrings.reportShareAgainFailed);
    }
  }

  /// 하루 마무리에서 넘긴 알림장을 되돌린다(⑬) — 다시 남은 일로 센다. 실패는 스낵바, 화면은 다시 읽은 값.
  Future<void> _unskipReport(VisitDetail detail) async {
    final shopId = _shopId;
    if (shopId == null || _busy || _asking) return;
    setState(() => _busy = true);
    try {
      await ref
          .read(visitCommandsProvider)
          .unskipReport(shopId, detail.visit.visitId);
    } catch (e) {
      if (mounted) AppSnackBar.show(context, messageFor(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _openNext(VisitDetail detail) async {
    final shopId = _shopId;
    if (shopId == null || _busy || _asking) return;
    setState(() => _asking = true);
    try {
      final draft = await ref
          .read(visitCommandsProvider)
          .nextDraft(shopId, detail.visit.visitId);
      if (mounted) context.push('/visits/new', extra: draft);
    } catch (e) {
      if (mounted) setState(() => _errorText = messageFor(e));
    } finally {
      if (mounted) setState(() => _asking = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final shopId = _shopId;
    final key = (shopId: shopId ?? 0, visitId: widget.visitId);
    final detail = shopId == null
        ? const AsyncValue<VisitDetail>.loading()
        : ref.watch(visitDetailProvider(key));
    final data = detail.value;
    return Scaffold(
      key: ScreenKeys.visitDetail,
      body: AppBackground(
        child: SafeArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // 머리는 로딩·오류 상태에서도 보인다 — 오류에 갇혀도 뒤로 갈 수 있다.
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.lg,
                  AppSpacing.sm,
                  AppSpacing.sm,
                  0,
                ),
                child: Row(
                  children: [
                    const AppBackButton(),
                    const SizedBox(width: AppSpacing.sm),
                    const Text(
                      AppStrings.visitTitleEn,
                      style: AppTypography.titleEn,
                    ),
                    const Spacer(),
                    if (data != null)
                      Pressable(
                        semanticLabel: AppStrings.more,
                        onTap: (_busy || _asking)
                            ? null
                            : () => _openMore(data),
                        child: const Icon(Icons.more_horiz),
                      ),
                  ],
                ),
              ),
              Expanded(
                child: AsyncBody<VisitDetail>(
                  value: detail,
                  onRetry: () => ref.invalidate(visitDetailProvider(key)),
                  onRefresh: () => ref.refresh(visitDetailProvider(key).future),
                  builder: (detail) => VisitDetailBody(
                    detail: detail,
                    busy: _busy,
                    errorText: _errorText,
                    onAction: (action) => _act(detail, action),
                    onShareReport: (origin) => _shareReport(detail, origin),
                    onUnskipReport: () => _unskipReport(detail),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// `···` 시트의 항목. 문자열 대신 닫힌 enum 이라 처리 `switch`가 완전 열거된다.
enum _More {
  edit,
  sendToGuardian,
  completeNow,
  revert,
  next,
  pickReportMedia,
  revokeReport,
  deleteRecord,
}