# 쉬는 아이 — 앱 Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** 앱의 화면과 오류 문구에서 "무지개다리"를 "쉬는 아이"로 바꾸고, 오래 오지 않아 저절로 쉬는 아이를 고객 탭에서 숨기고 상세에서 알리며, 사장이 그 기간을 예약 설정에서 켜고 끄고 바꿀 수 있게 한다.

**Architecture:** 판정은 서버가 한다(백엔드는 main `b2b88d46` 에 있다). 앱은 응답의 `resting`(직접이든 저절로든 참)·`passed_away`(직접)·`rest_after_months` 를 읽어 그리기만 한다. 고객 탭만 `hide_resting=true` 를 보내고, 예약 화면의 아이 고르기는 지금 그대로 부른다. 막는 것(예약·동의 줄·주기 줄·문진표 다시 받기)은 지금처럼 `passedAway` 로만 가른다.

**Tech Stack:** Flutter 3.41 · Riverpod · go_router. 명령은 `app/` 에서(`flutter analyze`, `flutter test`), 시뮬레이터 흐름은 `flutter drive`.

**Spec:** `docs/superpowers/specs/2026-12-09-resting-pet-design.md`(6·7절). 앱이 지킬 조건은 `_docs/decisions/021-resting-pet.md` 의 "앱이 지킬 것" 다섯.

## Global Constraints

- 모든 글(주석·문서·테스트 이름·커밋 메시지)은 한국어다. 커밋 끝에 `Co-Authored-By: Claude Fable 5.2 <noreply@anthropic.com>`. `git add` 는 경로를 적는다(`git add -A` 금지, 루트의 `.claude/` 는 건드리지 않는다). 푸시하지 않는다. 브랜치는 `feat/resting-pet-app`.
- `app/CLAUDE.md` 의 규칙을 지킨다: 기능 폴더는 `screens/state/api` 세 층, import 방향(`visit → customer` 만), 앱 문구는 해요체(`test/design/copy_tone_test.dart`), 서버 응답의 필드명을 변환하지 않는다, 코드 생성기 없음, 웹뷰 없음, `print` 없음.
- **서버의 이름을 따르는 식별자는 바꾸지 않는다**: `passedAway`·`passedAwayAt`·`includePassed`·`markPassedAway`·`unmarkPassedAway`(API·명령), 경로 `/passed-away`. 바꾸는 식별자는 화면 문구 상수 다섯뿐이다(Task 1).
- **`lib/l10n/app_strings.dart` 와 `lib/core/error/error_messages.dart` 에 "무지개다리"라는 글자가 남지 않는다.** 화면에 "AI"·"법적 효력"도 쓰지 않는다.
- 문구는 설계 7절 그대로다(Task 1 의 표). 표에 "내가 더함"으로 적은 둘은 설계에 없어 계획이 더한 것이다.
- **막는 것은 `passedAway`(직접 쉬게 둔 아이)뿐이다.** 저절로 쉬는 아이(`resting && !passedAway`)에게는 예약·동의 줄·주기 줄·문진표 다시 받기·[쉬는 아이로 두기]가 그대로 있다.
- **예약 화면의 아이 고르기(`register_visit_screen.dart`)는 `hide_resting` 을 보내지 않는다.** 고객 탭만 보낸다.
- 응답에 `resting` 이 없으면(예전 백엔드) `passed_away` 를 쓴다. 반려동물 상세의 `resting`·`rest_after_months` 는 응답의 **최상위**다(`pet` 안이 아니다). 목록의 아이와 형제 줄은 그 줄 안에 있다.
- 쓰기의 응답으로 그리지 않는다 — 쓰기 뒤에는 다시 읽은 상세로 그린다(쓰기의 응답은 `resting = passed_away` 라 틀릴 수 있다. 지금 `CustomerCommands._write` 가 `petDetailProvider` 를 무효화한다 — 그대로 둔다).
- 낙관적으로 그리지 않는다. 설정은 [저장] 없이 누르면 그 칸 하나를 보내고 다시 읽은 값으로 그린다(지금의 다시 올 때 줄들과 같다).
- 볼륨 삭제·`docker compose down -v`·DB 를 비우는 명령은 하지 않는다. 비밀값·`.env*`·토큰·전화번호를 출력하거나 문서에 남기지 않는다.

