import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// 큰 글자 그림을 찍을 때만 켠다 — `flutter test --dart-define=SHOOT_SCALES=true`(tool/shoot_text_scales.sh).
/// 꺼져 있으면 테스트를 등록하지도 않는다. 보통의 `flutter test` 와 CI 에서는 돌지 않는다.
const shootScales = bool.fromEnvironment('SHOOT_SCALES');

/// 기기 설정의 글자 크기 배율 — 기본, 조금 크게, 가장 크게에 가까운 값.
const textScales = [1.0, 1.3, 2.0];

const _dir = 'build/screens/scale';

/// [name] 화면을 배율마다 띄워 `build/screens/scale/<name>-x<배율>.png` 로 남긴다.
///
/// 화면 비교 이미지와 달리 **비교하지 않는다** — 큰 글자에서 넘치거나 잘리거나 겹치는 곳을 사람이 보려는 것이다.
/// 넘침 오류(RenderFlex overflowed)는 테스트를 실패시키지 않고 `overflows.txt` 에 화면·배율·자리만 적는다
/// (화면의 글은 적지 않는다). [open] 은 그 화면의 테스트 파일이 쓰는 여는 도우미를 그대로 부른다.
/// 크기는 폰 한 화면(390×844, 2배 밀도)이다 — 아래로 굴려야 보이는 곳은 찍히지 않는다.
void scaleShots(
  String name,
  Key screen,
  Future<void> Function(WidgetTester tester) open,
) {
  if (!shootScales) return;
  for (final scale in textScales) {
    testWidgets('큰 글자 그림 — $name ×$scale', (tester) async {
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final overflows = <String>{};
      final before = FlutterError.onError;
      final comparator = goldenFileComparator;
      FlutterError.onError = (details) {
        final text = details.toString();
        final overflow = RegExp(r'overflowed by [\d.]+ pixels on the \w+').firstMatch(text);
        if (overflow == null) return before?.call(details);
        final where = RegExp(r'lib/(\S+\.dart:\d+)').firstMatch(text)?.group(1) ?? '자리 모름';
        overflows.add('${overflow.group(0)} — $where');
      };
      goldenFileComparator = _Writer();
      try {
        await open(tester);
        tester.view.devicePixelRatio = 2.0;
        tester.view.physicalSize = const Size(780, 1688);
        await tester.pumpAndSettle();
        await expectLater(find.byKey(screen), matchesGoldenFile('$name-x$scale.png'));
      } finally {
        FlutterError.onError = before;
        goldenFileComparator = comparator;
      }
      File('$_dir/overflows.txt').writeAsStringSync(
        overflows.isEmpty
            ? '$name ×$scale: 넘침 없음\n'
            : overflows.map((o) => '$name ×$scale: $o\n').join(),
        mode: FileMode.append,
      );
    });
  }
}

/// 받은 그림을 그대로 파일에 쓴다. 비교하지 않는다.
class _Writer extends GoldenFileComparator {
  @override
  Future<bool> compare(Uint8List imageBytes, Uri golden) async {
    await update(golden, imageBytes);
    return true;
  }

  @override
  Future<void> update(Uri golden, Uint8List imageBytes) async {
    final file = File('$_dir/${golden.pathSegments.last}');
    file.parent.createSync(recursive: true);
    file.writeAsBytesSync(imageBytes);
  }
}
