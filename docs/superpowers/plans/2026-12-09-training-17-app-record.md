# ⑰-3a 교육 기록 — 앱의 기록 화면 Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** 매장 앱의 기록 화면에서 교육 부분(프로그램 잇기·오늘의 목표·한 것·상황별 긴장 정도·그날 전체 긴장 정도·멈춤·교육 메모·다음에 할 것·집에서 해 볼 것)과 매장이 더한 칸을 적고, 메뉴에 `교육 메뉴` 표시를 하고, 방문 상세에서 적은 것을 본다.

**Architecture:** 백엔드는 main 에 있다(⑰-1 `54bb87d2`). 앱은 기록 화면이 지금 읽는 것(방문 상세·메뉴) 곁에서 **양식**(`GET …/training-form`)과 **초안**(`GET …/visits/{id}/training-draft`)을 기다리지 않고 따로 읽는다. 교육 부분의 값은 순수한 값 객체 `TrainingEdit` 와 글 칸의 컨트롤러로 들고, 저장은 지금의 기록 전체 교체(`PUT …/record`)에 `training`·`field_values` 를 싣는다. **읽지 못한 것은 보내지 않는다** — 키를 빼면 서버가 지금 값을 둔다. 화면은 새 파일 셋(교육 부분·여섯 칸 고르기·매장 칸 입력)으로 나누고 `record_screen.dart` 는 끼우기만 한다.

**Tech Stack:** Flutter 3.41 · Riverpod · go_router. 명령은 `app/` 에서(`flutter analyze`, `flutter test`), 시뮬레이터 흐름은 `flutter drive`.

**Spec:** `docs/superpowers/specs/2026-12-08-training-record-design.md`(3·5·6·7절, 10절의 기록 저장). 결정 기록 `_docs/decisions/020-training-record.md`("다음 계획에 넘기는 조건"). ⑰-3 앱은 셋으로 나눈다 — **3a 기록 화면(이 계획)**, 3b 프로그램 화면·반려동물 상세의 줄·기록 찾기의 새 글 종류, 3c 설정(목록·기본 칸·매장 칸·알림장 줄)과 알림장 미리 보기.

## Global Constraints

- 모든 글(주석·문서·테스트 이름·커밋 메시지)은 한국어다. 커밋 끝에 `Co-Authored-By: <실제로 쓴 모델> <noreply@anthropic.com>`. `git add` 는 경로를 적는다(`git add -A` 금지, 루트의 `.claude/` 는 건드리지 않는다). 푸시하지 않는다. 브랜치는 `feat/training-17-app-record`.
- `app/CLAUDE.md` 의 규칙을 지킨다: 기능 폴더는 `screens/state/api` 세 층, import 방향(`visit → customer` 만 — 새 파일은 모두 `lib/features/visit/` 안), 앱 문구는 해요체이고 `AppStrings` 에 둔다(`test/design/copy_tone_test.dart`), 서버 응답의 필드명을 변환하지 않는다, 모델은 `fromJson` 을 직접 쓴다(코드 생성기 없음), 웹뷰 없음, `print`·`debugPrint` 없음, 플러그인은 `core/proxy` 의 프로바이더로만.
- **백엔드가 주는 모양은 바꾸지 않는다**(백엔드·웹 코드를 고치지 않는다). 읽는 것: `backend/apps/visit/adapter/inbound/api/schemas/` 의 `record_view_schema.py`(기록 응답의 `training`·`field_values`), `get_training_form_schema.py`, `get_training_draft_schema.py`, `put_visit_record_schema.py`(요청), `add_training_option_schema.py`, `list_menus_schema.py`·`create_menu_schema.py`·`update_menu_schema.py`(`is_training`).
- **기록 저장의 키 규칙**(결정 기록 020): `training` 키가 없으면 서버가 지금 값을 두고 `null` 이면 지운다. `field_values` 도 같다(없으면 둠, `[]` 면 비움). **모르면 보내지 않는다.**
- **교육을 쓰지 않는 기록의 요청은 지금과 글자까지 같다**: 교육 부분이 닫혀 있고 저장된 교육 부분도 없으면 `training` 키가 없다. 매장 칸이 하나도 없고 저장된 값도 없으면 `field_values` 키가 없다. 지금 있는 테스트의 단언을 바꾸지 않는다.
- **기록 화면은 양식·초안을 기다리지 않는다.** 방문 상세와 메뉴가 오면 지금처럼 폼을 그린다. 양식·초안이 늦거나 실패해도 미용 부분은 적고 저장할 수 있다.
- 한도(서버와 같다): 오늘의 목표 300자·한 줄, 교육 메모 1000자, 다음에 할 것 300자·한 줄, 집에서 해 볼 것 500자, 한 것 20개, 상황별 긴장 정도 20줄, 항목 이름 30자, 매장 칸의 글 200자·한 줄, 수 0~99999·소수 한 자리. 긴장 정도는 0~5 의 정수이고 **0 과 비움은 다르다**.
- **톤**: 긴장 정도에 색·그림·이모지·막대를 쓰지 않는다 — 잉크색 선택 칩뿐이다. "좋아졌다/나빠졌다"를 판정하는 글, "AI"라는 말을 쓰지 않는다. 단계의 이름·뜻은 서버가 준 것(`levels`)을 그대로 보인다(앱에 글자를 박지 않는다).
- 보호자만의 방문(아이가 없는 방문)에는 교육 부분도 `교육 기록 더하기` 줄도 없다.
- **교육 글·프로그램 글·매장 칸의 값을 로그·오류 문구·테스트 출력·스크린샷 설명에 남기지 않는다.** 시뮬레이터 흐름은 글이 같은지·들었는지만 본다.
- 골든은 의도해서 바꿀 때만 갱신한다 — 이 계획이 바꾸는 골든은 `test/features/visit/screens/goldens/record_screen.png`(닫힌 한 줄이 생긴다) 하나이고, 새 골든은 `record_screen_training.png` 하나다. 다른 골든이 바뀌면 멈추고 알린다.
- 포매터를 파일 전체에 돌리지 않는다(무관한 줄이 바뀐다). `flutter analyze` 경고 0, `flutter test` 전체 통과(시작할 때의 수는 진행 기록에 적는다).
- 볼륨 삭제·`docker compose down -v`·DB 를 비우는 명령은 하지 않는다. 비밀값·`.env*`·토큰·전화번호를 출력하거나 문서에 남기지 않는다.

## Review Focus

1. **읽지 못한 채 저장** — 양식이 아직 오지 않았거나 실패했을 때 [저장]하면 `training`·`field_values` 키가 없다(저장돼 있던 교육 부분과 칸 값이 지워지지 않는다). 초안을 읽지 못하면 교육 부분이 열리지 않는다(Task 1·3).
2. **교육을 쓰지 않는 매장** — 폼이 양식을 기다리지 않고, 요청 본문이 지금과 같다. 지금 있는 기록 화면 테스트가 고치지 않고 통과한다(Task 1·3).
3. **끄거나 지운 것을 가진 지난 기록** — 끈 칸의 값, 끈·지운 항목, 지운 매장 칸의 값이 든 기록을 열어 다른 칸만 고쳐 저장해도 그 값이 그대로 실린다(Task 1·3).
4. **버전 충돌과 사라진 프로그램** — 409 뒤 다시 보낼 때 교육 부분의 고친 값이 그대로 실린다. 422 `TRAINING_REF_INVALID` 는 문구로 알리고 적던 것은 남는다(Task 3).
5. **작은 화면·긴 이름** — 폭 320 에서 여섯 칸 고르기와 30자 항목 칩·30자 칸 이름이 넘치지 않는다(Task 2).