## Review Focus

1. **예전 백엔드의 응답** — `resting` 이 없으면 `passed_away` 로 그린다. 설정 응답에 `auto_rest` 가 없으면 설정의 두 줄이 아예 없다(죽지 않는다)(Task 1·3).
2. **예약의 길이 막히지 않는다** — 예약 화면의 목록 호출에 `hide_resting` 이 없다. 방문 폼의 아이 칩은 `passedAway` 로만 거른다. 저절로 쉬는 아이의 상세에 동의 줄·주기 줄이 있다(Task 1·2).
3. **[쉬는 아이 포함]을 켠 채 정렬·검색·쪽 넘기기** — 켜면 `include_passed=true` 이고 `hide_resting` 은 싣지 않는다. 끄면 `include_passed=false&hide_resting=true`. 다음 쪽 요청도 같은 조건이다(Task 1·2).
4. **설정을 바꾼 뒤** — `auto_rest`·`rest_after_months` 를 바꾸면 고객 목록과 반려동물 상세가 다시 읽힌다(성공하든 실패하든)(Task 3).
5. **저절로 쉬는 아이의 버튼** — 상세의 `···` 는 [쉬는 아이로 두기]다([되돌리기]가 아니다). 한 줄 안내는 `rest_after_months` 가 있을 때만 그린다(Task 2).

## Rulings (계획 때 정한 것)

- `CustomerApi.list` 는 `hideResting` 이 참일 때만 `hide_resting=true` 를 싣는다(거짓이면 키가 없다 — 예약 화면의 요청이 지금과 글자까지 같다).
- 설정의 개월 수 줄은 자동 전환이 켜져 있을 때만 보인다(꺼져 있으면 고를 것이 없다).
- "기본 간격보다 짧다"의 판정은 순수 함수 `restShorterThanCycle(months, weeks) => months * 30 <= weeks * 7` 이다(6개월·26주부터, 1개월·5주부터 — 결정 기록 021 의 한계 4 와 같은 경계). 알리기만 하고 막지 않는다.
- 시뮬레이터 흐름의 준비 스크립트는 저절로 쉬는 아이를 만들려고 **개발 DB 에서 그 아이 한 마리의 등록한 날(`pets.created_at`)을 과거로 돌린다**(`WHERE id = <그 아이>`). API 로는 등록한 날을 돌릴 수 없어서다. 백엔드의 흐름 스크립트는 DB 를 고치지 않지만, 앱의 준비 스크립트는 이미 `docker compose exec` 로 운영자 지정을 한다.

---

### Task 1: 모델·API·문구

**Files:**
- Modify: `app/lib/features/customer/api/customer_models.dart`(`PetSummary`·`Sibling`·`PetDetail`), `app/lib/features/customer/api/customer_api.dart`(`list`), `app/lib/features/customer/state/customer_list_controller.dart`(`CustomerListQuery`·`_fetch`)
- Modify: `app/lib/features/visit/api/revisit_models.dart`(`RevisitSettings`), `app/lib/features/visit/screens/register_visit_screen.dart`(쿼리 레코드에 `hideResting: false`)
- Modify: `app/lib/l10n/app_strings.dart`, `app/lib/core/error/error_messages.dart`, 상수를 쓰는 화면 셋(`family_card_view.dart`·`pet_detail_screen.dart`·`customer_list_tab.dart` — 이 과제에서는 **이름만** 따라 바꾼다)
- Modify(테스트 도우미): `app/test/support/customer_fixtures.dart`(`petSummaryJson`·`siblingJson`·`petDetailJson` 에 `resting`·`restAfterMonths` 인자 — null 이면 키를 싣지 않는다), `app/test/support/visit_fixtures.dart`(`revisitSettingsJson` 에 `autoRest`·`restMonths`)
- Test: `app/test/features/customer/api/customer_api_test.dart`, `app/test/features/customer/state/customer_list_controller_test.dart`, `app/test/features/visit/api/cycle_models_test.dart`, `app/test/core/error/error_messages_test.dart`, `app/test/design/copy_tone_test.dart`, 상수 이름을 쓰는 기존 테스트들

