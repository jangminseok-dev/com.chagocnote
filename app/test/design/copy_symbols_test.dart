import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// 화면의 글은 기호로 잇지 않는다(2026-12-17 사용자 결정) — 가운뎃점·줄표·화살표가 코드에 새로 들어오면
/// 실패한다. 주석은 보지 않는다. 날짜와 시각의 범위를 나타내는 짧은 줄표(–)는 잇는 기호가 아니라서 보지 않는다.
final _symbols = RegExp('[·—→]');

const _layout = '서로 다른 값을 이은 줄 — 배치를 바꾸는 묶음에서 고치고 여기서 지운다';
const _widget = '위의 줄들을 그리는 위젯이다 — 이은 줄이 없어지면 함께 없어진다';
const _bullet = '줄 앞의 글머리 — 배치를 바꾸는 묶음에서 본다';
const _mask = '전화번호 앞자리를 가리는 표시 — 글을 잇는 것이 아니다';

/// 남겨 둔 줄 — 까닭마다 (파일, 줄 그대로, 그 파일에 있는 수). 줄을 고치면 여기서도 고치거나 지운다.
const _allowed = <String, List<(String, String, int)>>{
  _layout: [
    ('features/customer/screens/customer_labels.dart', r'''].join(' · ');''', 1),
    ('features/customer/screens/family_card_view.dart', r'''text: '${card.name} · ${maskedTail(card.phoneMasked)}',''', 1),
    ('features/customer/screens/family_card_view.dart', r'''const TextSpan(text: ' · '),''', 1),
    ('features/customer/screens/family_card_view.dart', r''''${pet.breed} · ${pet.ageLabel}',''', 2),
    ('features/customer/screens/guardian_link_row.dart', r"""? '${_label(link.linkedAt)} · ${AppStrings.guardianFamilyCount(link.familyCount)}'""", 1),
    ('features/customer/screens/pet_detail_screen.dart', r''''$consent · ${formatDate(c.marketingConsentChangedAt)}',''', 1),
    ('features/sales/state/sales_rules.dart', r''''$shopName · ${_sharePeriod(s)}',''', 1),
    ('features/sales/state/sales_rules.dart', r''''매출 ${won(s.revenue)}원 · 방문 ${s.visitCount}건',''', 1),
    ('features/sales/state/sales_rules.dart', r'''].join(' · '),''', 1),
    ('features/visit/screens/calendar_tab.dart', r'''].join(' · '),''', 1),
    ('features/visit/screens/day_screen.dart', r'''].join(' · '),''', 2),
    ('features/visit/screens/day_screen.dart', r'''text: ' · ${menusLabel(group.first.menus)}',''', 1),
    ('features/visit/screens/draft_screen.dart', r''''${c.name} · ${maskedTail(c.phoneMasked)}',''', 1),
    ('features/visit/screens/feed_view.dart', r''''${pet.breed} · ${formatWeight(pet.weightKg)}',''', 1),
    ('features/visit/screens/feed_view.dart', r'''].join(' · '),''', 1),
    ('features/visit/screens/feed_view.dart', r'''Text(marks.join(' · '), style: AppTypography.caption),''', 1),
    ('features/visit/screens/photo_viewer_screen.dart', r''''${phaseLabel(current.phase)} · ${index + 1} / ${gallery.length}',''', 1),
    ('features/visit/screens/program_screen.dart', r"""? '${AppStrings.programActive} · ${AppStrings.programStartedOnLine(p.startedOn)}'""", 1),
    ('features/visit/screens/record_field_inputs.dart', r'''if (mark != null) Text(' · $mark', style: AppTypography.caption),''', 1),
    ('features/visit/screens/record_training_section.dart', r'''return no == null ? title : '$title · ${AppStrings.trainingSession(no)}';''', 1),
    ('features/visit/screens/record_training_section.dart', r'''label: '${p.title} · ${AppStrings.trainingSession(p.nextSessionNo)}',''', 1),
    ('features/visit/screens/register_visit_screen.dart', r''': '${customer.name} · ${maskedTail(customer.phone)}',''', 1),
    ('features/visit/screens/register_visit_screen.dart', r''''${card.name} · ${card.phoneMasked}',''', 1),
    ('features/visit/screens/revisits_screen.dart', r'''const Text(' · ', style: AppTypography.caption),''', 1),
    ('features/visit/screens/settings/menu_settings_screen.dart', r"""' · ${price == null ? AppStrings.priceUnset : AppStrings.wonText(price)}'""", 1),
    ('features/visit/screens/settings/menu_settings_screen.dart', r''''${menu.isTraining ? ' · ${AppStrings.trainingMenuMark}' : ''}',''', 1),
    ('features/visit/screens/settings/schedule_settings_screen.dart', r'''].join(' · '),''', 1),
    ('features/visit/screens/visit_detail_body.dart', r''''${dayLabel(visit.startsAt.wall)} · ${hhmm(visit.startsAt.wall)} – ${hhmm(visit.endsAt.wall)}',''', 1),
    ('features/visit/screens/visit_detail_body.dart', r''''${previous == null ? AppStrings.none : dayLabel(previous.startsAt.wall)} · ${AppStrings.noShowCount(detail.noShowCount)}',''', 1),
    ('features/visit/screens/visit_detail_care_card.dart', r''''${i.name} · ${AppStrings.wonText(i.amount)}',''', 1),
    ('features/visit/screens/visit_detail_care_card.dart', r'''].join(' · '),''', 1),
    ('features/visit/screens/visit_detail_care_card.dart', r''''${AppStrings.todayCareLabel} · ${dayLabel(startsAt.wall)}',''', 1),
    ('features/visit/screens/visit_detail_report_cards.dart', r'''viewed == null ? period : '${_at(viewed)} · $period',''', 1),
    ('features/visit/screens/visit_detail_who_card.dart', r'''].join(' · '),''', 1),
    ('features/visit/screens/visit_edit_screen.dart', r''''${ownerLabel(visit.customer)} · ${statusLabel(visit.status)}',''', 1),
    ('features/visit/screens/visit_notifications_block.dart', r'''return '$kind · $state';''', 1),
    ('features/visit/screens/visit_training_card.dart', r'''head.write(' · $programTitle');''', 1),
    ('features/visit/screens/wrap_up_screen.dart', r''''${hhmm(visit.startsAt.wall)} · ${menusLabel(visit.menus)}',''', 1),
    ('features/visit/state/program_rules.dart', r''': '${p.title} · ${AppStrings.trainingSession(p.sessionCount)}';''', 1),
    ('features/visit/state/program_rules.dart', r'''p.now == null ? '${p.first}' : '${p.first} → ${p.now}';''', 1),
    ('features/visit/state/program_rules.dart', r'''].join(' · ');''', 1),
    ('features/visit/state/wrap_up_rules.dart', r'''String remainingLine(DayCounts counts) => [for (final w in remainingWords(counts)) w.$2].join(' · ');''', 1),
    ('l10n/app_strings.dart', r'''static String revisitDueLine(int weeks, int days) => '$weeks주마다 · $days일 지남';''', 1),
    ('l10n/app_strings.dart', r'''days == 0 ? '$weeks주마다 · 오늘쯤' : '$weeks주마다 · $days일 뒤쯤';''', 1),
    ('l10n/app_strings.dart', r'''static String revisitEstimatedLine(int weeksAgo) => '$weeksAgo주 전에 왔어요 · 어림';''', 1),
    ('l10n/app_strings.dart', r'''static String wrapUpDoneCounts(int completed, int reports) => '완료 $completed · 알림장 $reports';''', 1),
    ('l10n/app_strings.dart', r''''$weeks주 뒤 $when · $source';''', 1),
    ('l10n/app_strings.dart', r'''static String cycleManual(int weeks) => '$weeks주마다 와요 · 직접 정함';''', 1),
    ('l10n/app_strings.dart', r'''static String cycleComputed(int weeks) => '보통 $weeks주마다 와요 · 지난 방문에서 계산';''', 1),
    ('l10n/app_strings.dart', r''''${fullDate(at)} · $via · $name';''', 1),
    ('l10n/app_strings.dart', r''''${owner == null || owner.isEmpty ? '' : '$owner · '}${sent.month}월 ${sent.day}일에 보냄 · ${expires.month}월 ${expires.day}일까지';''', 1),
    ('l10n/app_strings.dart', r''''${guardian == null || guardian.isEmpty ? '' : '$guardian · '}${on.month}월 ${on.day}일에 받음';''', 1),
    ('l10n/app_strings.dart', r'''].join(' · ');''', 1),
    ('l10n/app_strings.dart', r'''completed > 0 ? '$visits마리 · $completed마리 완료' : '$visits마리';''', 1),
    ('l10n/app_strings.dart', r'''static String searchMeta(String kind, DateTime date) => '$kind · ${date.month}월 ${date.day}일';''', 1),
    ('l10n/app_strings.dart', r'''static String trainingAddFor(String line) => '교육 기록 추가 · $line';''', 1),
    ('l10n/app_strings.dart', r'''static const programProgressTitle = '처음 → 지금';''', 1),
    ('l10n/app_strings.dart', r'''static String programSessionLine(int n, DateTime d) => '${trainingSession(n)} · ${d.month}월 ${d.day}일';''', 1),
    ('l10n/app_strings.dart', r'''static String trainingCountLine(String name, int n) => '$name · $n개';''', 1),
    ('l10n/app_strings.dart', r''''text' => '$recordFieldKindText · 200자까지',''', 1),
    ('l10n/app_strings.dart', r''': '$recordFieldKindNumber · $unit',''', 1),
    ('l10n/app_strings.dart', r'''return reportVisible ? '$kind · 알림장에 나가요' : kind;''', 1),
    ('l10n/app_strings.dart', r'''static const reportTrainingSampleProgram = '입질 없는 미용 · 4회차';''', 1),
  ],
  _widget: [
    ('design/widgets/app_words_line.dart', r'''static const separator = ' · ';''', 1),
    ('design/widgets/app_words_line.dart', r'''const TextSpan(text: '$_noBreakSpace· ', semanticsLabel: separator),''', 1),
  ],
  _bullet: [
    ('features/account/screens/withdraw_screen.dart', r'''child: Text('· $text', style: AppTypography.body),''', 1),
    ('features/visit/screens/visit_form.dart', r''''· ${warningLabel(w)}',''', 1),
  ],
  _mask: [
    ('features/customer/state/customer_input.dart', r'''return '··$last';''', 1),
  ],
};

