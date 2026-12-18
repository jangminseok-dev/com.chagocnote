import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// 화면의 글은 기호로 잇지 않는다(2026-12-17 사용자 결정) — 가운뎃점·줄표·화살표가 코드에 새로 들어오면
/// 실패한다. 주석은 보지 않는다. 날짜와 시각의 범위를 나타내는 짧은 줄표(–)는 잇는 기호가 아니라서 보지 않는다.
final _symbols = RegExp('[·—→]');

const _layout = '서로 다른 값을 이은 줄 — 배치를 바꾸는 묶음에서 고치고 여기서 지운다';
const _bullet = '줄 앞의 글머리 — 배치를 바꾸는 묶음에서 본다';
const _mask = '전화번호 앞자리를 가리는 표시 — 글을 잇는 것이 아니다';

/// 남겨 둔 줄 — 까닭마다 (파일, 줄 그대로, 그 파일에 있는 수). 줄을 고치면 여기서도 고치거나 지운다.
const _allowed = <String, List<(String, String, int)>>{
  _layout: [
    ('l10n/app_strings.dart', r'''static const reportTrainingSampleProgram = '입질 없는 미용 · 4회차';''', 1),
  ],
  _bullet: [
  ],
  _mask: [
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