**Interfaces — Produces:**
- `PetSummary.resting: bool`(`json['resting'] as bool? ?? passedAway`), `Sibling.resting: bool`(같은 식).
- `PetDetail.resting: bool`(`json['resting'] as bool? ?? pet.passedAway`), `PetDetail.restAfterMonths: int?`(`json['rest_after_months'] as int?`), `PetDetail.restingByItself => resting && !pet.passedAway`.
- `RevisitSettings.autoRest: bool?`(`json['auto_rest'] as bool?` — 예전 응답이면 null), `RevisitSettings.restAfterMonths: int`(`json['rest_after_months'] as int? ?? 6`).
- `CustomerApi.list(..., bool hideResting = false)` — 참일 때만 쿼리에 `'hide_resting': true`. `CustomerListQuery` 에 `bool hideResting`.
- `AppStrings`(이름을 바꾸는 다섯과 새로 더하는 것):

| 상수 | 글 |
|---|---|
| `restingBadge`(← `passedAwayBadge`) | `쉬는 아이` |
| `markResting`(← `markPassedAway`) | `쉬는 아이로 두기` |
| `unmarkResting`(← `unmarkPassedAway`) | `쉬는 아이에서 되돌리기` |
| `markRestingConfirm`(← `markPassedAwayConfirm`) | `쉬는 아이로 둘까요? 목록에서 숨기고 예약과 연락을 멈춰요. 기록은 그대로 남아요.` |
| `includeResting`(← `includePassed`) | `쉬는 아이 포함` |
| `restingAutoLine(int months)` | `$months개월 동안 방문이 없어 쉬는 아이로 두었어요. 예약을 잡으면 돌아와요.` |
| `revisitAutoRestLabel` | `오래 오지 않은 아이는 쉬는 아이로` |
| `revisitAutoRestNote` | `쉬는 아이는 고객 목록과 다시 올 때가 된 아이에서 빠져요. 예약을 잡으면 돌아와요.` |
| `revisitRestMonthsLabel` | `마지막 방문 뒤` |
| `monthsUnit(int n)` | `$n개월` |
| `revisitRestMonthsNote(int months)`(내가 더함) | `$months개월 동안 방문도 예약도 없으면 쉬는 아이가 돼요` |
| `revisitRestShortNote(int weeks)`(내가 더함) | `기본 간격 $weeks주보다 짧아요. 다시 올 때가 되기 전에 쉬는 아이가 돼요.` |

- `error_messages.dart`: `PET_HAS_VISITS` → `방문 기록이 있는 아이는 지울 수 없어요. 쉬는 아이로 두면 목록에서 숨길 수 있어요.`, `PET_PASSED_AWAY` → `쉬는 아이예요. 되돌린 뒤에 할 수 있어요.`

- [ ] **Step 1: 실패하는 테스트를 쓴다**

