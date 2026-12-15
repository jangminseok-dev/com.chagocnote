import 'package:flutter/widgets.dart';

/// 차곡노트 디자인 톤 — 무채색 회백 배경에 검정 한 가지 포인트.
///
/// 색은 사진에서만 온다. 이 팔레트 밖의 색을 새로 들이지 않는다.
abstract final class AppColors {
  /// 배경 그라데이션 시작(위쪽).
  static const backgroundTop = Color(0xFFF5F5F5);

  /// 배경 그라데이션 끝(아래쪽).
  static const backgroundBottom = Color(0xFFECECEC);

  /// 본문 텍스트·아이콘·단일 포인트 색.
  static const ink = Color(0xFF161616);

  /// 읽어야 하는 회색 — 작은 글자(캡션), 입력 칸의 안내 글, 고르지 않은 탭의 글자와 아이콘. 작은 글자(11px)에
  /// 쓰여, 바탕 셋([white]·[backgroundTop]·[backgroundBottom]) 어디에서나 대비 4.5:1 을 넘는 가장 밝은
  /// 회색이다(`text_contrast_test`).
  static const secondary = Color(0xFF6B6B6B);

  /// 읽는 것이 아닌 회색 — 칩·버튼의 테두리, 점선, 줄 끝 화살표, 잉크색 글자 옆의 꾸밈 아이콘, 꺼진 버튼의
  /// 글자와 테두리, 흐린 시간 칸. 바탕 위 대비가 3:1 안팎이라 읽어야 하는 글자에는 쓰지 않는다([secondary]).
  static const muted = Color(0xFF8D8D8D);

  /// 구분선.
  static const line = Color(0xFFDCDCDC);

  /// 사진 테두리·글래스 채움·FAB 아이콘에만 쓰는 흰색.
  static const white = Color(0xFFFFFFFF);

  /// 시트 뒤에 까는 옅은 막(검정 26%). 뒤 화면이 비치되 시트의 흰 면과
  /// 또렷이 구분될 만큼만 어둡게 한다.
  static const scrim = Color(0x42000000);

  /// 배경에 쓰는 세로 방향 그라데이션.
  static const backgroundGradient = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [backgroundTop, backgroundBottom],
  );
}