## Rulings (계획 때 정한 것)

1. ⑰-3 앱을 셋으로 나눈다(3a 기록 화면 / 3b 프로그램·검색 / 3c 설정·알림장 미리 보기). 3a 만으로 교육 기록을 적을 수 있다 — 프로그램은 아직 앱에서 만들 수 없고, 이미 있는 프로그램에는 이어진다.
2. **읽지 못한 것은 보내지 않는다.** 양식을 읽지 못했으면 `training`·`field_values` 키를 싣지 않는다.
3. 메뉴의 `교육 메뉴` 표시로 저절로 여는 것은 **기록이 비어 있을 때만**이다(`isBlankRecord`). 한 번 빼고 저장한 기록을 다시 열 때 또 열리지 않게.
4. 그날 전체 긴장 정도는 **손대기 전에는 상황 가운데 가장 큰 수를 따라가고, 손댄 뒤(비운 것도 손댄 것이다)에는 그대로**다. 저장된 교육 부분을 열면 손댄 것으로 본다.
5. 긴장 정도의 뜻은 칸 아래 한 줄(늘 보인다)과 길게 누르면 뜨는 시트다. 설계의 "처음 한 번"을 기기에 저장하지 않는다.
6. 체크 칸은 켬 = `checked: true`, 끔 = 값 없음이다(`false` 를 보내지 않는다).
7. 프로그램 줄은 고를 프로그램이 있거나 이미 이어져 있을 때만 보인다(만들기는 3b).
8. 지운 매장 칸의 값은 기록 화면에 칸을 그리지 않고 **저장된 그대로 다시 싣는다**. 방문 상세에는 보인다.
9. 방문 상세의 교육 줄은 내부 칸(교육 메모·다음에 할 것)까지 보인다(매장 화면이다). 칸 이름은 양식의 이름이고, 양식을 읽지 못했으면 기본 이름이다.
10. `isBlankRecord` 는 교육 부분이나 매장 칸의 값이 있으면 거짓이다(방문 상세가 [기록 적기]가 아니라 기록을 보인다).

---

### Task 1: 모델·API·규칙

**Files:**
- Modify: `app/lib/features/visit/api/visit_models.dart`(`Menu.isTraining`), `app/lib/features/visit/api/record_models.dart`, `app/lib/features/visit/api/visit_api.dart`, `app/lib/features/visit/state/visit_providers.dart`, `app/lib/features/visit/state/visit_commands.dart`, `app/lib/features/visit/state/record_rules.dart`, `app/lib/l10n/app_strings.dart`, `app/lib/core/error/error_messages.dart`
- Create: `app/lib/features/visit/api/training_models.dart`, `app/lib/features/visit/state/training_rules.dart`
- Test: `app/test/features/visit/api/training_models_test.dart`(새로), `app/test/features/visit/state/training_rules_test.dart`(새로), `app/test/features/visit/state/record_rules_test.dart`·`photo_edits_test.dart`·`wrap_up_rules_test.dart`(있는 파일에 더한다 — 이름이 다르면 그 규칙을 보는 파일에), `app/test/support/visit_fixtures.dart`, `app/test/support/visit_test_backend.dart`

**Interfaces:**
- Produces(`api/record_models.dart`):
  - `class TrainingOptionRef { int id; String label; }`, `class TrainingReaction { int optionId; String label; int level; }`
  - `class RecordTraining { int? programId; String? programTitle; int? sessionNo; String? goal; List<TrainingOptionRef> activities; List<TrainingReaction> reactions; int? tension; bool stopped; String? note; String? nextPlan; String? homework; }` + `fromJson`
  - `enum FieldKind { text, number, check }`(`static FieldKind? tryCode(String)`), `enum FieldSection { grooming, training }`(`tryCode`)
  - `class RecordFieldValue { int fieldId; FieldSection section; String label; FieldKind kind; String? unit; String? text; double? number; bool? checked; static RecordFieldValue? tryParse(Object?) }` — 모르는 `kind`·`section`·깨진 모양은 null(버린다)
  - `VisitRecord.training`(`RecordTraining?`)·`VisitRecord.fieldValues`(`List<RecordFieldValue>`) — 응답에 키가 없으면(예전 백엔드) `null`·빈 목록
  - `class TrainingInput { int? programId; String? goal; String? note; String? nextPlan; String? homework; List<int> activityIds; List<({int optionId, int level})> reactions; int? tension; bool stopped; Map<String, dynamic> toJson() }`
  - `class FieldValueInput { int fieldId; String? text; double? number; bool? checked; toJson() }` — `field_id` 와 채운 칸 하나만 싣는다
  - `class TrainingPatch { const TrainingPatch.set(TrainingInput value); const TrainingPatch.remove(); final TrainingInput? value; }`
  - `RecordInput` 에 선택 인자 `TrainingPatch? training`·`List<FieldValueInput>? fieldValues`. **`null` 이면 `toJson` 이 그 키를 싣지 않는다.** `TrainingPatch.remove()` 는 `'training': null` 을 싣는다.
- Produces(`api/training_models.dart`):
  - `class TrainingLevel { int value; String name; String text; }`
  - `class TrainingFieldSetting { String code; String label; bool hidden; bool reportVisible; }`
  - `enum TrainingList { activity, situation }`(서버 글자는 `name`)
  - `class TrainingOption { int id; String? code; String label; int position; bool hidden; }`
  - `class RecordField { int id; String label; FieldKind kind; String? unit; bool reportVisible; int position; static RecordField? tryParse(Object?) }`
  - `class TrainingForm { List<TrainingLevel> levels; Map<String, TrainingFieldSetting> fields; List<TrainingOption> activities; List<TrainingOption> situations; List<RecordField> groomingFields; List<RecordField> trainingFields; String labelOf(String code, String fallback); bool isHidden(String code); String? levelName(int value); }` + `fromJson`
  - `class DraftProgram { int id; String title; int nextSessionNo; }`, `class TrainingDraft { List<DraftProgram> programs; int? programId; String? goal; List<int> activityIds; List<int> situationIds; }` + `fromJson`
  - 기본 칸 코드 상수: `const fieldProgram = 'program'`, `fieldGoal`, `fieldActivities`, `fieldReactions`, `fieldTension`, `fieldStopped`, `fieldNote`, `fieldNextPlan = 'next_plan'`, `fieldHomework`