/// 주석을 걷어 낸 줄들 가운데 기호가 든 것과 그 수. 주소의 `//` 는 앞에 `:` 가 있어 남는다.
Map<(String, String), int> _found() {
  final found = <(String, String), int>{};
  final files = Directory('lib').listSync(recursive: true).whereType<File>().where((f) => f.path.endsWith('.dart'));
  for (final file in files) {
    for (final raw in file.readAsLinesSync()) {
      final line = raw.replaceFirstMapped(RegExp(r'(^|[^:])//.*$'), (m) => m[1]!).trim();
      if (!_symbols.hasMatch(line)) continue;
      found.update((file.path.substring('lib/'.length), line), (n) => n + 1, ifAbsent: () => 1);
    }
  }
  return found;
}

void main() {
  final found = _found();
  final allowed = {
    for (final rows in _allowed.values)
      for (final (path, line, count) in rows) (path, line): count,
  };

  test('화면의 글에 가운뎃점·줄표·화살표가 새로 들어오지 않았다', () {
    expect([
      for (final MapEntry(:key, :value) in found.entries)
        if (value > (allowed[key] ?? 0)) '${key.$1}: ${key.$2}',
    ], isEmpty);
  });

  test('남겨 둔 줄은 모두 아직 쓰인다', () {
    expect([
      for (final MapEntry(:key, :value) in allowed.entries)
        if ((found[key] ?? 0) < value) '${key.$1}: ${key.$2}',
    ], isEmpty);
  });
}
