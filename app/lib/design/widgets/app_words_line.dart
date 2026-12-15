import 'package:flutter/widgets.dart';

import '../tokens/app_typography.dart';

/// 가운뎃점(` · `)으로 이은 줄 — 줄이 넘어갈 때 낱말 묶음이 쪼개지지 않는다.
///
/// 한글은 글자 사이 어디서나 줄이 바뀔 수 있어, 그냥 이어 그리면 "알림장 보냄"이 "냄" 한 글자만 다음 줄로
/// 넘어간다. 묶음 안의 띄어쓰기를 줄이 바뀌지 않는 띄어쓰기로, 글자 사이를 낱말 잇기 표(보이지 않는다)로
/// 이어 묶음이 통째로 넘어가게 한다. 가운뎃점은 앞 묶음에 붙는다(줄 머리에 오지 않는다).
/// 쉼표로 늘어놓은 묶음(`목욕, 위생`)은 쉼표 뒤에서는 바뀔 수 있고, 묶음 하나가 줄보다 길면 그 안에서 바뀐다.
///
/// 보이는 글자와 읽히는 글은 그대로다 — 한 줄에 들어가면 `Text(words.join(' · '))` 와 똑같이 그려지고,
/// 스크린리더와 `find.text` 는 `words.join(' · ')` 를 본다.
class AppWordsLine extends StatelessWidget {
  const AppWordsLine(
    this.words, {
    super.key,
    this.style = AppTypography.caption,
  });

  /// 가운뎃점 사이의 낱말 묶음들.
  final List<String> words;
  final TextStyle style;

  static const separator = ' · ';

  @override
  Widget build(BuildContext context) => Text.rich(
    TextSpan(
      children: [
        for (var i = 0; i < words.length; i++) ...[
          if (i > 0)
            const TextSpan(text: '$_noBreakSpace· ', semanticsLabel: separator),
          ..._unbroken(words[i]),
        ],
      ],
    ),
    style: style,
  );
}

/// 줄이 바뀌지 않는 띄어쓰기.
const _noBreakSpace = ' ';

/// 낱말 잇기 표(U+2060) — 폭이 없고 보이지 않는다. 양옆의 글자 사이에서 줄이 바뀌지 않는다.
/// 자간은 글자마다 붙어 이 표에도 붙으므로(Material 의 기본 글꼴 모양에 자간이 있다) 0 으로 둔다 —
/// 그래야 폭이 그냥 쓴 글과 같다.
const _joiner = TextSpan(
  text: '⁠',
  semanticsLabel: '',
  style: TextStyle(letterSpacing: 0),
);

/// 한글·한자처럼 글자 사이에서 줄이 바뀌는 글자인가. 영문·숫자끼리는 띄어쓰기에서만 바뀌어 잇지 않아도 된다.
bool _breaksAnywhere(String character) => character.runes.first >= 0x1100;

/// 두 글자 사이를 이어야 하는가. 띄어쓰기 옆은 잇지 않는다 — 묶음 안의 띄어쓰기는 스스로 줄이 바뀌지 않는
/// 띄어쓰기가 되고, 쉼표 뒤의 띄어쓰기는 줄이 바뀌는 자리로 남아야 한다.
bool _joins(String before, String after) =>
    before != ' ' &&
    after != ' ' &&
    (_breaksAnywhere(before) || _breaksAnywhere(after));

/// 묶음 하나를 줄이 바뀌지 않게 이은 조각들. 읽히는 글은 첫 조각이 묶음 전체를 들고 나머지는 비운다.
List<InlineSpan> _unbroken(String word) {
  final spans = <InlineSpan>[];
  final piece = StringBuffer();
  void flush() {
    spans.add(
      TextSpan(text: '$piece', semanticsLabel: spans.isEmpty ? word : ''),
    );
    piece.clear();
  }

  String? previous;
  for (final character in word.characters) {
    if (previous != null && _joins(previous, character)) {
      flush();
      spans.add(_joiner);
    }
    // 쉼표 뒤의 띄어쓰기는 그대로 둔다 — 늘어놓은 것은 쉼표 뒤에서 줄이 바뀌어도 된다.
    piece.write(character == ' ' && previous != ',' ? _noBreakSpace : character);
    previous = character;
  }
  flush();
  return spans;
}