- Produces(`api/visit_api.dart`): `Future<TrainingForm> trainingForm(int shopId)`, `Future<TrainingDraft> trainingDraft(int shopId, int visitId)`, `Future<TrainingOption> addTrainingOption(int shopId, {required TrainingList list, required String label})`(본문 `{list, label}`), `createMenu(…, bool isTraining = false)`(늘 싣는다), `updateMenu(…, bool? isTraining)`(null 이면 키를 싣지 않는다 — 서버가 지금 값을 둔다)
- Produces(`state/visit_providers.dart`): `trainingFormProvider`(`FutureProvider.autoDispose.family<TrainingForm, int>` — `runShopScoped`), `trainingDraftProvider`(`…family<TrainingDraft, VisitKey>` — `visitDetailProvider` 와 같은 키 형)
- Produces(`state/visit_commands.dart`): `Future<TrainingOption> addTrainingOption(int shopId, {required TrainingList list, required String label})` — 성공하든 실패하든 `trainingFormProvider(shopId)` 를 무효화한다. `createMenu`·`updateMenu` 는 `isTraining` 을 그대로 넘긴다.
- Produces(`state/training_rules.dart` — 순수 함수와 값 객체):
  - `class TrainingEdit { int? programId; List<int> activityIds; List<({int optionId, int? level})> reactions; int? tension; bool tensionTouched; bool stopped; }` 와 바꾸기: `withProgram(int?)`, `toggleActivity(int)`, `toggleSituation(int)`(없으면 수 없는 줄을 끝에 더하고 있으면 뺀다), `withLevel(int optionId, int level)`(같은 수를 다시 누르면 수를 비운다 — 줄은 남는다), `withTension(int level)`(같은 수를 다시 누르면 비운다, 어느 쪽이든 `tensionTouched = true`), `withStopped(bool)`, `int? get shownTension`(손댔으면 `tension`, 아니면 상황 가운데 가장 큰 수 — 수가 없으면 null)
  - `TrainingEdit editOfSaved(RecordTraining saved)`(`tensionTouched: true`), `TrainingEdit editOfDraft(TrainingDraft draft)`(`programId: draft.programId`, 나머지는 비움)
  - `typedef TrainingTexts = ({String goal, String note, String nextPlan, String homework})`
  - `TrainingInput trainingInputOf(TrainingEdit edit, TrainingTexts texts)` — 글은 `noteOrNull`, 수를 고르지 않은 상황 줄은 뺀다, `tension` 은 `shownTension`
  - `bool hasTrainingContent(TrainingEdit edit, TrainingTexts texts)` — 고른 것·수·멈춤·글 가운데 하나라도 있으면 참(프로그램 잇기만은 내용이 아니다)
  - `List<TrainingOption> shownOptions(List<TrainingOption> all, {required List<int> recent, required Set<int> selected, required Map<int, String> savedLabels})` — 끈 항목은 고른 것만 남긴다. 양식에 없는데 고른 항목(지운 것)은 `savedLabels` 의 이름으로 끝에 더한다. 순서는 `recent` 에 든 것이 그 순서로 앞, 나머지는 `position`·`id` 순.
  - `bool opensByMenu(VisitDetail detail, List<Menu> menus)` — 아이가 있고, `isBlankRecord(detail.record)` 이고, 예약한 메뉴 가운데 `isTraining` 인 것이 있다
  - `String? draftProgramLine(TrainingDraft? draft)` — `programId` 가 가리키는 프로그램의 `'{title} {n}회차'`, 없으면 null
  - `double? parseFieldNumber(String text)`(0~99999, 소수 한 자리까지, 아니면 null), `String fieldNumberText(double value)`(정수면 소수 없이)
  - `typedef FieldEdits = ({Map<int, String> texts, Set<int> checked})`(글·수 칸은 적은 글자, 체크 칸은 켠 칸의 ID)
  - `FieldEdits fieldEditsOf(VisitRecord? record)` — 저장된 값으로 채운 처음 값
  - `Set<int> badNumberFields(TrainingForm form, FieldEdits edits, {required bool trainingOpen})` — 수 칸인데 읽을 수 없는 글자가 든 칸
  - `List<FieldValueInput>? fieldValueInputs({required TrainingForm? form, required VisitRecord? record, required FieldEdits edits, required bool trainingOpen})` — `form == null` 이면 null. 양식의 칸이 하나도 없고 저장된 값도 없으면 null. 아니면: 미용 부분의 칸(교육 부분의 칸은 `trainingOpen` 일 때만)의 채운 값 + 양식에 없는 칸(지운 칸)의 저장된 값 그대로(교육 부분의 것은 `trainingOpen` 일 때만).
- Changes(`state/record_rules.dart`): `isBlankRecord` 는 `r.training != null` 이거나 `r.fieldValues.isNotEmpty` 면 거짓.
- `AppStrings` 에 이 계획의 문구(Task 2 의 표)를 더하고, `error_messages.dart` 에 `'TRAINING_REF_INVALID': '고른 프로그램이나 항목이 바뀌었어요. 기록을 다시 열어 주세요.'`.
- 테스트 도우미(`test/support/visit_fixtures.dart`): `recordJson` 에 선택 인자 `training`·`fieldValues` — **줄 때만 키를 싣는다**(지금 호출의 모양이 그대로다). `trainingJson({…})`, `fieldValueJson({…})`, `trainingFormJson({…})`(기본: 단계 여섯, 기본 칸 아홉이 켜져 있고, 한 것 `매트(1)·욕조(2)·놀이(3)`, 상황 `목욕(11)·드라이(12)·발톱(13)`, 매장 칸 없음), `trainingDraftJson({…})`(기본: 전부 비어 있다), `menuJson(…, isTraining: false)`(늘 `is_training` 을 싣는다). `VisitTestBackend` 의 기본 응답: `GET /v1/shops/3/training-form` → `trainingFormJson()`, 경로 `^/v1/shops/3/visits/\d+/training-draft$` 의 GET → `trainingDraftJson()`(알림톡 내역과 같은 방식의 폴백).

- [ ] **Step 1: 실패하는 테스트를 쓴다**

`training_models_test.dart`:
```dart
test('양식을 읽는다 — 단계·칸 설정·두 목록·두 부분의 매장 칸', () { /* levels.length == 6, levelName(4) == '심함', labelOf('goal', 'x') == '오늘의 목표', isHidden('note') == false, activities.first.label == '매트', groomingFields.isEmpty */ });
test('모르는 종류의 매장 칸은 버리고 나머지는 읽는다', () { /* kind: 'choice' 한 줄 + text 한 줄 → 한 줄 */ });
test('초안을 읽는다', () { /* programs[0].nextSessionNo == 5, programId == 31, goal, activityIds == [1], situationIds == [11] */ });
test('기록에 교육 부분과 매장 칸의 값이 있으면 읽는다', () { /* training.sessionNo == 4, reactions[0].level == 3, tension == 0 은 0 이다(null 이 아니다), fieldValues[0].number == 10.0 */ });
test('키가 없는 예전 응답은 교육 부분이 없고 칸 값이 비어 있다', () { /* recordJson() → training == null, fieldValues.isEmpty */ });
test('모르는 종류의 칸 값은 버린다', () {});
test('기록 요청은 training·field_values 를 주지 않으면 키가 없다', () { /* RecordInput(...).toJson().containsKey('training') == false, 'field_values' 도 */ });
test('교육 부분을 빼면 training 이 null 로 실린다', () { /* TrainingPatch.remove() → json.containsKey('training') && json['training'] == null */ });
test('교육 부분을 실으면 아홉 칸이 서버의 이름으로 실린다', () { /* program_id·goal·note·next_plan·homework·activity_ids·reactions[{option_id, level}]·tension·stopped */ });
test('칸 값은 채운 칸 하나만 싣는다', () { /* {field_id: 7, number: 10.5} — text·checked 키 없음 */ });
test('메뉴의 교육 표시를 읽고, 없으면 거짓이다', () {});
```

