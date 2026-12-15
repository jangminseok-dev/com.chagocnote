import 'package:flutter/widgets.dart';

/// 앱이 기기의 글자 배율을 따라가는 상한.
///
/// 1.3배까지는 화면이 넘치지 않는다 — 다섯 화면(하루 목록·방문 상세·기록·예약 등록 ②·반려동물 상세)을
/// 보통의 테스트가 지킨다(`test/support/scale_shots.dart`). 그보다 크면 줄과 버튼이 화면 밖으로 넘친다.
/// 기기의 가장 큰 글자(2배 안팎)를 다 받도록 화면을 고치기 전까지는 여기서 묶는다.
const maxTextScale = 1.3;

/// `MaterialApp.builder` 에 꽂는다 — 그 아래의 모든 화면·시트·스낵바가 [maxTextScale] 까지만 커진다.
/// 작게 보는 설정과 상한 아래의 배율은 그대로 따라간다.
Widget limitTextScale(BuildContext context, Widget? child) =>
    MediaQuery.withClampedTextScaling(
      maxScaleFactor: maxTextScale,
      child: child!,
    );
