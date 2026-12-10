import 'package:flutter/material.dart';

import '../../../design/tokens/app_colors.dart';
import '../../../design/tokens/app_spacing.dart';
import '../../../design/tokens/app_typography.dart';
import '../../../design/widgets/app_card.dart';
import '../../../l10n/app_strings.dart';
import '../api/report_models.dart';

/// 알림장의 교육 부분 — 미용 부분의 매장 칸 카드(제목 없음)와 `오늘의 교육` 카드(웹 `Training.tsx` 와
/// 같은 줄 순서·모양). 알림장 미리 보기와 알림장 설정의 "보호자가 받는 모습"이 함께 쓴다.
///
/// 온 줄만 그리고, 둘 다 비면 아무것도 그리지 않는다. 앞에 한 칸(lg)을 띄워 그린다.
class ReportTrainingPart extends StatelessWidget {
  const ReportTrainingPart({
    super.key,
    required this.training,
    required this.extras,
  });

  final ReportTraining? training;
  final List<ReportExtra> extras;

  @override
  Widget build(BuildContext context) {
    final training = this.training;
    if (training == null && extras.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (extras.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.lg),
          AppCard(
            key: const ValueKey('report-section-extras'),
            child: _Pairs(extras),
          ),
        ],
        if (training != null) ...[
          const SizedBox(height: AppSpacing.lg),
          const Padding(
            padding: EdgeInsets.only(bottom: AppSpacing.sm),
            child: Text(
              AppStrings.reportTrainingTitle,
              style: AppTypography.caption,
            ),
          ),
          AppCard(
            key: const ValueKey('report-section-training'),
            child: _lines(training),
          ),
        ],
      ],
    );
  }

  /// 줄 사이에 가는 선을 긋는다(웹의 `.training > * + *`).
  Widget _lines(ReportTraining t) {
    final lines = <Widget>[
      if (t.program != null)
        _Line(
          'program',
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
            child: Text(t.program!, style: AppTypography.bodyStrong),
          ),
        ),
      if (t.goal != null) _stack('goal', t.goal!.label, t.goal!.text),
      if (t.activities != null)
        _stack(
          'activities',
          t.activities!.label,
          t.activities!.items.join(' · '),
        ),
      if (t.tension != null)
        _Line(
          'tension',
          child: _Pairs([
            ReportExtra(
              label: t.tension!.label,
              value: '${t.tension!.level} ${t.tension!.name}',
            ),
          ]),
        ),
      if (t.reactions != null)
        _Line(
          'reactions',
          child: _Stack(
            label: t.reactions!.label,
            child: _Pairs([
              for (final r in t.reactions!.items)
                ReportExtra(label: r.label, value: '${r.level} ${r.name}'),
            ]),
          ),
        ),
      if (t.stopped != null)
        _stack('stopped', t.stopped!.label, t.stopped!.text),
      if (t.homework != null)
        _stack('homework', t.homework!.label, t.homework!.text),
      if (t.extras.isNotEmpty) _Line('extras', child: _Pairs(t.extras)),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < lines.length; i++) ...[
          if (i > 0) const _Rule(),
          lines[i],
        ],
      ],
    );
  }

  Widget _stack(String name, String label, String text) => _Line(
    name,
    child: _Stack(
      label: label,
      child: Text(text, style: AppTypography.body),
    ),
  );
}

class _Line extends StatelessWidget {
  const _Line(this.name, {required this.child});

  final String name;
  final Widget child;

  @override
  Widget build(BuildContext context) =>
      KeyedSubtree(key: ValueKey('report-line-$name'), child: child);
}

class _Rule extends StatelessWidget {
  const _Rule();

  @override
  Widget build(BuildContext context) =>
      const SizedBox(height: 1, child: ColoredBox(color: AppColors.line));
}

/// 쌓은 줄 — 작은 이름 위, 글(또는 짝 줄) 아래. 줄바꿈은 글이 그대로 살린다.
class _Stack extends StatelessWidget {
  const _Stack({required this.label, required this.child});

  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: AppTypography.caption),
        const SizedBox(height: 2),
        child,
      ],
    ),
  );
}

/// 짝 줄 — 이름 왼쪽(제 폭만큼, 반 폭까지)·값 오른쪽(남은 폭).
class _Pairs extends StatelessWidget {
  const _Pairs(this.rows);

  final List<ReportExtra> rows;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final half = (box.maxWidth - AppSpacing.md) / 2;
      return Column(
        children: [
          for (final row in rows)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ConstrainedBox(
                    constraints: BoxConstraints(maxWidth: half),
                    child: Text(row.label, style: AppTypography.caption),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Text(
                      row.value,
                      style: AppTypography.body,
                      textAlign: TextAlign.right,
                    ),
                  ),
                ],
              ),
            ),
        ],
      );
    },
  );
}
