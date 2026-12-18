import 'package:chagocnote/l10n/app_strings.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('끝 글자에 받침이 있으면 앞의 조사, 없으면 뒤의 조사', () {
    expect(AppStrings.withParticle('몽실', '은', '는'), '몽실은');
    expect(AppStrings.withParticle('콩이', '은', '는'), '콩이는');
    expect(AppStrings.withParticle('그 전 달', '과', '와'), '그 전 달과');
    expect(AppStrings.withParticle('그 전 주', '과', '와'), '그 전 주와');
  });

  // 한글이 아닌 글자는 받침을 알 수 없어 받침이 없는 쪽으로 고른다.
  // 소리 내어 읽으면 받침이 있는 이름(Bob, 3)도 '는'·'와'가 붙는다.
  test('영문이나 숫자로 끝나면 받침이 없는 쪽', () {
    expect(AppStrings.withParticle('Coco', '은', '는'), 'Coco는');
    expect(AppStrings.withParticle('Bob', '은', '는'), 'Bob는');
    expect(AppStrings.withParticle('콩이2', '은', '는'), '콩이2는');
    expect(AppStrings.withParticle('3', '과', '와'), '3와');
  });
}
