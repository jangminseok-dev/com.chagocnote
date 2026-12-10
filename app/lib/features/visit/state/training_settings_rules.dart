/// 교육 기록 설정(⑰-3c)의 순수 규칙 — 서버의 한도를 앱이 먼저 짚어 저장이 422 로 떨어지지 않게 한다.
library;

import '../../../l10n/app_strings.dart';

const settingNameMax = 30;
const fieldUnitMax = 10;

/// 제어 문자·형식 문자·줄·문단 나눔(서버의 `reject_control_chars` 와 같은 범주).
final _hidden = RegExp(r'[\p{Cc}\p{Cf}\p{Zl}\p{Zp}]', unicode: true);

/// 이름 칸의 글을 보낼 값으로 — 앞뒤 공백을 걷고, 비면 null.
String? cleanSettingLabel(String input) {
  final text = input.trim();
  return text.isEmpty ? null : text;
}

/// 이름의 문제. 없으면 null. 글자 수는 보이는 글자(코드 포인트)로 센다.
String? settingLabelProblem(String input) {
  final text = cleanSettingLabel(input);
  if (text == null) return AppStrings.settingNameEmpty;
  if (_hidden.hasMatch(text)) return AppStrings.settingNameOneLine;
  if (text.runes.length > settingNameMax) return AppStrings.settingNameTooLong;
  return null;
}

/// 단위의 문제. 빈 글은 단위 없음이라 문제가 아니다.
String? fieldUnitProblem(String input) =>
    input.trim().runes.length > fieldUnitMax ? AppStrings.fieldUnitTooLong : null;

/// [ordered] 의 [index] 를 이웃과 맞바꾼 목록을 0 부터 다시 매겨, **값이 바뀌는 것만** 새 차례로 돌려준다.
/// 같은 `position` 이 있어도 보이는 차례가 바뀐다. 맨 위의 up·맨 아래의 down·범위 밖은 빈 목록.
List<(T, int)> renumbered<T>(
  List<T> ordered,
  int index, {
  required bool up,
  required int Function(T) positionOf,
}) {
  final other = up ? index - 1 : index + 1;
  if (index < 0 ||
      index >= ordered.length ||
      other < 0 ||
      other >= ordered.length) {
    return const [];
  }
  final next = [...ordered];
  final moved = next[index];
  next[index] = next[other];
  next[other] = moved;
  return [
    for (var i = 0; i < next.length; i++)
      if (positionOf(next[i]) != i) (next[i], i),
  ];
}
