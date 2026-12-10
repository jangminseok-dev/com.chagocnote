import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// 저장 버튼이 있는 화면은 나갈 때 묻는다(`design/widgets/leave_guard.dart` 의 `LeaveGuard` —
/// 저장하지 않은 변경이 있으면 뒤로 버튼·끝 밀기·시스템 뒤로 가기 어느 것이든 같은 묻는 창을 거친다).
/// 새 화면이 빠지지 않게, "[저장]이 있는 파일"과 "나갈 때 묻는 파일"의 목록이 같은지 본다.
///
/// 새 [저장] 버튼을 더했는데 이 테스트가 실패하면 —
/// - 화면 본문의 버튼이면: 화면을 `LeaveGuard` 로 감싸고 적는 칸을 `EditTracker` 로 알린다.
/// - 시트 안의 버튼이면(화면은 누르면 바로 저장한다): 아래 [_sheetOnly] 에 까닭과 함께 더한다.
void main() {
  const root = 'lib/features';

  // [저장]이 시트 안에만 있는 파일 — 화면 자체에는 저장하지 않은 변경이 없다.
  const sheetOnly = {
    'customer/screens/caution_row.dart': '주의 표시 시트',
    'customer/screens/form_settings_screen.dart': '직접 정하기 시트(기준값은 칩을 누르면 바로 저장)',
    'customer/screens/grooming_cycle_row.dart': '미용 주기 시트',
    'sales/screens/sales_goal_sheet.dart': '월 목표 시트',
    'visit/screens/settings/menu_settings_screen.dart': '메뉴 시트(목록은 시트에서 저장하면 바로 바뀐다)',
    'visit/screens/settings/revisit_sheets.dart': '다시 올 때 설정의 숫자 시트',
    'visit/screens/settings/training_settings_sheets.dart': '교육 기록 설정의 이름·칸 시트',
  };

  // 나갈 때 묻지만 그 파일에 `AppStrings.save` 가 없는 화면.
  const guardedElsewhere = {
    'visit/screens/register_visit_screen.dart':
        '저장 버튼은 폼(visit_form.dart)이 그리고 글이 날짜마다 다르다',
    'visit/screens/settings/report_settings_screen.dart':
        '[저장]은 리뷰 구역(report_review_section.dart)에 있다',
  };

  // 뒤로 가기를 직접 막는(`PopScope`) 화면 — 묻는 것이 아니라 다른 일을 한다.
  const blocksBack = {
    'customer/screens/consent_sign_screen.dart': '서명하는 동안은 그만둘지 묻는다(문구가 다르다)',
    'customer/screens/register_customer_screen.dart': '뒤 단계에서는 앞 단계로 간다',
    'visit/screens/register_visit_screen.dart': '②에서는 ①로 간다',
    'visit/screens/record_screen.dart': '저장하는 동안 막는다',
    'visit/screens/report_preview_screen.dart': '보내는 동안 막는다',
  };

  final sources = {
    for (final entity in Directory(root).listSync(recursive: true))
      if (entity is File && entity.path.endsWith('.dart'))
        entity.path.substring(root.length + 1): entity.readAsStringSync(),
  };
  Set<String> having(Pattern pattern) => {
    for (final e in sources.entries)
      if (e.value.contains(pattern)) e.key,
  };

  final save = having(RegExp(r'AppStrings\.save\b'));
  final guard = having('LeaveGuard(');
  final tracked = having('EditTracker(');

  test('[저장]이 있는 파일은 나갈 때 묻거나(LeaveGuard·EditTracker), 시트 안의 버튼으로 적혀 있다', () {
    final missing = save.difference({...guard, ...tracked, ...sheetOnly.keys});
    expect(missing, isEmpty, reason: '나갈 때 묻지 않는 [저장] 화면: $missing');
  });

  test('나갈 때 묻는 화면의 목록과 [저장]이 있는 화면의 목록이 같다', () {
    final saveScreens = save.difference(sheetOnly.keys.toSet());
    // 리뷰 구역은 화면(report_settings_screen.dart)이 감싸고 구역은 알리기만 한다.
    final asking = {...guard, 'visit/screens/settings/report_review_section.dart'}
        .difference(guardedElsewhere.keys.toSet());
    expect(asking, saveScreens);
  });

  test('적는 칸을 알리는 것(EditTracker)은 묻는 화면(LeaveGuard) 아래에만 있다', () {
    // 폼 위젯은 그것을 쓰는 화면이 감싼다.
    const forms = {
      'customer/screens/customer_form.dart',
      'customer/screens/pet_form.dart',
      'visit/screens/visit_form.dart',
      'visit/screens/settings/report_review_section.dart',
    };
    expect(tracked.difference({...guard, ...forms}), isEmpty);
    for (final form in forms) {
      final name = form.split('/').last;
      final users = {
        for (final e in sources.entries)
          if (e.key != form && e.value.contains("$name'")) e.key,
      };
      expect(users, isNotEmpty, reason: form);
      expect(
        users.difference(guard),
        isEmpty,
        reason: '$form 을 쓰는데 LeaveGuard 로 감싸지 않은 화면',
      );
    }
  });

  test('적어 둔 예외가 낡지 않았다', () {
    expect(sheetOnly.keys.toSet().difference(save), isEmpty);
    expect(sheetOnly.keys.toSet().intersection(guard), isEmpty);
    expect(guardedElsewhere.keys.toSet().difference(guard), isEmpty);
    expect(guardedElsewhere.keys.toSet().intersection(save), isEmpty);
  });

  test('뒤로 가기를 직접 막는 화면(PopScope)은 적어 둔 것뿐이다 — 나갈 때 묻는 것은 LeaveGuard 로 한다', () {
    expect(having('PopScope('), blocksBack.keys.toSet());
  });
}