`training_rules_test.dart`:
```dart
test('그날 전체는 손대기 전에 상황 가운데 가장 큰 수를 따라간다', () { /* 목욕 3, 드라이 4 → shownTension == 4; 수가 없으면 null */ });
test('그날 전체를 고르면 상황이 바뀌어도 그대로다', () { /* withTension(2) 뒤 withLevel(11, 5) → 2 */ });
test('고른 수를 다시 누르면 비우고, 비운 것도 손댄 것이다', () { /* withTension(2).withTension(2) → tension null, shownTension null(상황 5 가 있어도) */ });
test('0 을 고르면 0 이다', () { /* withTension(0).shownTension == 0 */ });
test('상황을 누르면 수 없는 줄이 생기고 다시 누르면 줄이 사라진다', () {});
test('상황의 같은 수를 다시 누르면 수만 비고 줄은 남는다', () {});
test('저장된 교육 부분을 열면 손댄 것으로 본다', () { /* editOfSaved(tension: null, reactions: [3]) → shownTension == null */ });
test('초안으로 열면 프로그램만 이어져 있고 고른 것은 없다', () {});
test('보낼 값 — 빈 글은 null, 수 없는 상황 줄은 빠진다', () {});
test('프로그램만 이은 것은 내용이 아니다', () { /* hasTrainingContent == false; 한 것 하나면 true; 글 하나면 true */ });
test('보일 항목 — 지난 회차에 고른 것이 앞에 온다', () { /* recent [3,1] → 놀이, 매트, 욕조 */ });
test('보일 항목 — 끈 항목은 고른 것만, 지운 항목은 저장된 이름으로 남는다', () {});
test('메뉴로 여는 것은 아이가 있고 기록이 비었고 교육 메뉴가 있을 때다', () { /* 네 경우 */ });
test('수 칸 — 0, 99999, 10.5 는 읽고 100000, 1.25, 글자는 읽지 못한다', () {});
test('칸 값 — 양식을 읽지 못했으면 보내지 않는다', () { /* form: null → null */ });
test('칸 값 — 칸도 저장된 값도 없으면 보내지 않는다', () {});
test('칸 값 — 교육 부분이 닫혀 있으면 교육 부분의 칸 값은 싣지 않는다', () {});
test('칸 값 — 지운 칸의 저장된 값은 그대로 싣는다', () {});
test('칸 값 — 끈 체크는 싣지 않고 켠 체크는 true 다', () {});
```

`record_rules`·`photo_edits`·`wrap_up_rules` 의 테스트에 더한다:
```dart
test('교육 부분만 있는 기록은 비어 있지 않다', () {});
test('매장 칸의 값만 있는 기록은 비어 있지 않다', () {});
test('사진 보기의 저장은 training·field_values 키를 싣지 않는다', () { /* recordInputOf(교육 부분이 있는 기록, …).toJson() */ });
test('하루 마무리의 결제 저장은 training·field_values 키를 싣지 않는다', () { /* paymentInputOf(…).toJson() */ });
```

- [ ] **Step 2: 실패를 확인한다** — `flutter test test/features/visit/api/training_models_test.dart test/features/visit/state/training_rules_test.dart` → 컴파일 실패.
- [ ] **Step 3: 구현한다** — 위 Interfaces 그대로. `recordInputOf`·`paymentInputOf` 는 고치지 않는다(새 인자를 주지 않으므로 키가 없다).
- [ ] **Step 4: 통과를 확인한다** — `flutter analyze`(경고 0), `flutter test`(전체 — 지금 있던 테스트가 고치지 않고 통과한다).
- [ ] **Step 5: 커밋** — `feat(app): 교육 기록 — 모델·API·규칙`

---

### Task 2: 교육 부분의 위젯

**Files:**
- Create: `app/lib/features/visit/screens/level_picker.dart`, `app/lib/features/visit/screens/record_training_section.dart`, `app/lib/features/visit/screens/record_field_inputs.dart`
- Modify: `app/lib/l10n/app_strings.dart`(Task 1 이 더하지 않은 문구가 있으면)
- Test: `app/test/features/visit/screens/record_training_section_test.dart`(새로)

**Interfaces:**
- Consumes: Task 1 의 `TrainingForm`·`TrainingDraft`·`RecordTraining`·`TrainingEdit`·`shownOptions`·`RecordField`·`FieldEdits`.
- Produces:
  - `class LevelPicker extends StatelessWidget { const LevelPicker({super.key, required this.levels, required this.value, required this.onChanged, required this.label}); final List<TrainingLevel> levels; final int? value; final ValueChanged<int>? onChanged; final String label; }` — 여섯 칸을 한 줄에 **같은 폭**으로(`Expanded`), 칸의 높이는 44 이상. 누르면 `onChanged(value)`(같은 수를 다시 눌러도 부른다 — 비우는 것은 `TrainingEdit` 가 한다). 길게 누르면 `showLevelGuide`. 칸의 이름표는 `'{label} {수} {이름}'`.
  - `Future<void> showLevelGuide(BuildContext context, List<TrainingLevel> levels)` — `AppSheet` 에 여섯 줄(`{수} {이름}` 과 그 아래 `text`).
  - `class TrainingTextSlot { const TrainingTextSlot({required this.controller, required this.focusNode, required this.mic}); final TextEditingController controller; final FocusNode focusNode; final Widget mic; }` — 글 칸 하나(컨트롤러·포커스·마이크는 기록 화면이 만든다)
  - `class TrainingClosedRow extends StatelessWidget { const TrainingClosedRow({super.key, required this.programLine, required this.busy, required this.onTap}); }` — `교육 기록 더하기` 또는 `교육 기록 더하기 · {programLine}`. `busy` 면 누름을 받지 않고 작은 스피너.
  - `class RecordTrainingSection extends StatelessWidget` — 인자: `form`(TrainingForm), `draft`(TrainingDraft?), `saved`(RecordTraining?), `edit`(TrainingEdit), `onChanged`(ValueChanged<TrainingEdit>?), `onRemove`(VoidCallback?), `onAddOption`(Future<void> Function(TrainingList)?), `goal`·`note`·`nextPlan`·`homework`(TrainingTextSlot), `fields`(Widget? — 교육 부분의 매장 칸). `onChanged == null` 이면 전부 눌리지 않는다(저장 중).
  - `class RecordFieldInputs extends StatelessWidget { const RecordFieldInputs({super.key, required this.fields, required this.controllers, required this.checked, required this.onChecked, required this.badNumbers, required this.enabled}); final List<RecordField> fields; final Map<int, TextEditingController> controllers; final Set<int> checked; final void Function(int fieldId, bool on) onChecked; final Set<int> badNumbers; final bool enabled; }` — 칸마다 이름표와 입력(글: 한 줄 200자 / 수: 숫자 자판·단위 `suffixText`·틀리면 `AppStrings.fieldNumberInvalid` / 체크: `AppSwitch`). 입력의 키는 `ValueKey('field-{id}')`.
