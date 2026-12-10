# 화면 전환 — 설계와 계획 (2026-12-10)

결정 기록 020 의 "⑰ 밖의 따로 정할 일"을 닫는다. 작은 묶음이라 설계와 계획을 한 장에 적는다.

## 왜 지금인가

곧 첫 매장 사장님과 실제 아이폰으로 하루의 흐름을 눌러 본다. 전환이 없고 밀어서 뒤로 가기가 안 되면 다른 반응이 묻힌다(`_docs/direction.md` — iOS 에서 쓰는 느낌을 먼저 본다).

## 확인한 원인

- go_router 18.0.0 이 `material_ui`·`cupertino_ui` 로 옮겼다. `lib/src/pages/material.dart` 의 `isMaterialApp` 은 `package:material_ui` 의 `MaterialApp` 을 조상에서 찾는다.
- 앱(`app/lib/app.dart`)은 `package:flutter/material.dart` 의 `MaterialApp.router` 를 쓴다 — 다른 클래스다. 그래서 go_router 는 "WidgetsApp 구성"으로 떨어져 `builder:` 로 둔 모든 경로를 `NoTransitionPage` 로 만든다.
- 재현: 실제 앱 구성으로 `/settings/account` 를 쌓고 `Navigator.pages` 의 형을 보면 `[NoTransitionPage<void>, NoTransitionPage<void>]` 였다(고치기 전의 `test/core/router/page_transition_test.dart`).
- 라우터는 한 겹이다 — `GoRoute` 48곳, 전부 `builder:`, `pageBuilder`·`ShellRoute` 없음.

## 견준 길

| 길 | 바뀌는 것 | 판단 |
|---|---|---|
| (가) 도우미 하나로 경로마다 페이지를 직접 정한다 | `core/router/screen_page.dart` 하나, 라우터의 `GoRoute(` 48곳의 이름 | **고른다.** 페이지의 형이 go_router 의 추측에 기대지 않는다. 새 패키지가 없고 화면 코드를 건드리지 않는다. |
| (나) go_router 를 17 로 내린다 | `pubspec.yaml` 한 줄 | 고르지 않는다. 다음에 올릴 때 같은 문제가 조용히 돌아오고, 고친 것(17.2 이후의 redirect·onExit 수정 포함)을 뒤로 돌린다. 원인을 미룰 뿐이다. |
| (다) 앱을 `material_ui` 의 `MaterialApp` 으로 옮긴다 | 직접 의존성 하나(새 패키지), 앱 전체의 material import | 고르지 않는다. `material_ui` 의 `Theme`·`Scaffold` 는 `flutter/material.dart` 의 것과 다른 클래스라 `MaterialApp` 만 바꾸면 화면이 테마를 찾지 못한다 — 앱 전체를 한 번에 옮겨야 하고, 플러그인이 띄우는 위젯과도 섞인다. 새 패키지는 더하지 않기로 했다. |

## 정한 것

