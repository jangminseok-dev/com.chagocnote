import 'dart:io';

import 'package:chagocnote/design/text_scale_limit.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// 큰 글자 그림을 찍을 때만 켠다 — `flutter test --dart-define=SHOOT_SCALES=true`(tool/shoot_text_scales.sh).
/// 꺼져 있으면 그림 찍는 테스트는 등록하지도 않는다. 보통의 `flutter test` 와 CI 에서는 돌지 않는다.
const shootScales = bool.fromEnvironment('SHOOT_SCALES');

/// 기기 설정의 글자 크기 배율 — 기본, 조금 크게, 가장 크게에 가까운 값.
/// 앱은 [maxTextScale] 까지만 따라가므로 그보다 큰 배율의 그림은 상한의 그림과 같아야 한다.
const textScales = [1.0, 1.3, 2.0];

const _dir = 'build/screens/scale';

/// 폰 한 화면(390×844, 2배 밀도).
void _phone(WidgetTester tester) {
  tester.view.devicePixelRatio = 2.0;
  tester.view.physicalSize = const Size(780, 1688);
}

/// [name] 화면의 큰 글자 확인 둘.
///
/// **보통의 `flutter test`**: 앱이 따라가는 가장 큰 배율([maxTextScale])에서 화면이 넘치지 않는다
/// (RenderFlex overflowed 가 나면 실패한다). 화면을 고쳐 줄이 넘치게 되면 여기서 걸린다.
///
/// **그림 찍기**(`SHOOT_SCALES`): 배율마다 띄워 `build/screens/scale/<name>-x<배율>.png` 로 남긴다.
/// 화면 비교 이미지와 달리 **비교하지 않는다** — 큰 글자에서 넘치거나 잘리거나 겹치는 곳을 사람이 보려는 것이다.
/// 넘침 오류는 테스트를 실패시키지 않고 `overflows.txt` 에 화면·배율·자리만 적는다(화면의 글은 적지 않는다).
///
/// [open] 은 그 화면의 테스트 파일이 쓰는 여는 도우미를 그대로 부른다.
/// 크기는 폰 한 화면이다 — 아래로 굴려야 보이는 곳은 보지 않는다.
void scaleShots(
  String name,
  Key screen,
  Future<void> Function(WidgetTester tester) open,
) {
  testWidgets('글자 배율 $maxTextScale배에서 넘치지 않는다 — $name', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = maxTextScale;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await open(tester);
    _phone(tester);
    await tester.pumpAndSettle();

    final context = tester.element(find.byKey(screen));
    expect(MediaQuery.textScalerOf(context).scale(10), 10 * maxTextScale);
    expect(tester.takeException(), isNull);
  });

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
        _phone(tester);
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

/// 값을 자리로 나눈 화면(2026-12-17 사용자 결정)이 좁은 폰과 큰 글자에서도 넘치지 않는지 보는 크기들.
/// 이름 → (폭, 글자 배율). 320 은 작은 아이폰에서 화면을 크게 보기로 두었을 때의 폭이다.
const layoutSizes = {
  'normal': (390.0, 1.0),
  'narrow': (320.0, 1.0),
  'large': (390.0, maxTextScale),
  'narrow-large': (320.0, maxTextScale),
};

/// [layoutSizes] 마다 화면이 넘치지 않는다. `SHOOT_SCALES` 면 `build/screens/scale/<name>-<크기>.png` 와,
/// 화면 읽기가 읽는 글을 차례대로 적은 `<name>.txt` 도 남긴다(자료는 전부 가짜 값이다).
/// [height] 는 내용이 다 보이는 높이다. 화면 위에 뜬 시트처럼 [screen] 밖의 것을 찍으려면 [target] 을 준다.
/// 크기마다 더 볼 것이 있으면 [check] 에 적는다(크기 이름은 [layoutSizes] 의 열쇠다).
void layoutShots(
  String name,
  Key screen,
  Future<void> Function(WidgetTester tester) open, {
  required double height,
  Finder Function()? target,
  void Function(WidgetTester tester, String size)? check,
}) {
  for (final MapEntry(key: size, value: (width, scale)) in layoutSizes.entries) {
    testWidgets('폭 ${width.toInt()}, 글자 배율 $scale 에서 넘치지 않는다 — $name', (tester) async {
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final handle = tester.ensureSemantics();
      await open(tester);
      tester.view.devicePixelRatio = 2.0;
      tester.view.physicalSize = Size(width * 2, height * 2);
      await tester.pumpAndSettle();

      // 넘쳐도 그림은 남긴다 — 어디가 넘쳤는지 눈으로 본다.
      final overflow = tester.takeException();
      if (shootScales) {
        final comparator = goldenFileComparator;
        goldenFileComparator = _Writer();
        try {
          await expectLater(target?.call() ?? find.byKey(screen), matchesGoldenFile('$name-$size.png'));
        } finally {
          goldenFileComparator = comparator;
        }
        if (size == 'normal') {
          File('$_dir/$name.txt').writeAsStringSync(
            [
              for (final node in tester.semantics.simulatedAccessibilityTraversal())
                if (node.label.isNotEmpty) '- ${node.label.replaceAll('\n', ' / ')}',
            ].join('\n'),
          );
        }
      }
      handle.dispose();
      expect(overflow, isNull);
      check?.call(tester, size);
    });
  }
}