- 화면(위에서 아래, 설계 6.5): 머리 `교육` + 오른쪽 `빼기` → 프로그램 줄 → 오늘의 목표(마이크) → 한 것(선택 칩 + `+`) → 상황(선택 칩 + `+`)과 고른 상황마다 이름표 + `LevelPicker` → 긴장 정도(`LevelPicker`, 아래 한 줄 설명) → 멈춤(`AppSwitch` + `아이가 싫어해서 멈췄어요`) → 교육 메모(마이크) → 다음에 할 것(마이크) → 집에서 해 볼 것(마이크) → `fields`.
  - 칸의 이름은 `form.labelOf(code, 기본 이름)`. **끈 칸(`form.isHidden(code)`)은 그리지 않는다**(`program` 은 끌 수 없다).
  - 프로그램 줄은 `draft?.programs` 가 비어 있지 않거나 `edit.programId != null` 일 때만 그린다. 글자: 이어져 있으면 `{제목} · {N}회차`(저장된 것과 같은 프로그램이면 `saved.sessionNo`, 아니면 초안의 `nextSessionNo`. 회차를 모르면 제목만), 아니면 `잇지 않음`. 누르면 `AppSheet` — 진행 중인 프로그램들과 `잇지 않음`(지금 이어진 프로그램이 목록에 없으면 — 끝낸 프로그램 — 저장된 제목으로 한 줄 더).
  - 한 것·상황의 칩은 `shownOptions(…, recent: draft 의 것, selected: edit 의 것, savedLabels: saved 의 것)`. 20개(20줄)를 채우면 고르지 않은 칩은 눌리지 않는다.
  - 긴장 정도의 값은 `edit.shownTension`. 아래 한 줄: 값이 없으면 `AppStrings.levelLegend`, 있으면 그 단계의 `text`.
  - `+` 는 `onAddOption(list)` 를 부른다(시트와 서버 호출은 기록 화면이 한다).
- 문구(`AppStrings` — Task 1 에서 더한다):

| 상수 | 글 |
|---|---|
| `trainingAdd` | `교육 기록 더하기` |
| `trainingAddFor(String line)` | `교육 기록 더하기 · {line}` |
| `trainingTitle` | `교육` |
| `trainingRemove` | `빼기` |
| `trainingRemoveAsk` | `교육 기록을 뺄까요?` |
| `trainingRemoveNote` | `여기에 적은 내용이 지워져요.` |
| `trainingRemoveConfirm` | `교육 기록 빼기` |
| `trainingProgramNone` | `잇지 않음` |
| `trainingSession(int n)` | `{n}회차` |
| `trainingStoppedText` | `아이가 싫어해서 멈췄어요` |
| `levelLegend` | `0 편안함부터 5 공격까지예요. 길게 누르면 뜻이 보여요.` |
| `levelGuideTitle` | `긴장 정도의 뜻` |
| `trainingOptionAdd` | `항목 더하기` |
| `trainingOptionHint` | `이름` |
| `trainingLoadFailed` | `교육 칸을 불러오지 못했어요.` |
| `fieldNumberInvalid` | `0부터 99999까지, 소수 한 자리까지 적을 수 있어요.` |
| `trainingMenuSwitch` | `교육 메뉴` |
| `trainingMenuCaption` | `이 메뉴가 든 방문은 기록에 교육 칸이 열려 있어요.` |
| 기본 이름(양식을 읽지 못했을 때 방문 상세가 쓴다) | `trainingProgramLabel` `프로그램` · `trainingGoalLabel` `오늘의 목표` · `trainingActivitiesLabel` `한 것` · `trainingReactionsLabel` `상황별 긴장 정도` · `trainingTensionLabel` `긴장 정도` · `trainingStoppedLabel` `멈춤` · `trainingNoteLabel` `교육 메모` · `trainingNextPlanLabel` `다음에 할 것` · `trainingHomeworkLabel` `집에서 해 볼 것` |

- [ ] **Step 1: 실패하는 테스트를 쓴다** — `record_training_section_test.dart`(위젯을 `MaterialApp` 안에 직접 띄운다. 상태는 테스트의 `StatefulBuilder` 가 든다):
```dart
testWidgets('칸이 설계의 순서로 놓인다', (tester) async { /* 이름표의 세로 위치: 프로그램 < 오늘의 목표 < 한 것 < 상황 … < 집에서 해 볼 것 */ });
testWidgets('한 것 칩을 누르면 고르고 다시 누르면 푼다', (tester) async {});
testWidgets('상황 칩을 누르면 그 상황의 여섯 칸이 생긴다', (tester) async {});
testWidgets('상황의 수를 고르면 그날 전체가 따라온다', (tester) async { /* 목욕 3 → 긴장 정도 칸의 3 이 골라져 있다 */ });
testWidgets('그날 전체를 직접 고르면 상황을 바꿔도 그대로다', (tester) async {});
testWidgets('수를 길게 누르면 단계의 뜻이 시트로 보인다', (tester) async { /* levelGuideTitle 과 여섯 이름 */ });
testWidgets('끈 칸은 보이지 않는다', (tester) async { /* note 를 끈 양식 → 교육 메모 이름표가 없다 */ });
testWidgets('매장이 바꾼 칸 이름이 보인다', (tester) async { /* tension 의 label 'FAS' */ });
testWidgets('프로그램이 없으면 프로그램 줄이 없다', (tester) async {});
testWidgets('프로그램 줄을 눌러 잇지 않음을 고른다', (tester) async { /* onChanged 의 programId == null */ });
testWidgets('저장된 회차와 초안의 회차를 가려 보인다', (tester) async { /* saved(31, 4회차) → '입질 없는 미용 · 4회차'; 다른 프로그램(32)을 고르면 초안의 2회차 */ });
testWidgets('지난 회차에 고른 항목이 앞에 온다', (tester) async { /* draft.activityIds [3] → 놀이 칩이 매트보다 왼쪽·위 */ });
testWidgets('끈 항목도 이 기록에 골라져 있으면 보인다', (tester) async {});
testWidgets('더하기를 누르면 어느 목록인지 알린다', (tester) async { /* onAddOption(TrainingList.situation) */ });
testWidgets('저장 중에는 눌리지 않는다', (tester) async { /* onChanged: null → 칩을 눌러도 바뀌지 않는다 */ });
testWidgets('폭 320 에서 30자 이름의 항목과 여섯 칸이 넘치지 않는다', (tester) async { /* tester.takeException() == null */ });
testWidgets('매장 칸 — 글·수·체크가 종류대로 그려지고 단위가 붙는다', (tester) async {});
testWidgets('매장 칸 — 틀린 수 아래에 문구가 보인다', (tester) async {});
```
- [ ] **Step 2: 실패를 확인한다** — 컴파일 실패.
- [ ] **Step 3: 구현한다.** 새 색·새 디자인 위젯을 만들지 않는다 — `AppCard`·`AppChoiceChip`·`AppSwitch`·`AppSheet`·`AppSheetAction`·`Pressable`·`AppTypography`·`AppSpacing` 로 그린다. `LevelPicker` 의 칸은 `AppChoiceChip` 과 같은 모양(고르면 잉크 채움)을 `Pressable` 로 직접 그린다(같은 폭과 길게 누르기가 필요하다).
- [ ] **Step 4: 통과를 확인한다** — `flutter analyze`, `flutter test test/features/visit/screens/record_training_section_test.dart test/design`.
- [ ] **Step 5: 커밋** — `feat(app): 교육 기록 — 교육 부분과 매장 칸의 위젯`

