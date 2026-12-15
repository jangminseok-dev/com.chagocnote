import 'package:flutter/services.dart';

/// 금액(원)을 적는 칸의 입력 규칙 — 적는 동안에도 천 단위 쉼표로 보인다(`55000` → `55,000`).
/// 숫자만 받고 [maxDigits] 자리까지다(가득 찬 칸에 더 치면 받지 않는다).
///
/// 칸의 글자에는 쉼표가 들어 있다. 값으로 읽을 때는 [amountOf], 값을 칸에 넣을 때는 [amountText] 를 쓴다
/// (컨트롤러에 직접 넣는 글자는 이 규칙을 거치지 않는다).
///
/// 커서는 숫자를 기준으로 둔다 — 쉼표가 생기거나 사라져도 커서 앞의 숫자 개수는 그대로다.
/// 쉼표만 지워지는 누르기(쉼표 바로 뒤에서 지우기)는 그 앞의 숫자를 지운 것으로 본다.
class AmountInputFormatter extends TextInputFormatter {
  const AmountInputFormatter({this.maxDigits = 9});

  final int maxDigits;

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    var raw = newValue.text;
    var base = newValue.selection.baseOffset;
    var extent = newValue.selection.extentOffset;
    final oldDigits = _digits(oldValue.text);

    // 쉼표 하나만 사라졌다 — 지우기가 쉼표에 걸린 것이다. 숫자 하나를 대신 지운다.
    if (oldValue.selection.isCollapsed &&
        newValue.selection.isCollapsed &&
        raw.length == oldValue.text.length - 1 &&
        _digits(raw) == oldDigits) {
      final at = base;
      if (oldValue.selection.baseOffset == at + 1 && at > 0) {
        // 뒤에서 지웠다(백스페이스) — 쉼표 앞의 숫자.
        raw = raw.substring(0, at - 1) + raw.substring(at);
        base = extent = at - 1;
      } else if (oldValue.selection.baseOffset == at && at < raw.length) {
        // 앞에서 지웠다(delete) — 쉼표 뒤의 숫자.
        raw = raw.substring(0, at) + raw.substring(at + 1);
      }
    }

    var digits = _digits(raw);
    var before = _digitsBefore(raw, base);
    var beforeExtent = _digitsBefore(raw, extent);
    if (digits.length > maxDigits) {
      // 이미 가득 찬 칸에 더 쳤으면 그대로 둔다. 붙여 넣은 긴 글은 앞에서부터 자른다.
      if (oldDigits.length >= maxDigits && oldValue.selection.isCollapsed) {
        return oldValue;
      }
      digits = digits.substring(0, maxDigits);
      if (before > maxDigits) before = maxDigits;
      if (beforeExtent > maxDigits) beforeExtent = maxDigits;
    }

    final text = groupDigits(digits);
    return TextEditingValue(
      text: text,
      selection: newValue.selection.isValid
          ? TextSelection(
              baseOffset: _offsetAfter(text, before),
              extentOffset: _offsetAfter(text, beforeExtent),
            )
          : newValue.selection,
    );
  }
}

final _notDigit = RegExp(r'[^0-9]');

String _digits(String text) => text.replaceAll(_notDigit, '');

/// [text] 의 [offset] 앞에 있는 숫자의 수.
int _digitsBefore(String text, int offset) {
  if (offset <= 0) return 0;
  final end = offset > text.length ? text.length : offset;
  return _digits(text.substring(0, end)).length;
}

/// 쉼표가 든 [text] 에서 [count] 번째 숫자 바로 뒤의 자리.
int _offsetAfter(String text, int count) {
  if (count <= 0) return 0;
  var seen = 0;
  for (var i = 0; i < text.length; i++) {
    if (text[i] != ',') seen++;
    if (seen == count) return i + 1;
  }
  return text.length;
}

/// 숫자 글자를 세 자리마다 쉼표로 끊는다(`3250000` → `3,250,000`). 숫자가 아닌 글자는 버리고, 빈 글은 빈 글이다.
String groupDigits(String text) {
  final digits = _digits(text);
  final out = StringBuffer();
  for (var i = 0; i < digits.length; i++) {
    if (i > 0 && (digits.length - i) % 3 == 0) out.write(',');
    out.write(digits[i]);
  }
  return out.toString();
}

/// 금액 칸의 글자를 값으로 — 쉼표를 버리고 읽는다. 숫자가 없으면 null.
int? amountOf(String text) => int.tryParse(_digits(text));

/// 값을 금액 칸의 글자로. null 이면 빈 칸.
String amountText(int? amount) => amount == null ? '' : groupDigits('$amount');