```dart
// customer_api_test.dart
test('resting 을 읽는다 — 없으면 passed_away 를 쓴다', () {
  expect(PetSummary.fromJson(petSummaryJson(passedAway: false, resting: true)).resting, isTrue);
  expect(PetSummary.fromJson(petSummaryJson(passedAway: true)).resting, isTrue);     // 키 없음
  expect(PetSummary.fromJson(petSummaryJson(passedAway: false)).resting, isFalse);   // 키 없음
  expect(Sibling.fromJson(siblingJson(passedAway: false, resting: true)).resting, isTrue);
  final d = PetDetail.fromJson(petDetailJson(resting: true, restAfterMonths: 6));    // 최상위
  expect((d.resting, d.restAfterMonths, d.restingByItself), (true, 6, true));
  final old = PetDetail.fromJson(petDetailJson(pet: petJson(passedAwayAt: '2026-09-22T01:00:00Z')));
  expect((old.resting, old.restAfterMonths, old.restingByItself), (true, null, false));
});

test('hide_resting 은 참일 때만 싣는다', () async {
  // list(3, hideResting: true)  → 쿼리에 'hide_resting': true
  // list(3)                     → 쿼리에 'hide_resting' 키가 없다
});
```

`customer_list_controller_test.dart`: 조건에 `hideResting: true` 를 주면 첫 쪽과 **다음 쪽** 요청에 모두 `hide_resting=true` 가 실린다. `cycle_models_test.dart`: `revisitSettingsJson(autoRest: false, restMonths: 3)` → `(false, 3)`, 두 키가 없는 응답 → `(null, 6)`. `error_messages_test.dart`: 두 코드의 문구를 위 글과 `equals` 로(지금의 `contains('무지개다리')` 를 바꾼다). `copy_tone_test.dart` 에 한 건: `lib/l10n/app_strings.dart` 와 `lib/core/error/error_messages.dart` 의 글에 `무지개다리` 가 없다.

- [ ] **Step 2: 실패를 본다** — `flutter test test/features/customer/api/customer_api_test.dart test/core/error/error_messages_test.dart test/design/copy_tone_test.dart`
- [ ] **Step 3: 구현한다.** 상수 다섯의 이름을 바꾸면 쓰는 곳(화면 셋과 테스트)이 컴파일 오류로 드러난다 — 이름만 따라 바꾸고 **화면의 조건(`pet.passedAway` 등)은 이 과제에서 건드리지 않는다**. `register_visit_screen.dart` 의 쿼리 레코드에는 `hideResting: false`, `customer_list_tab.dart` 에도 일단 `hideResting: false`(Task 2 가 바꾼다).
- [ ] **Step 4: 통과를 본다** — `flutter analyze`(경고 0), `flutter test`(전체).
- [ ] **Step 5: 커밋** — `feat(app): 쉬는 아이 — 응답의 resting·rest_after_months, 목록의 hide_resting, 문구를 '쉬는 아이'로`

### Task 2: 고객 탭·가족 카드·반려동물 상세

**Files:**
- Modify: `app/lib/features/customer/screens/customer_list_tab.dart`, `app/lib/features/customer/screens/family_card_view.dart`, `app/lib/features/customer/screens/pet_detail_screen.dart`
- Test: `app/test/features/customer/screens/customer_list_tab_test.dart`, `app/test/features/customer/screens/pet_detail_screen_test.dart`, `app/test/features/visit/screens/register_visit_screen_test.dart`

**Interfaces — Consumes:** Task 1 의 `resting`·`restAfterMonths`·`restingByItself`·`hideResting`·문구 상수.

- [ ] **Step 1: 실패하는 테스트를 쓴다**

```dart
// customer_list_tab_test.dart — 지금의 '정렬과 … 포함을 바꾸면' 테스트를 고친다
expect(_listQueries(setup), [
  {'sort': 'recent', 'include_passed': false, 'hide_resting': true},
  {'sort': 'name', 'include_passed': false, 'hide_resting': true},
  {'sort': 'name', 'include_passed': true},                    // [쉬는 아이 포함]을 켜면 hide_resting 이 없다
]);

testWidgets('저절로 쉬는 아이에게도 쉬는 아이 칩이 보인다', ...);   // petSummaryJson(passedAway: false, resting: true) → find.text(AppStrings.restingBadge)
```