---

### Task 3: 기록 화면에 끼운다

**Files:**
- Modify: `app/lib/features/visit/screens/record_screen.dart`
- Test: `app/test/features/visit/screens/record_screen_test.dart`(있는 테스트는 고치지 않고 더한다), 골든 `goldens/record_screen.png`(갱신)·`goldens/record_screen_training.png`(새로)

**Interfaces:**
- Consumes: Task 1 의 프로바이더·명령·규칙, Task 2 의 위젯.
- Produces: 기록 화면의 동작(아래). 다른 과제가 기대는 새 이름은 없다.

**동작**
1. **읽기.** `detail.visit.pet != null` 일 때만 `trainingFormProvider(shopId)` 와 `trainingDraftProvider(key)` 를 watch 한다. `AsyncBody` 에 넣지 않는다 — 폼은 지금처럼 상세와 메뉴만 기다린다.
2. **자리.** 몸무게 칸 바로 아래. 양식이 아직 오지 않았으면 아무것도 없다. 양식을 읽지 못했으면 `AppErrorRetry.row`(`AppStrings.trainingLoadFailed`, [다시 시도]는 양식과 초안을 무효화). 양식이 왔고 닫혀 있으면 `TrainingClosedRow`(글자는 `draftProgramLine(초안)`), 열려 있으면 `RecordTrainingSection`.
3. **처음 열려 있는 경우**(양식이 온 뒤 한 번만 정한다): 저장된 교육 부분이 있으면 `editOfSaved` 로 열고 글 칸을 채운다. 아니고 `opensByMenu(detail, menus)` 면 **초안이 온 뒤** `editOfDraft` 로 열고 오늘의 목표에 `draft.goal` 을 채운다(초안을 읽지 못하면 닫힌 채다).
4. **`교육 기록 더하기`.** 초안이 있으면 곧바로 연다. 읽는 중이면 기다리고(줄이 `busy`), 실패해 있으면 다시 읽어 본다 — 그래도 실패하면 스낵바(`loadMessageFor`)로 알리고 열지 않는다.
5. **`빼기`.** `hasTrainingContent` 면 `AppSheet` 로 묻는다(`trainingRemoveAsk`·`trainingRemoveNote`, [교육 기록 빼기]·[취소]). 빼면 닫히고 교육 글 칸을 비운다. 다시 더하면 초안으로 새로 연다.
6. **항목 더하기.** `+` → `AppSheet` 에 이름 한 칸(30자)과 [더하기]. `VisitCommands.addTrainingOption` 이 성공하면 시트를 닫고 **그 항목을 골라 둔다**(한 것이면 고름, 상황이면 줄이 생김). 실패하면 시트가 남아 문구(`messageFor`)를 보인다. 빈 이름으로는 보내지 않는다.
7. **매장 칸.** 미용 부분의 칸은 내부 메모 아래에 `RecordFieldInputs` 로(양식이 왔고 칸이 있을 때만), 교육 부분의 칸은 `RecordTrainingSection.fields` 로. 처음 값은 `fieldEditsOf(detail.record)`.
8. **말로 기록하기.** 교육 부분의 글 칸 넷(오늘의 목표·교육 메모·다음에 할 것·집에서 해 볼 것)에도 마이크가 있다. **한 번에 한 칸만 듣는다**는 규칙이 여섯 칸 전부에 걸린다(다른 칸의 마이크·포커스 이동·화면 나감·앱이 뒤로 감 → `cancel`). 한 줄 칸(목표·다음에 할 것)의 받아쓰기 상한은 300, 교육 메모 1000, 집에서 해 볼 것 500. 교육 부분을 빼면 그 칸들의 듣기를 `cancel` 한다.
9. **보낼 값**(`_input`):
   - 양식이 없으면(읽는 중·실패·아이 없음) `training`·`fieldValues` 를 주지 않는다.
   - 양식이 있고 열려 있으면 `TrainingPatch.set(trainingInputOf(edit, 글))`.
   - 양식이 있고 닫혀 있으면: 저장된 교육 부분이 있었으면 `TrainingPatch.remove()`, 없었으면 주지 않는다.
   - `fieldValues` 는 `fieldValueInputs(…)`. `badNumberFields` 가 비어 있지 않으면 그 칸 아래에 문구를 달고 보내지 않는다(지금의 `_fieldErrors` 방식).
10. **409 뒤 다시 보내기**는 지금 흐름 그대로다 — 다시 만든 요청에 교육 부분의 지금 값이 실린다. 저장이 422 `TRAINING_REF_INVALID` 로 실패하면 아래 문구 자리에 `messageFor` 의 글이 보이고 적던 것은 남는다.
11. 저장 중(`_busy`)에는 교육 부분·매장 칸도 눌리지 않는다.

`record_screen.dart` 가 길어지면 교육 부분의 상태(컨트롤러 넷·포커스·받아쓰기·`TrainingEdit`·열림 여부)를 같은 폴더의 작은 클래스로 뺀다(판단은 구현자 — 화면 밖의 이름을 새로 드러내지 않는다).

