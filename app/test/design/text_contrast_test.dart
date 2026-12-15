import 'package:chagocnote/design/tokens/app_colors.dart';
import 'package:chagocnote/design/tokens/app_typography.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// 작은 글자의 권고 기준(WCAG 2.x AA) — 글자와 바탕의 대비 4.5:1.
const _minimum = 4.5;

/// 글자에 쓰는 색 토큰.
const _textColors = {
  'ink': AppColors.ink,
  'secondary': AppColors.secondary,
};

/// 글자가 놓이는 바탕 토큰 — 흰 카드, 배경 그라데이션의 위와 아래.
const _backgrounds = {
  'white': AppColors.white,
  'backgroundTop': AppColors.backgroundTop,
  'backgroundBottom': AppColors.backgroundBottom,
};

/// 글자 프리셋 전부 — 색은 글자 색 토큰이어야 한다.
const _presets = {
  'body': AppTypography.body,
  'bodyStrong': AppTypography.bodyStrong,
  'caption': AppTypography.caption,
  'titleKo': AppTypography.titleKo,
  'titleEn': AppTypography.titleEn,
  'bigNumeral': AppTypography.bigNumeral,
  'inviteCode': AppTypography.inviteCode,
  'italicLabel': AppTypography.italicLabel,
};

double _contrast(Color a, Color b) {
  final la = a.computeLuminance();
  final lb = b.computeLuminance();
  final hi = la > lb ? la : lb;
  final lo = la > lb ? lb : la;
  return (hi + 0.05) / (lo + 0.05);
}

void main() {
  test('글자 색 토큰은 바탕 토큰 셋 위에서 모두 4.5:1 을 넘는다', () {
    for (final text in _textColors.entries) {
      for (final background in _backgrounds.entries) {
        expect(
          _contrast(text.value, background.value),
          greaterThanOrEqualTo(_minimum),
          reason: '${text.key} 가 ${background.key} 위에서 기준에 못 미친다',
        );
      }
    }
  });

  test('글자 프리셋의 색은 글자 색 토큰이다', () {
    for (final preset in _presets.entries) {
      expect(
        _textColors.values,
        contains(preset.value.color),
        reason: '${preset.key} 의 색이 글자 색 토큰이 아니다',
      );
    }
  });

  test('보조 글자의 회색은 기준을 넘는 가장 밝은 값이다 — 한 단계 밝히면 가장 어두운 바탕에서 못 미친다', () {
    final v = (AppColors.secondary.r * 255).round() + 1;
    final lighter = Color.fromARGB(255, v, v, v);
    expect(_contrast(lighter, AppColors.backgroundBottom), lessThan(_minimum));
  });
}