1. **라우터의 화면은 전부 `screenRoute` 또는 `entryRoute` 로 만든다.** `screenRoute` 는 `MaterialPage`(플랫폼 기본 전환 — iOS 는 옆에서 밀려 들어오고 왼쪽 끝을 밀어 뒤로 간다, 안드로이드는 그 기본)다. 전환의 모양은 새로 만들지 않는다.
2. **진입 화면 셋(`/splash`·`/login`·`/home`)은 `entryRoute` 다 — 들어오고 나갈 때 움직이지 않는다(지금 그대로).** 이 셋은 쌓아서가 아니라 경로를 갈아 끼워 들어온다(스플래시 → 로그인·홈, 로그인 → 홈, 로그아웃 → 로그인). `MaterialPage` 로 두면 앱을 켤 때마다 홈이 옆에서 밀려 들어온다. 그 위에 쌓이는 화면의 전환(아래 화면이 살짝 밀리는 것)은 받는다 — 전환의 모양은 `MaterialPage` 와 같은 것을 쓰고 시간만 0 이다. `/invite`·`/shops/select` 는 설정에서 쌓아 여는 화면이기도 해서 `screenRoute` 다(매장이 없거나 여럿인 계정이 앱을 켤 때는 밀려 들어온다).
3. **iOS 에서 뒤로 가기를 막은 화면의 왼쪽 끝을 밀면 시스템 뒤로 가기와 같은 일을 한다**(`BlockedBackSwipe`). 플랫폼의 밀어서 뒤로 가기는 `PopScope(canPop: false)` 인 화면에서 아예 움직이지 않고 `onPopInvokedWithResult` 도 부르지 않는다 — 사용자는 왜 안 되는지 알 수 없다. 그래서 막힌 동안에만, 왼쪽 끝 20(플랫폼 제스처의 폭)에서 시작해 오른쪽으로 48 이상 민 손짓을 `Navigator.maybePop` 으로 넘긴다. 화면마다 하는 일은 안드로이드의 시스템 뒤로 가기와 같다:

   | 화면 | 막는 때 | 끝을 밀면 |
   |---|---|---|
   | 프로그램 고치기 · 서류 글 고치기 · 문진표 질문 | 고친 것이 있을 때 | 나갈지 묻는다 |
   | 동의서 서명 | 서명하는 중 | 그만둘지 묻는다 |
   | 예약 등록 · 고객 등록 | 뒤 단계에 있을 때 | 앞 단계로 돌아간다 |
   | 기록 · 알림장 미리 보기 | 보내는 중 | 아무 일도 없다 |

   막히지 않은 화면에서는 아무것도 하지 않는다(플랫폼 제스처가 한다). 제스처 경합에 끼지 않게 `Listener` 로만 본다.
4. **못 박기**: `test/core/router/page_transition_test.dart` 가 라우터의 모든 경로를 돌며 `builder` 가 없고 `pageBuilder` 가 만든 페이지가 `NoTransitionPage`·`CustomTransitionPage` 가 아닌지(진입 셋은 `EntryPage`, 나머지는 `MaterialPage`), 실제 앱 구성에서 쌓은 화면이 여러 프레임에 걸쳐 들어오고 나가는지, iOS 에서 끝을 밀어 닫히는지 본다.

## 하지 않는 것

- 화면의 모양·문구·업무 규칙을 바꾸지 않는다. 나가기 전에 묻지 않던 화면에 묻는 창을 더하지 않는다(아래 "정할 것").
- 새 패키지를 더하지 않는다.

## 계획

- [x] 재현 테스트 — 실제 앱 구성에서 페이지의 형(`NoTransitionPage`)
- [x] `core/router/screen_page.dart` — `screenRoute`·`entryRoute`·`screenPage`·`EntryPage`·`BlockedBackSwipe`
- [x] `app_router.dart` 의 48곳을 도우미로
- [x] 못 박는 테스트, 막힌 화면 밀기 테스트(본 화면 + 실제 프로그램 고치기 화면)
- [x] `flutter analyze` 0, `flutter test` 전부
- [x] 시뮬레이터 흐름 — `flow_kit.dart` 의 `swipeBack`(iOS 는 끝을 민다)을 교육 기록 설정 흐름에 넣고, 뒤로 가기를 쓰는 흐름 둘 이상
- [x] 문서 — `app/CLAUDE.md`, 결정 기록 020 의 줄 닫기

## 정할 것 (사용자)

글을 고치는 화면 가운데 **나가기 전에 묻지 않는 곳**이 있다 — 완료 기록·기록 고치기, 예약 고치기, 고객·반려동물 고치기와 등록, 매장 정보, 메뉴·영업 시간·알림톡·서류·알림장 설정. 이 화면들은 지금도 뒤로 버튼 한 번에 적던 글이 사라진다. 밀어서 뒤로 가기가 생기면 같은 일이 손짓 하나로 일어난다. 이번 묶음은 화면을 바꾸지 않으므로 그대로 두고, 선택지로 묻는다.