- [ ] **Step 1: 실패하는 테스트를 쓴다** — `record_screen_test.dart` 에 묶음 `교육 부분` 을 더한다(파일의 `_Server` 에 `trainingForm`·`trainingDraft` 응답을 갈아 끼울 자리를 더한다 — 기본값은 `VisitTestBackend` 의 것):
```dart
testWidgets('교육을 쓰지 않는 기록의 요청에는 training·field_values 키가 없다', (tester) async { /* 저장 → puts.single.containsKey('training') == false */ });
testWidgets('양식이 늦게 와도 폼은 먼저 보이고 저장할 수 있다', (tester) async { /* 양식 응답을 Completer 로 붙잡아 둔다 → 케어 메모 칸이 보인다 → 저장 → 키 없음 */ });
testWidgets('양식을 읽지 못하면 그 자리에 다시 시도가 보이고 저장은 된다', (tester) async { /* 500 → trainingLoadFailed, 저장된 교육 부분이 있는 기록 → 저장 → training 키 없음 */ });
testWidgets('닫힌 한 줄을 누르면 열리고 지난 회차의 다음에 할 것이 목표에 채워져 있다', (tester) async { /* draft.goal */ });
testWidgets('진행 중인 프로그램이 하나면 닫힌 줄에 이름과 회차가 보이고 열면 이어져 있다', (tester) async { /* '교육 기록 더하기 · 입질 없는 미용 5회차' → 저장 → training.program_id == 31 */ });
testWidgets('누르기 세 번이면 가장 짧은 교육 기록이 적힌다', (tester) async { /* 더하기 → 매트 → 긴장 정도 2 → 저장: activity_ids [1], tension 2, reactions [] */ });
testWidgets('교육 메뉴가 든 방문은 열린 채 시작한다', (tester) async { /* 예약 메뉴 목욕(is_training) + 빈 기록 */ });
testWidgets('교육 메뉴가 들었어도 이미 적은 기록이면 저절로 열지 않는다', (tester) async {});
testWidgets('저장된 교육 부분은 열린 채 적은 그대로 보인다', (tester) async { /* 목표 글, 고른 칩, 상황의 수, 그날 전체 */ });
testWidgets('다른 칸만 고쳐 저장하면 끈 칸의 값과 지운 항목이 그대로 실린다', (tester) async { /* note 를 끈 양식 + 저장된 note, 양식에 없는 activity 99 → 요청의 note·activity_ids 에 그대로 */ });
testWidgets('빼기는 적은 것이 있으면 묻고, 빼고 저장하면 training 이 null 이다', (tester) async {});
testWidgets('적은 것이 없으면 묻지 않고 닫는다', (tester) async {});
testWidgets('저장된 교육 부분이 없던 기록에서 열었다 빼면 training 키가 없다', (tester) async {});
testWidgets('초안을 읽지 못하면 열지 않고 알린다', (tester) async {});
testWidgets('항목을 더하면 목록에 생기고 골라져 있다', (tester) async { /* POST training-options {list: 'activity', label: '빗질 놀이'} → 다시 읽은 양식 → 칩이 골라져 있다 → 저장의 activity_ids 에 든다 */ });
testWidgets('항목 더하기가 실패하면 시트가 남아 까닭을 보인다', (tester) async {});
testWidgets('미용 부분의 매장 칸은 내부 메모 아래에 있고 값이 실린다', (tester) async { /* 글 칸 '쓴 샴푸' → field_values [{field_id, text}] */ });
testWidgets('교육 부분의 매장 칸은 교육 부분이 열려 있을 때만 보이고 실린다', (tester) async {});
testWidgets('틀린 수는 그 칸 아래에 문구가 보이고 보내지 않는다', (tester) async {});
testWidgets('지운 칸의 저장된 값은 화면에 없지만 그대로 실린다', (tester) async {});
testWidgets('버전이 어긋나 다시 보낼 때 교육 부분의 고친 값이 실린다', (tester) async { /* 첫 PUT 409 → 둘째 PUT 의 training.goal 이 고친 글 */ });
testWidgets('프로그램이 사라져 저장이 막히면 알리고 적던 것은 남는다', (tester) async { /* 422 TRAINING_REF_INVALID */ });
testWidgets('보호자만의 방문에는 교육 줄이 없고 양식을 읽지 않는다', (tester) async {});
testWidgets('교육 글 칸의 마이크를 누르면 듣던 케어 메모가 끝난다', (tester) async { /* 파일의 받아쓰기 테스트와 같은 가짜 인식기 */ });
testWidgets('교육 부분이 열린 기록 화면 골든', (tester) async { /* goldens/record_screen_training.png */ });
```
- [ ] **Step 2: 실패를 확인한다.**
- [ ] **Step 3: 구현한다.**
- [ ] **Step 4: 통과를 확인한다** — `flutter analyze`, `flutter test`(전체). `record_screen.png` 는 닫힌 한 줄이 생겨 달라진다 — `flutter test --update-goldens test/features/visit/screens/record_screen_test.dart` 로 그 파일의 골든만 갱신하고, 바뀐 PNG 를 열어 한 줄만 더해졌는지 본다. 다른 골든이 바뀌면 멈추고 알린다.
- [ ] **Step 5: 커밋** — `feat(app): 교육 기록 — 기록 화면에서 교육 부분과 매장 칸을 적는다`

---

### Task 4: 메뉴의 교육 표시·방문 상세의 교육 줄

**Files:**
- Modify: `app/lib/features/visit/screens/settings/menu_settings_screen.dart`, `app/lib/features/visit/screens/visit_detail_screen.dart`
- Create: `app/lib/features/visit/screens/visit_training_card.dart`
- Test: `app/test/features/visit/screens/settings/`의 메뉴 설정 테스트(있는 파일에 더한다), `app/test/features/visit/screens/visit_detail_screen_test.dart`

**Interfaces:**
- Consumes: Task 1 의 `Menu.isTraining`·`createMenu`/`updateMenu` 의 `isTraining`·`RecordTraining`·`RecordFieldValue`·`trainingFormProvider`.
- Produces: `class VisitTrainingCard extends ConsumerWidget { const VisitTrainingCard({super.key, required this.record}); final VisitRecord record; }` — 방문 상세가 쓴다.

**동작**
1. **메뉴 고치기 시트**(`_MenuSheet`)에 `AppSwitch` 한 줄 — `AppStrings.trainingMenuSwitch`, 아래 `AppStrings.trainingMenuCaption`. 새 메뉴는 꺼짐. 저장하면 `createMenu(isTraining:)`·`updateMenu(isTraining:)` 로 보낸다. **순서 바꾸기·보관처럼 시트 밖에서 부르는 `updateMenu` 는 `isTraining` 을 주지 않는다**(서버가 지금 값을 둔다). 메뉴 목록의 줄은 교육 메뉴면 지금 보이는 글 끝에 ` · 교육` 을 붙인다.
2. **방문 상세**: `_CareCard` 아래에 `VisitTrainingCard` — 교육 부분이 있거나 매장 칸의 값이 있을 때만. `isBlankRecord` 가 바뀌어(Task 1) 교육 부분만 있는 기록도 [기록 적기]가 아니라 기록으로 보인다.
   - 카드의 줄(있는 것만): 머리 `교육`(프로그램에 이어져 있으면 ` · {제목} {N}회차`) → 오늘의 목표 → 한 것(` · ` 로 잇는다) → 긴장 정도 `{수} {이름}` → 상황별(`목욕 3 · 드라이 2`) → 멈춤(`아이가 싫어해서 멈췄어요`, 멈췄을 때만) → 교육 메모 → 다음에 할 것 → 집에서 해 볼 것 → 교육 부분의 매장 칸(`이름 값` — 수는 단위를 붙이고 체크는 이름만). 미용 부분의 매장 칸은 교육 부분이 없어도 같은 카드의 끝에(머리 없이) 보인다.
   - 이름과 단계의 이름은 `trainingFormProvider` 에서 읽는다(기다리지 않는다). 읽기 전·실패면 기본 이름(`AppStrings`)과 수만 보인다. 양식이 왔으면 끈 칸의 줄은 그리지 않는다.
   - 색·딱지·판정하는 글이 없다.

