import 'package:chagocnote/features/visit/state/training_settings_rules.dart';
import 'package:chagocnote/l10n/app_strings.dart';
import 'package:flutter_test/flutter_test.dart';

typedef _Row = ({String name, int position});

int _pos(_Row r) => r.position;

_Row _row(String name, int position) => (name: name, position: position);

void main() {
  group('cleanSettingLabel', () {
    test('앞뒤 공백을 걷고, 비면 null', () {
      expect(cleanSettingLabel('  목표  '), '목표');
      expect(cleanSettingLabel('   '), isNull);
    });
  });

  group('settingLabelProblem', () {
    test('빈 이름·31자·줄바꿈은 각 문구, 30자는 통과', () {
      expect(settingLabelProblem(''), AppStrings.settingNameEmpty);
      expect(settingLabelProblem('   '), AppStrings.settingNameEmpty);
      expect(settingLabelProblem('a' * 31), AppStrings.settingNameTooLong);
      expect(settingLabelProblem('한\n줄'), AppStrings.settingNameOneLine);
      expect(settingLabelProblem('가' * 30), isNull);
    });

    test('글자 수는 코드 포인트로 센다', () {
      expect(settingLabelProblem('🐶' * 30), isNull);
      expect(settingLabelProblem('🐶' * 31), AppStrings.settingNameTooLong);
    });
  });

  group('fieldUnitProblem', () {
    test('10자를 넘으면 문구, 아니면 null', () {
      expect(fieldUnitProblem('가' * 11), AppStrings.fieldUnitTooLong);
      expect(fieldUnitProblem('가' * 10), isNull);
      expect(fieldUnitProblem(''), isNull);
    });
  });

  group('renumbered', () {
    final a = _row('a', 0), b = _row('b', 1), c = _row('c', 2);

    test('맨 끝을 올리면 이웃과 맞바꾸고 바뀌는 것만 싣는다', () {
      expect(renumbered([a, b, c], 2, up: true, positionOf: _pos), [
        (c, 1),
        (b, 2),
      ]);
    });

    test('같은 위치가 있어도 새 차례를 0 부터 매긴다', () {
      final a0 = _row('a', 0), b0 = _row('b', 0), c1 = _row('c', 1);

      // 새 차례 b,a,c → 0,1,2. b 는 0 그대로라 빠진다.
      expect(renumbered([a0, b0, c1], 1, up: true, positionOf: _pos), [
        (a0, 1),
        (c1, 2),
      ]);
    });

    test('아래로 옮긴다', () {
      expect(renumbered([a, b, c], 0, up: false, positionOf: _pos), [
        (b, 0),
        (a, 1),
      ]);
    });

    test('맨 위의 위·맨 아래의 아래·범위 밖은 빈 목록', () {
      expect(renumbered([a, b, c], 0, up: true, positionOf: _pos), isEmpty);
      expect(renumbered([a, b, c], 2, up: false, positionOf: _pos), isEmpty);
      expect(renumbered([a, b, c], 5, up: true, positionOf: _pos), isEmpty);
      expect(renumbered([a, b, c], -1, up: false, positionOf: _pos), isEmpty);
    });
  });
}
