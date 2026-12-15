import 'package:chagocnote/features/visit/api/visit_models.dart';
import 'package:chagocnote/features/visit/screens/visit_labels.dart';
import 'package:chagocnote/l10n/app_strings.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/visit_fixtures.dart';

void main() {
  test('서버 상태 문자열은 enum 으로 한 번만 바뀐다', () {
    expect(VisitStatus.fromCode('reserved'), VisitStatus.reserved);
    expect(VisitStatus.fromCode('in_progress'), VisitStatus.inProgress);
    expect(VisitStatus.fromCode('completed'), VisitStatus.completed);
    expect(VisitStatus.fromCode('canceled'), VisitStatus.canceled);
    expect(VisitStatus.fromCode('no_show'), VisitStatus.noShow);
    expect(
      Visit.fromJson(visitJson(status: 'no_show')).status,
      VisitStatus.noShow,
    );
  });

  test('모르는 상태는 unknown 이고 화면은 "알 수 없음"으로 보인다', () {
    expect(VisitStatus.fromCode('paused'), VisitStatus.unknown);
    expect(statusLabel(VisitStatus.unknown), AppStrings.statusUnknown);
  });

  test('취소·노쇼만 빈 시간이다', () {
    expect(VisitStatus.values.where((s) => !s.occupiesTime).toList(), [
      VisitStatus.canceled,
      VisitStatus.noShow,
    ]);
  });

  test('행동의 서버 값은 그대로다', () {
    expect(
      [for (final a in VisitAction.values) a.code],
      ['start', 'complete', 'cancel', 'no_show', 'revert'],
    );
  });

  test('취소 사유도 enum 으로 한 번만 바뀌고, 보내는 값은 서버 값 그대로다', () {
    expect(CancelReason.fromCode('customer_request'), CancelReason.customerRequest);
    expect(CancelReason.fromCode('shop_reason'), CancelReason.shopReason);
    expect(CancelReason.fromCode('weather'), CancelReason.unknown);
    expect(
      [for (final r in CancelReason.values) r.code],
      ['customer_request', 'shop_reason', ''],
    );
    expect(
      Visit.fromJson(visitJson(status: 'canceled', cancelReason: 'shop_reason')).cancelReason,
      CancelReason.shopReason,
    );
    // 취소가 아닌 방문에는 사유가 없다.
    expect(Visit.fromJson(visitJson()).cancelReason, isNull);
  });

  test('함께 바꿀 방문은 이 방문과, 같은 묶음에서 상태가 같은 형제다', () {
    final detail = VisitDetail.fromJson(
      visitDetailJson(
        visit: visitJson(visitId: 101, status: 'in_progress'),
        group: [
          visitJson(visitId: 102, status: 'in_progress'),
          visitJson(visitId: 103, status: 'completed'),
          visitJson(visitId: 104, status: 'in_progress'),
        ],
      ),
    );
    expect(detail.sameStatusIds, [101, 102, 104]);
    // 혼자인 방문은 자기뿐이다.
    expect(VisitDetail.fromJson(visitDetailJson()).sameStatusIds, [101]);
  });
}