- [ ] **Step 1: 실패하는 테스트를 쓴다**
```dart
// 메뉴 설정
testWidgets('메뉴를 고칠 때 교육 메뉴를 켜면 is_training 이 실린다', (tester) async {});
testWidgets('새 메뉴는 교육 메뉴가 꺼진 채 실린다', (tester) async { /* is_training == false */ });
testWidgets('순서를 바꿀 때는 is_training 을 싣지 않는다', (tester) async { /* 요청에 키가 없다 */ });
testWidgets('교육 메뉴의 줄에는 교육이라고 보인다', (tester) async {});
// 방문 상세
testWidgets('교육 부분이 있는 기록은 교육 카드에 적은 것이 보인다', (tester) async { /* 제목·회차, 목표, 한 것, '4 심함', '목욕 3 · 드라이 2', 멈춤, 내부 글 둘, 숙제 */ });
testWidgets('교육 부분만 있는 기록도 기록 적기가 아니라 기록으로 보인다', (tester) async {});
testWidgets('매장이 바꾼 칸 이름으로 보이고 끈 칸은 보이지 않는다', (tester) async {});
testWidgets('양식을 읽지 못해도 기본 이름과 수로 보인다', (tester) async { /* 500 → '긴장 정도' 와 '4' */ });
testWidgets('교육 부분이 없는 기록에는 교육 카드가 없다', (tester) async { /* 지금 있는 골든 visit_detail.png 가 그대로다 */ });
testWidgets('매장 칸의 값은 단위와 함께 보인다', (tester) async { /* '쉬는 시간 10분' */ });
```
- [ ] **Step 2~4: 실패 확인 → 구현 → `flutter analyze`·`flutter test`(전체, 지금 있는 골든이 바뀌지 않는다).**
- [ ] **Step 5: 커밋** — `feat(app): 교육 기록 — 메뉴의 교육 표시, 방문 상세의 교육 줄`

---

### Task 5: 시뮬레이터 흐름·문서·전체 확인

**Files:**
- Create: `app/integration_test/training_flow_test.dart`, `app/tool/prepare_training_flow.sh`
- Modify: `app/CLAUDE.md`, `_docs/decisions/020-training-record.md`, `_docs/ui-glossary.md`, 루트 `CLAUDE.md`(흐름을 적는 자리가 있으면)

**Interfaces:**
- Consumes: Task 1~4 의 화면. 본은 `integration_test/record_flow_test.dart`·`flow_kit.dart`·`tool/prepare_record_flow.sh`, API 본문의 본은 `backend/scripts/check_training_flow.sh`.

**준비 스크립트**(`infra/` 에서 실행, 마지막 줄에 `--dart-define` 들): 매장·사장·직원·고객과 아이 하나, 메뉴 `목욕`(교육 메뉴 아님)과 `교육 미용`(`is_training: true`), 프로그램 하나(`POST …/pets/{pet}/training-programs` `{name: '입질 없는 미용'}`), 오늘 미용 중인 방문 셋 — A(목욕, 이른 시각)·B(목욕, 그 뒤)·C(교육 미용, 그 뒤). 토큰·전화번호를 찍지 않는다.

**흐름**(합격선을 센다 — 설계 3절. 결과는 API 로 다시 읽어 견준다. 교육 글을 출력하지 않는다):
1. 방문 A 의 기록 화면: 닫힌 한 줄에 프로그램 이름과 `1회차` 가 보인다 → **누르기 세 번**(더하기·한 것 칩 하나·긴장 정도 하나) → [저장] → 기록의 `training` 에 그 항목과 수가 있고 프로그램에 이어져 `session_no == 1`.
2. 방문 A 를 다시 열어 상황 하나에 수를 고르고 `다음에 할 것` 을 적는다 → [저장] → 그날 전체는 1에서 고른 수 그대로다.
3. 방문 B: 닫힌 줄이 `2회차` → 열면 **오늘의 목표에 A 의 다음에 할 것이 채워져 있고**, A 에서 고른 한 것 칩이 **맨 앞**이다 → [저장] → `session_no == 2`, `goal` 이 그 글과 같다.
4. 방문 C(교육 메뉴): 기록 화면이 **열린 채** 시작한다 → 누르기 두 번 → [저장].
5. 방문 B 에서 `빼기` → 묻는 시트 → [교육 기록 빼기] → [저장] → `training == null`.
6. 직원으로 들어가 방문 A 의 기록에서 `+` 로 항목을 더한다 → 양식의 목록에 그 항목이 있다.
7. 방문 A 의 상세에 교육 카드가 보인다.

- [ ] **Step 1: 준비 스크립트와 흐름을 쓴다.**
- [ ] **Step 2: iOS 시뮬레이터에서 돌린다**(준비 → `flutter drive …`). 실패하면 원인을 찾는다 — 흐름·준비의 잘못이면 고치고, 화면의 결함이면 `lib/` 을 고치되 **따로 커밋**하고(`fix(app): 교육 기록 — …`) 위젯 테스트로 잡을 수 있으면 테스트를 먼저 더한다.
- [ ] **Step 3: 문서**
  - `app/CLAUDE.md` 의 "꼭 지킬 것"에 한 대목 **교육 기록(⑰-3a)** — 읽지 못한 것은 보내지 않는다(키 규칙)와 저장 세 곳, 기록 화면이 양식·초안을 기다리지 않는다, 처음 열려 있는 두 경우와 메뉴 규칙, 그날 전체 긴장 정도의 규칙, 끈 칸·지운 항목·지운 칸의 값을 지키는 법, 말로 기록하기가 여섯 칸이라는 것, 톤, 흐름 테스트와 준비 스크립트. 말로 기록하기 대목의 "케어 메모·내부 메모에만"을 고친다.
  - `_docs/decisions/020-training-record.md` 에 `## ⑰-3a 앱에서 정한 것 (2026-12-09)` — 이 계획의 Rulings 열(앱 Ruling 1~10)과 실행하면서 정한 것. "다음 계획에 넘기는 조건"에 3b·3c 가 받을 것: 프로그램 줄에 `프로그램 만들기`(3b), 프로그램을 만든 뒤 기록 화면이 새 `program_id` 를 상태에 넣는다(3b), 미리 보기의 줄 순서는 웹 Ruling 1(3c).
  - `_docs/ui-glossary.md`: 길게 누르기의 쓰임에 "긴장 정도의 뜻 보기"를, 마이크 토글의 자리에 교육 부분의 글 칸을 더한다.
- [ ] **Step 4: 전체 확인** — `flutter analyze`(경고 0), `flutter test`(전체), iOS 흐름. Android 흐름은 컨트롤러가 끝에 돌린다.
- [ ] **Step 5: 커밋** — `test(app): 교육 기록 — 시뮬레이터 흐름, 문서`