```dart
// pet_detail_screen_test.dart
testWidgets('저절로 쉬는 아이 — 칩과 한 줄이 보이고, 버튼은 [쉬는 아이로 두기]다', (tester) async {
  // GET 상세: petDetailJson(resting: true, restAfterMonths: 6) (passed_away_at 은 null)
  expect(find.text(AppStrings.restingBadge), findsOneWidget);
  expect(find.text(AppStrings.restingAutoLine(6)), findsOneWidget);
  // ··· 를 열면 markResting 이 있고 unmarkResting 은 없다
  // 동의 줄(GroomingConsentRow)이 있다 — 막는 것은 직접 쉬게 둔 아이뿐
});
testWidgets('직접 쉬게 둔 아이 — 칩은 있고 한 줄은 없다, 버튼은 [쉬는 아이에서 되돌리기]다', ...);
testWidgets('rest_after_months 가 없으면 한 줄을 그리지 않는다', ...);          // resting: true, restAfterMonths: null
testWidgets('형제 줄 — 저절로 쉬는 형제에게도 칩이 보인다', ...);                // siblingJson(passedAway: false, resting: true)
testWidgets('쉬는 아이로 두면 다시 읽은 상세로 그린다', ...);
// POST 의 응답은 resting: false 인 상세, 그 뒤 GET 은 resting: true·passed_away_at 있음 → 칩이 보인다(쓰기 응답으로 그리지 않는다)
```

`register_visit_screen_test.dart`: ① 화면의 목록 요청 쿼리에 `hide_resting` 키가 **없다**(지금 요청과 같다). 방문 폼에서 `resting: true`·`passed_away: false` 인 아이의 칩은 **있다**(고객 상세의 `pets` 는 `passed_away_at` 만 본다 — 지금 그대로임을 단언).

- [ ] **Step 2: 실패를 본다.**
- [ ] **Step 3: 구현한다.**
  - 고객 탭: 상태 `_includePassed` 는 그대로 두고 조건을 `(…, includePassed: _includePassed, hideResting: !_includePassed)` 로.
  - 가족 카드의 칩: `pet.resting`.
  - 상세: 이름 줄의 칩은 `detail.resting`. 그 `Wrap` 바로 아래에 `detail.restingByItself && detail.restAfterMonths != null` 이면 `Text(AppStrings.restingAutoLine(detail.restAfterMonths!), style: AppTypography.caption)` 한 줄(위 간격 `AppSpacing.xs`). 형제 줄의 칩은 `s.resting`. `···` 의 라벨과 `_togglePassedAway`·동의 줄·주기 줄·`_OwnerTab(passedAway:)` 은 **`pet.passedAway` 그대로** 둔다.
- [ ] **Step 4: 통과를 본다** — `flutter analyze`, `flutter test`.
- [ ] **Step 5: 커밋** — `feat(app): 쉬는 아이 — 고객 탭은 쉬는 아이를 숨기고, 상세는 저절로 쉬는 까닭을 한 줄로 알린다`

### Task 3: 예약 설정의 두 줄

**Files:**
- Modify: `app/lib/features/visit/state/revisit_rules.dart`, `app/lib/features/visit/screens/settings/revisit_settings_section.dart`, `app/lib/features/visit/state/visit_commands.dart`(`updateRevisitSettings`)
- Test: `app/test/features/visit/state/revisit_rules_test.dart`(없으면 그 함수를 덮는 기존 규칙 테스트 파일에), `app/test/features/visit/screens/settings/revisit_settings_section_test.dart`, `app/test/features/visit/state/visit_commands_test.dart`

**Interfaces — Consumes:** Task 1 의 `RevisitSettings.autoRest`·`restAfterMonths`, 문구 상수.

**Interfaces — Produces:** `bool restShorterThanCycle(int months, int weeks) => months * 30 <= weeks * 7`(`revisit_rules.dart`).

- [ ] **Step 1: 실패하는 테스트를 쓴다**

