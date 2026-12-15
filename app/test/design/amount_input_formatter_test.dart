import 'package:chagocnote/design/widgets/amount_input_formatter.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

const _formatter = AmountInputFormatter();

/// `|` 가 커서다 — `55,|000`. 선택 범위는 `[` 와 `]`.
TextEditingValue _value(String marked) {
  final start = marked.indexOf('[');
  if (start >= 0) {
    final end = marked.indexOf(']') - 1;
    return TextEditingValue(
      text: marked.replaceAll('[', '').replaceAll(']', ''),
      selection: TextSelection(baseOffset: start, extentOffset: end),
    );
  }
  final cursor = marked.indexOf('|');
  return TextEditingValue(
    text: marked.replaceAll('|', ''),
    selection: TextSelection.collapsed(offset: cursor),
  );
}

String _marked(TextEditingValue value) {
  final s = value.selection;
  if (!s.isValid) return value.text;
  if (!s.isCollapsed) {
    return '${value.text.substring(0, s.start)}[${value.text.substring(s.start, s.end)}]${value.text.substring(s.end)}';
  }
  return '${value.text.substring(0, s.baseOffset)}|${value.text.substring(s.baseOffset)}';
}

/// [before] 에서 [typed](기기가 보낸 다음 값)로 바뀔 때 칸에 남는 글자와 커서.
String _after(String before, String typed) =>
    _marked(_formatter.formatEditUpdate(_value(before), _value(typed)));

void main() {
  group('groupDigits · amountOf · amountText', () {
    test('세 자리마다 쉼표로 끊는다 — 매출 탭의 표기와 같다', () {
      expect(groupDigits(''), '');
      expect(groupDigits('0'), '0');
      expect(groupDigits('999'), '999');
      expect(groupDigits('1000'), '1,000');
      expect(groupDigits('55000'), '55,000');
      expect(groupDigits('3250000'), '3,250,000');
      expect(groupDigits('999999999'), '999,999,999');
    });

    test('칸의 글자를 값으로 읽을 때 쉼표를 버린다 — 빈 칸은 null', () {
      expect(amountOf(''), isNull);
      expect(amountOf('0'), 0);
      expect(amountOf('55,000'), 55000);
      expect(amountOf('55000'), 55000);
      expect(amountOf('999,999,999'), 999999999);
    });

    test('값을 칸의 글자로 — null 은 빈 칸', () {
      expect(amountText(null), '');
      expect(amountText(0), '0');
      expect(amountText(55000), '55,000');
    });
  });

  group('적는 동안의 쉼표와 커서', () {
    test('끝에 이어 치면 커서는 끝에 있다', () {
      expect(_after('|', '5|'), '5|');
      expect(_after('550|', '5500|'), '5,500|');
      expect(_after('5,500|', '5,5000|'), '55,000|');
      expect(_after('999,999|', '999,9991|'), '9,999,991|');
    });

    test('가운데에 끼워 넣어도 커서는 친 숫자 바로 뒤에 있다 — 쉼표가 옮겨 가도 튀지 않는다', () {
      // 5|,000 에 5 를 친다 → 55|,000
      expect(_after('5|,000', '55|,000'), '55|,000');
      // 55|,000 에 1 을 친다 → 551|,000
      expect(_after('55|,000', '551|,000'), '551|,000');
      // 맨 앞에 1 을 친다 → 1|55,000
      expect(_after('|55,000', '1|55,000'), '1|55,000');
      // 쉼표 바로 뒤에 치면 그 자리에 들어간다 — 55,|000 → 551|,000
      expect(_after('55,|000', '55,1|000'), '551|,000');
    });

    test('끝에서 지우면 쉼표가 정리되고 커서는 끝에 있다', () {
      expect(_after('55,000|', '55,00|'), '5,500|');
      expect(_after('1,000|', '1,00|'), '100|');
      expect(_after('5|', '|'), '|');
    });

    test('가운데에서 지워도 커서 앞의 숫자 개수는 그대로다', () {
      // 1,23|4,567 에서 3 을 지운다 → 12|4,567
      expect(_after('1,23|4,567', '1,2|4,567'), '12|4,567');
    });

    test('쉼표 바로 뒤에서 지우면 쉼표가 아니라 그 앞의 숫자가 지워진다', () {
      // 55,|000 에서 백스페이스 — 기기는 쉼표만 지운 값(55|000)을 보낸다
      expect(_after('55,|000', '55|000'), '5|,000');
      expect(_after('1,234,|567', '1,234|567'), '123|,567');
    });

    test('쉼표 바로 앞에서 앞으로 지우면(delete) 쉼표 뒤의 숫자가 지워진다', () {
      expect(_after('55|,000', '55|000'), '5,5|00');
    });

    test('고른 범위를 바꿔 쳐도 숫자만 남기고 다시 끊는다', () {
      expect(_after('[55,000]', '7|'), '7|');
      expect(_after('5[5,0]00', '59|00'), '5,9|00');
    });

    test('숫자가 아닌 글자는 받지 않는다 — 붙여 넣은 글에서도 숫자만 남는다', () {
      expect(_after('|', '5a|'), '5|');
      expect(_after('|', '55,000원|'), '55,000|');
      expect(_after('|', ' 1 234 567 |'), '1,234,567|');
    });

    test('아홉 자리까지다 — 가득 찬 칸에 더 치면 그대로 두고, 긴 글을 붙이면 앞 아홉 자리만 남긴다', () {
      expect(_after('999,999,999|', '999,999,9991|'), '999,999,999|');
      expect(_after('999|,999,999', '9991|,999,999'), '999|,999,999');
      expect(_after('|', '12345678901234|'), '123,456,789|');
    });

    test('커서 없이 온 값(선택이 없다)도 끊는다', () {
      final out = _formatter.formatEditUpdate(
        TextEditingValue.empty,
        const TextEditingValue(text: '55000'),
      );
      expect(out.text, '55,000');
      expect(out.selection.isValid, isFalse);
    });
  });
}