```dart
test('쉬는 기간이 기본 간격보다 길지 않으면 짧다고 본다', () {
  expect(restShorterThanCycle(6, 26), isTrue);
  expect(restShorterThanCycle(6, 25), isFalse);
  expect(restShorterThanCycle(1, 5), isTrue);
  expect(restShorterThanCycle(1, 4), isFalse);
  expect(restShorterThanCycle(12, 52), isTrue);
});
```

`revisit_settings_section_test.dart`:
- 켜져 있으면 스위치(`semanticLabel: revisitAutoRestLabel`)가 켜져 있고 아래에 `revisitAutoRestNote`, `마지막 방문 뒤` 줄에 `6개월`, 그 아래 `revisitRestMonthsNote(6)`.
- 스위치를 누르면 `PUT …/revisit-settings` 의 본문이 `{'auto_rest': false}` **하나**다. 다시 읽은 값이 꺼짐이면 개월 수 줄이 없다.
- 개월 수 줄을 눌러 시트에서 3 으로 저장하면 본문이 `{'rest_after_months': 3}` 하나다. 시트의 `[−]` 는 1 에서, `[+]` 는 12 에서 막힌다.
- `revisitSettingsJson(defaultWeeks: 26, restMonths: 6)` 이면 줄 아래 글이 `revisitRestShortNote(26)` 이다. 시트 안에서도 값을 바꾸는 대로 짧으면 그 글, 아니면 `revisitRestMonthsNote(값)`.
- 응답에 `auto_rest` 가 없으면(예전 백엔드) 두 줄이 모두 없고 다른 여섯 줄은 그대로다.
- 보내는 중에는 스위치가 눌리지 않는다(지금의 `count_unsent_reports` 스위치와 같은 방식).

`visit_commands_test.dart`: `updateRevisitSettings` 가 성공해도 실패해도 `customerListControllerProvider`·`petDetailProvider` 를 무효화한다(지금 넷에 더해).

- [ ] **Step 2: 실패를 본다.**
- [ ] **Step 3: 구현한다.** 두 줄은 구역의 **끝**(손질로 보는 날 수 줄 아래)에 둔다. 스위치 줄은 지금의 `count_unsent_reports` 줄과 같은 모양(이름 + 아래 한 줄 + `AppSwitch`). 개월 수 줄은 `_Row` 와 `pickRevisitNumber(min: 1, max: 12, unit: AppStrings.monthsUnit, note: …)` — `note` 는 `restShorterThanCycle(값, s.defaultCycleWeeks)` 로 두 글 가운데 하나를 고르는 함수. `s.autoRest == null` 이면 두 줄을 그리지 않고, `false` 면 스위치 줄만 그린다.
- [ ] **Step 4: 통과를 본다** — `flutter analyze`, `flutter test`.
- [ ] **Step 5: 커밋** — `feat(app): 쉬는 아이 — 예약 설정에서 자동 전환을 켜고 끄고 개월 수를 바꾼다`

### Task 4: 시뮬레이터 흐름·문서·전체 확인

**Files:**
- Create: `app/tool/prepare_resting_flow.sh`, `app/integration_test/resting_flow_test.dart`
- Modify: `app/CLAUDE.md`(한 대목), `_docs/decisions/021-resting-pet.md`(앱에서 정한 것 몇 줄)

- [ ] **Step 1: 준비 스크립트**(`prepare_revisit_flow.sh` 의 틀을 따른다 — 매장·사장, 토큰은 찍지 않는다). 가족 셋:
  - 콩이 — 215일 전 완료 방문 한 번, **등록한 날을 8개월 전으로 돌린다**: `docker compose exec -T pgvector psql -U chagoc -d chagocnote -c "UPDATE pets SET created_at = now() - interval '8 months' WHERE id = $kong"`(그 아이 한 마리만). → 저절로 쉬는 아이.
  - 두부 — 10일 전 완료 방문. → 쉬지 않는다.
  - 보리 — 215일 전 완료 방문, 등록한 날은 그대로. → 갓 등록한 아이라 쉬지 않는다.
  - 서버의 판단을 먼저 확인한다: `GET …/customers?hide_resting=true` 의 `pet_count` 가 2, `GET …/pets/$kong` 의 `resting` 이 참이고 `rest_after_months` 가 6. 다르면 스크립트가 멈춘다.
  - 마지막 줄에 `--dart-define=OWNER=… --dart-define=KONG=… --dart-define=DUBU=…`.
- [ ] **Step 2: 흐름**(`revisit_flow_test.dart` 의 틀, 도구는 `flow_kit.dart`) — 다섯 단계, 단계마다 화면을 찍는다:
  - **Z1** 고객 탭에 두부·보리만 있고 콩이는 없다. [쉬는 아이 포함]을 켜면 콩이가 `쉬는 아이` 칩과 함께 나온다. 끈다.
  - **Z2** 켠 채로 콩이의 상세 — 칩, `6개월 동안 방문이 없어 쉬는 아이로 두었어요. 예약을 잡으면 돌아와요.`, `···` 에 [쉬는 아이로 두기]가 있고 [쉬는 아이에서 되돌리기]는 없다.
  - **Z3** 설정 → 예약 설정: 스위치를 끄면 고객 탭(포함 끔)에 콩이가 칩 없이 나온다. 다시 켜고 `마지막 방문 뒤` 를 12개월로 바꾸면 콩이가 여전히 나온다(7개월 전 방문). 6개월로 되돌리면 빠진다.
  - **Z4** 두부의 상세 `···` → [쉬는 아이로 두기] → 확인 글 → 칩이 보이고 고객 탭에서 빠진다 → 포함을 켜고 들어가 [쉬는 아이에서 되돌리기] → 포함을 꺼도 나온다.
  - **Z5** `+` 로 예약 등록을 열면 아이 고르기에 콩이가 **있다**. 콩이에게 내일 예약을 저장한다(보낼 것 시트는 닫는다 — `closeBundle`) → 고객 탭(포함 끔)에 콩이가 칩 없이 돌아온다.
- [ ] **Step 3: 흐름을 돌린다.** `infra/` 에서 `docker compose up -d` 와 `bash ../app/tool/prepare_resting_flow.sh`, `app/` 에서 `flutter drive --driver=test_driver/integration_test.dart --target=integration_test/resting_flow_test.dart -d <기기> --dart-define=APP_ENV=dev --dart-define=API_BASE_URL=http://127.0.0.1:8080 <준비의 --dart-define 들>` — iOS 시뮬레이터와 Android 에뮬레이터(`adb reverse tcp:8080 tcp:8080`·`tcp:9010`)에서 한 번씩, 준비는 실행마다 새로. 기대: 두 기기 모두 5/5. 기기가 없으면 멈추고 알린다(추측으로 통과라 적지 않는다).
- [ ] **Step 4: 문서.** `app/CLAUDE.md` 의 "꼭 지킬 것"에 한 대목: 쉬는 아이(판정은 서버, `resting`·`passedAway` 의 뜻, 막는 것은 `passedAway` 뿐, 고객 탭만 `hide_resting`, 상세의 `resting` 은 최상위, 쓰기 뒤에는 다시 읽은 값으로, 설정 두 줄과 `restShorterThanCycle`, 화면 문구에 "무지개다리"를 쓰지 않는다). 그 문서의 다른 대목에 있는 "무지개다리 아이"는 "직접 쉬게 둔 아이"로 고친다(뜻은 그대로). 결정 기록 021 에 "앱에서 정한 것": Rulings 넷.
- [ ] **Step 5: 전체 확인과 커밋** — `flutter analyze`(경고 0), `flutter test`(전체 통과 — 골든이 바뀌었으면 왜 바뀌었는지 보고 의도한 것만 `--update-goldens`). 커밋 `test(app): 쉬는 아이 흐름(iOS·Android 5/5), 문서`
