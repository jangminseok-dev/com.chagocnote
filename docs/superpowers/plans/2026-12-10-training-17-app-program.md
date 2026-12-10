# ⑰-3b 교육 기록 — 앱의 프로그램 화면·반려동물 상세의 줄·기록 찾기 Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** 매장 앱에서 교육 프로그램을 만들고(반려동물 상세·기록 화면), 프로그램 화면에서 목표·시작할 때의 상태·처음 → 지금·회차를 보고 고치고 끝내고 지우며, 기록 찾기가 교육 글·프로그램 글을 보인다.

**Architecture:** 백엔드는 main 에 있다(⑰-1 `54bb87d2`, 프로그램 다섯 경로). 앱은 `features/visit` 에 프로그램 모델·API·규칙·명령과 화면 셋(프로그램 화면·고치기 화면·시트)을 더한다. 반려동물 상세는 customer 라 visit 를 import 하지 않는다 — 새 자리 `petProgramsPlugProvider`(`core/plugs`)를 [기록] 탭 맨 위에 두고 `app.dart` 가 visit 의 줄로 채운다. 프로그램 고치기는 **바꾼 칸만** 화면이 읽은 프로그램 위에 얹어 통째로 보내고, 409 면 다시 읽어 같은 바꾸기를 한 번 더 보낸다. 기록 찾기는 종류 둘을 더한다.

**Tech Stack:** Flutter 3.44 · Riverpod 3 · go_router. 명령은 `app/` 에서(`flutter analyze`, `flutter test`), 시뮬레이터 흐름은 `flutter drive`.

**Spec:** `docs/superpowers/specs/2026-12-08-training-record-design.md`(3절 합격선, 6.2 의 프로그램 칸, 9절 프로그램, 10절 검색·권한). 결정 기록 `_docs/decisions/020-training-record.md`(⑰-3a 앱에서 정한 것, "다음 계획에 넘기는 조건"의 3b 줄). ⑰-3 앱은 셋이다 — 3a 기록 화면(끝남), **3b 프로그램·검색(이 계획)**, 3c 설정·알림장 미리 보기.

## Global Constraints

- 모든 글(주석·문서·테스트 이름·커밋 메시지)은 한국어다. 커밋 끝에 `Co-Authored-By: <실제로 쓴 모델> <noreply@anthropic.com>`. `git add` 는 경로를 적는다(`git add -A` 금지, 루트의 `.claude/` 는 건드리지 않는다). 푸시하지 않는다. 브랜치는 `feat/training-17-app-program`.
- `app/CLAUDE.md` 의 규칙을 지킨다: 기능 폴더는 `screens/state/api` 세 층, import 방향(`visit → customer` 만 — customer·search 는 visit 를 import 하지 않는다, 반대 방향은 `core/plugs`), 앱 문구는 해요체이고 `AppStrings` 에 둔다(`test/design/copy_tone_test.dart`), 서버 응답의 필드명을 변환하지 않는다, 모델은 `fromJson` 을 직접 쓴다, 서버에서 읽는 화면 본문은 `AsyncBody`, 오류 문구는 `messageFor`/`loadMessageFor`, `print`·`debugPrint` 없음.
- **백엔드·웹 코드를 고치지 않는다.** 읽는 것: `backend/apps/visit/adapter/inbound/api/schemas/` 의 `create_program_schema.py`·`update_program_schema.py`·`program_input.py`·`program_schema.py`·`list_pet_programs_schema.py`, 라우터 `v1/*program*_router.py`, `backend/apps/search/adapter/inbound/api/schemas/search_records_schema.py`.
- 경로: 목록 `GET /v1/shops/{shop}/pets/{pet}/training-programs` → `{programs:[{id,title,active,started_on,ended_on,session_count,last_session_on}], unlinked_count}`, 만들기 `POST` 같은 경로(201, 본문 `{name?, goal?, background?, started_on?, baseline?, attach_past}`), 읽기 `GET /v1/shops/{shop}/training-programs/{id}`, 고치기 `PUT` 같은 경로(통째 교체 — `version·name·goal·background·started_on·baseline·ended·end_note`), 지우기 `DELETE` 같은 경로(204). 만들기·읽기·고치기는 같은 응답(`ProgramSchema` — `id·pet_id·title·name·goal·background·started_on·ended_on·end_note·active·version·baseline[{option_id,label,level}]·progress[{option_id,label,first,now}]·sessions[{visit_id,session_no,date,activities[],tension,stopped,note_head}]`, 회차는 최근 것부터).
- 오류: 409 `PROGRAM_VERSION_CONFLICT`, 404 `PROGRAM_NOT_FOUND`, 422 `PET_PASSED_AWAY`(직접 쉬게 둔 아이에게 만들기), 422 `TRAINING_REF_INVALID`(처음 긴장 정도의 상황이 다른 매장의 것·상황 목록이 아님).
- 권한: 만들기·고치기·끝내기·다시 열기 = `record:write`(직원도). 지우기 = `record:delete` — 앱은 사장에게만 보인다(`isOwnerProvider`, 방문 상세의 기록 삭제와 같다).
- 한도(서버와 같다): 이름 50자·한 줄, 목표 500자, 시작할 때의 상태 2000자, 끝낸 까닭 200자·한 줄, 처음 긴장 정도 20줄(0~5 정수, 같은 상황 두 번 없음). 이름이 비면 서버가 `교육 N` 을 만든다(`title`) — 앱은 이름을 지어내지 않는다.
- **톤**: 처음 → 지금에 색·화살표 그림·막대·"좋아졌다/나빠졌다" 판정 글이 없다 — 글자 `→` 와 수뿐이다. 긴장 정도는 3a 의 `LevelPicker`(잉크색 칩)를 그대로 쓴다. "AI"라는 말을 쓰지 않는다.
- **교육 글·프로그램 글(이름·목표·시작할 때의 상태·끝낸 까닭·회차의 메모 앞부분)을 로그·오류 문구·테스트 출력·스크린샷 설명에 남기지 않는다.** 시뮬레이터 흐름은 글이 같은지·들었는지만 본다.
- 골든은 의도해서 바꿀 때만 갱신한다 — 새 골든은 `program_screen.png` 하나, 바뀔 수 있는 것은 `record_screen_training.png`(프로그램 줄이 늘 보이게 된다) 하나다. 다른 골든이 바뀌면 멈추고 알린다.
- 포매터를 파일 전체에 돌리지 않는다. `flutter analyze` 경고 0, `flutter test` 전체 통과(시작할 때의 수는 진행 기록에 적는다).
- 볼륨 삭제·`docker compose down -v`·DB 를 비우는 명령은 하지 않는다. 비밀값·`.env*`·토큰·전화번호를 출력하거나 문서에 남기지 않는다.

## Review Focus

1. **기록 화면에서 만든 직후** — 만든 프로그램이 곧바로 이어지고(초안을 다시 읽기 전에도 제목이 보인다) 저장에 그 `program_id` 가 실린다. 만들기가 실패하면(쉬는 아이 422·인터넷) 시트에 까닭이 남고 기록 화면의 적던 것은 그대로다(Task 3).
2. **두 기기의 겹친 고치기** — 409 뒤 다시 보낼 때 바꾼 칸만 다시 읽은 값 위에 얹는다. 바꾸지 않은 칸(다른 기기가 고친 목표·끝낸 상태)은 되돌리지 않는다. 두 번째도 409 면 문구를 보인다(Task 1·2).
3. **끝낸 프로그램에 이어진 지난 기록** — 기록 화면의 고르기 시트에 그 줄이 남아 `잇지 않음` 을 골랐다가 되돌릴 수 있다. 끝낸 프로그램은 다시 열 수 있다(Task 2·3).
4. **지운 프로그램** — 지운 뒤 반려동물 상세의 줄·기록 화면의 초안·방문 상세가 다시 읽힌다. 지운 프로그램의 화면을 다시 열면 [돌아가기]다(Task 1·2).
5. **긴 글·작은 화면·쉬는 아이** — 폭 320 에서 50자 이름·30자 상황 이름의 처음 → 지금·회차 줄이 넘치지 않고, 2000자 시작할 때의 상태는 접혀 있다. 직접 쉬게 둔 아이에게는 만들기 줄이 없고 있던 프로그램은 보인다(Task 2·4).

## Rulings (계획 때 정한 것 — 결정 기록 020 에 "⑰-3b 앱에서 정한 것"으로 옮긴다)

1. **반려동물 상세의 자리**: [기록] 탭 맨 위(`이 아이의 기록에서 찾기` 줄 위)에 새 자리 `petProgramsPlugProvider` 를 둔다. 기본값은 빈 위젯이다(지금 customer 테스트가 그대로). 읽는 중·읽지 못함이면 아무것도 없다 — 탭의 본문이 아니다(보호자 계정 연결 줄과 같다, `hasError` 를 먼저 본다).
2. **그 자리의 줄**: 진행 중인 프로그램마다 한 줄 `{제목} · {N}회차`(회차가 0 이면 제목만) → 프로그램 화면. 끝낸 프로그램은 한 줄 `끝난 프로그램 N개` → 시트에서 골라 프로그램 화면. 마지막에 `교육 프로그램 만들기` — **직접 쉬게 둔 아이(`passedAway`)에게는 없다**(서버가 422 로 막는다). 프로그램이 없는 아이는 만들기 한 줄뿐이다.
3. **만들기는 시트 하나** — 이름 한 칸(50자, 비우면 번호로 이름이 붙는다는 한 줄)과, 그 아이의 `unlinked_count` 가 1 이상이면 `지난 교육 기록 N개 잇기` 스위치(기본 켬). 수를 모르면(목록을 읽는 중·실패) 스위치 없이 `attach_past: true`(서버의 기본과 같다). 목표 등 나머지는 만든 뒤 고치기 화면에서 적는다(설계 9.3). 반려동물 상세에서 만들면 프로그램 화면으로 간다. 기록 화면에서 만들면 그 프로그램을 골라 두고 머문다.
4. **고치기는 바꾼 칸만 보낸다** — `ProgramPatch`(null 이면 그대로)를 화면이 읽은 프로그램 위에 얹어 통째로 보낸다. 409 `PROGRAM_VERSION_CONFLICT` 면 다시 읽어 **같은 patch 를 새 값 위에** 한 번 더 보낸다(사진 크게 보기와 같은 규칙). 두 번째도 실패하면 던진다. 끝내기·다시 열기도 이 길이다(`ended` 만 바꾼 patch).
5. **회차 줄은 방문 상세로 간다**(`/visits/{visit_id}` — 피드·기록 찾기와 같은 곳, 기록이 보인다).
6. **지우기는 사장만**, 한 번 묻는다. 지우면 프로그램 화면을 닫는다.
7. **프로그램 쓰기(만들기·고치기·지우기)는 성공하든 실패하든** 프로그램 목록·프로그램·초안·방문 상세를 family 째 다시 읽게 한다(이름이 바뀌면 초안의 제목과 방문 상세의 교육 카드 머리가, 이음이 풀리면 회차가 바뀐다).
8. **기록 화면의 프로그램 줄은 교육 부분이 열려 있으면 늘 보인다**(3a 앱 Ruling 7 을 바꾼다). 고를 프로그램도, 이어진 것도, 저장된 끝낸 프로그램도 없으면 글자가 `프로그램 만들기` 이고 누르면 곧바로 만들기 시트다. 아니면 고르기 시트이고 차례는 진행 중 프로그램들 → 저장된 끝낸 프로그램 → `잇지 않음` → `프로그램 보기`(이어져 있을 때) → `프로그램 만들기`.
9. **끝낸 프로그램의 줄은 `saved.programId` 기준**이다 — 지금 고른 것이 `잇지 않음` 이어도 저장된 기록이 끝낸 프로그램에 이어져 있으면 시트에 남는다(되돌릴 수 있게).
10. **만든 프로그램의 제목은 화면이 들고 있다**(`RecordTrainingState.createdPrograms`) — 초안 다시 읽기를 기다리지 않는다. 회차 수는 초안이 온 뒤 보인다.
11. **기록 찾기의 `program_note` 줄은 그 아이의 [기록] 탭으로 간다**(`/pets/{open_pet_id}?tab=records`) — 서버 응답에 프로그램 ID 가 없고 백엔드는 바꾸지 않는다. 그 탭 맨 위에 프로그램 줄이 있다. `training_note` 는 방문이 있어 방문 상세로 간다(지금 규칙). 이름은 `교육 기록`·`교육 프로그램`.
12. **처음 긴장 정도의 상황**은 양식의 상황 목록을 `shownOptions` 로 보인다(끈 항목은 이미 고른 것만, 양식에 없는 것은 저장된 이름으로). 줄의 값은 3a 의 `TrainingEdit` 의 `reactions`·`toggleSituation`·`withLevel` 을 그대로 쓴다. 고치기 화면에는 항목 더하기(`+`)를 두지 않는다. 양식을 읽지 못했으면 처음 긴장 정도 칸만 저장된 줄을 수로 보이고(고칠 수 없다) 나머지 칸은 고친다 — patch 에 `baseline` 을 싣지 않는다.
13. **시작한 날**은 `YYYY.MM.DD` 글 칸이다(휴무일 입력과 같은 모양, 구분자 `.`·`-`·`/`·빈칸은 무시). 없는 날·오늘 뒤는 받지 않는다.
14. **프로그램의 글 칸에는 말로 기록하기를 두지 않는다**(기록 화면의 여섯 칸만이라는 규칙 그대로).

---

### Task 1: 모델·API·규칙·명령

**Files:**
- Create: `app/lib/features/visit/api/program_models.dart`, `app/lib/features/visit/state/program_rules.dart`
- Modify: `app/lib/features/visit/api/visit_api.dart`, `app/lib/features/visit/state/visit_providers.dart`, `app/lib/features/visit/state/visit_commands.dart`, `app/lib/l10n/app_strings.dart`, `app/lib/core/error/error_messages.dart`
- Test: `app/test/features/visit/api/program_models_test.dart`(새로), `app/test/features/visit/state/program_rules_test.dart`(새로), `app/test/features/visit/state/visit_commands_test.dart`(더한다), `app/test/support/visit_fixtures.dart`, `app/test/support/visit_test_backend.dart`

**Interfaces:**
- Produces(`api/program_models.dart`, 날짜는 `core/time/shop_time.dart` 의 `parseDay`/`isoDay`):
  - `class ProgramSummary { int id; String title; bool active; DateTime startedOn; DateTime? endedOn; int sessionCount; DateTime? lastSessionOn; }` + `fromJson`
  - `class ProgramList { List<ProgramSummary> programs; int unlinkedCount; List<ProgramSummary> get activePrograms; List<ProgramSummary> get endedPrograms; }` + `fromJson`(서버 순서를 지킨다)
  - `class ProgramReaction { int optionId; String label; int level; }`, `class ProgramProgress { int optionId; String label; int first; int? now; }`
  - `class ProgramSession { int visitId; int sessionNo; DateTime date; List<String> activities; int? tension; bool stopped; String? noteHead; }`
  - `class TrainingProgram { int id; int petId; String title; String? name; String? goal; String? background; DateTime startedOn; DateTime? endedOn; String? endNote; bool active; int version; List<ProgramReaction> baseline; List<ProgramProgress> progress; List<ProgramSession> sessions; }` + `fromJson`
  - `class ProgramCreate { const ProgramCreate({this.name, this.attachPast = true}); String? name; bool attachPast; Map<String, dynamic> toJson(); }` — 이름은 다듬어 비면 키가 없다, `attach_past` 는 늘 싣는다.
  - `class ProgramUpdate { int version; String? name; String? goal; String? background; DateTime startedOn; List<({int optionId, int level})> baseline; bool ended; String? endNote; Map<String, dynamic> toJson(); }` — 여덟 키를 늘 싣는다(`started_on` 은 `isoDay`, `baseline` 은 `[{option_id, level}]`).
- Produces(`api/visit_api.dart`): `Future<ProgramList> petPrograms(int shopId, int petId)`, `Future<TrainingProgram> program(int shopId, int programId)`, `Future<TrainingProgram> createProgram(int shopId, int petId, ProgramCreate input)`, `Future<TrainingProgram> updateProgram(int shopId, int programId, ProgramUpdate input)`, `Future<void> deleteProgram(int shopId, int programId)`
- Produces(`state/visit_providers.dart`): `typedef PetProgramsKey = ({int shopId, int petId});`, `typedef ProgramKey = ({int shopId, int programId});`, `petProgramsProvider`(`FutureProvider.autoDispose.family<ProgramList, PetProgramsKey>`), `trainingProgramProvider`(`…family<TrainingProgram, ProgramKey>`) — 둘 다 `runShopScoped`
- Produces(`state/program_rules.dart`):
  - `class ProgramPatch { const ProgramPatch({this.name, this.goal, this.background, this.startedOn, this.baseline, this.ended, this.endNote}); final String? name; final String? goal; final String? background; final DateTime? startedOn; final List<({int optionId, int level})>? baseline; final bool? ended; final String? endNote; bool get isEmpty; }` — null 은 그대로, 글의 `''` 는 지우기.
  - `ProgramUpdate programUpdateOf(TrainingProgram base, ProgramPatch patch)` — `base` 의 값 위에 patch 의 null 아닌 칸을 얹는다. 글은 `noteOrNull`(`state/record_rules.dart`). `ended = patch.ended ?? base.endedOn != null`, `endNote = ended ? noteOrNull(patch.endNote ?? base.endNote ?? '') : null`, `version = base.version`.
  - `DateTime? parseStartedOn(String raw, DateTime today)` — 숫자 여덟 자리(`.`·`-`·`/`·빈칸 무시), 없는 날·`today` 뒤는 null. `String startedOnText(DateTime d)` → `'2026.12.01'`.
  - `String programLine(ProgramSummary p)` — `'{title} · {N}회차'`(`AppStrings.trainingSession`), `sessionCount == 0` 이면 제목만.
  - `String progressText(ProgramProgress p)` — `now == null` 이면 `'{first}'`, 아니면 `'{first} → {now}'`(이름은 따로 그린다).
  - `String sessionMeta(ProgramSession s, {required String tensionLabel, required String stoppedLabel})` — 한 것들, `'{tensionLabel} {n}'`(있을 때), `stoppedLabel`(멈췄을 때)을 ` · ` 로 잇는다. 없으면 `''`.
  - `List<({int optionId, int level})> levelRows(List<({int optionId, int? level})> rows)` — 수가 없는 줄을 뺀다.
- Produces(`state/visit_commands.dart` 의 `VisitCommands`):
  - `Future<TrainingProgram> createProgram(int shopId, int petId, ProgramCreate input)`
  - `Future<TrainingProgram> updateProgram(int shopId, TrainingProgram base, ProgramPatch patch)` — Ruling 4(409 면 `program()` 으로 다시 읽어 `programUpdateOf(fresh, patch)` 를 한 번 더)
  - `Future<void> deleteProgram(int shopId, int programId)`
  - 셋 다 `runShopScoped` 이고 `finally` 에서 `petProgramsProvider`·`trainingProgramProvider`·`trainingDraftProvider`·`visitDetailProvider` 를 family 째 무효화한다(Ruling 7).
- `error_messages.dart`: `'PROGRAM_NOT_FOUND': '프로그램을 찾을 수 없어요. 지워졌을 수 있어요.'`, `'PROGRAM_VERSION_CONFLICT': '다른 기기에서 프로그램이 먼저 바뀌었어요. 다시 불러와 주세요.'`(`PET_PASSED_AWAY` 는 있는 문구를 쓴다).
- `AppStrings`(이 계획의 문구 전부 — 뒤 과제가 쓴다):

| 상수 | 글 |
|---|---|
| `programsTitle` | `교육 프로그램` |
| `programCreate` | `교육 프로그램 만들기` |
| `programCreateShort` | `프로그램 만들기` |
| `programView` | `프로그램 보기` |
| `programNameHint` | `이름` |
| `programNameNote` | `비워 두면 '교육 1'처럼 번호로 이름이 붙어요.` |
| `programAttachPast(int n)` | `지난 교육 기록 {n}개 잇기` |
| `programAttachPastNote` | `프로그램 없이 적은 교육 기록을 이 프로그램의 회차로 세요.` |
| `programCreateSubmit` | `만들기` |
| `programEndedCount(int n)` | `끝난 프로그램 {n}개` |
| `programActive` | `진행 중` |
| `programStartedOnLine(DateTime d)` | `{M}월 {D}일 시작` |
| `programEndedLine(DateTime d)` | `끝남 · {M}월 {D}일` |
| `programGoalLabel` | `목표` |
| `programBackgroundLabel` | `시작할 때의 상태` |
| `programStartedOnLabel` | `시작한 날` |
| `programBaselineLabel` | `처음 긴장 정도` |
| `programProgressTitle` | `처음 → 지금` |
| `programSessionsTitle` | `회차` |
| `programSessionsEmpty` | `아직 이어진 회차가 없어요.` |
| `programSessionsEmptyNote` | `기록의 교육 부분에서 이 프로그램을 고르면 회차로 이어져요.` |
| `programFillPrompt` | `목표와 시작할 때의 상태 적기` |
| `programMore` · `programLess` | `더 보기` · `접기` |
| `programEnd` | `끝내기` |
| `programEndTitle` | `프로그램을 끝낼까요?` |
| `programEndNoteHint` | `끝낸 까닭 (적지 않아도 돼요)` |
| `programReopen` | `다시 열기` |
| `programEdit` | `고치기` |
| `programDelete` | `지우기` |
| `programDeleteAsk` | `이 프로그램을 지울까요?` |
| `programDeleteNote` | `이어진 회차 기록은 남고 프로그램과의 이음만 풀려요.` |
| `programStartedOnInvalid` | `날짜를 YYYY.MM.DD 로 입력해 주세요(오늘까지).` |
| `programBaselineUnavailable` | `상황 목록을 불러오지 못해 처음 긴장 정도는 지금 고칠 수 없어요.` |
| `searchKindTrainingNote` · `searchKindProgramNote` | `교육 기록` · `교육 프로그램` |

  고친 것이 있을 때 나가기 전에 묻는 글은 있는 `formLeaveAsk`·`formLeave`·`formLeaveStay` 를 쓴다.
- 테스트 도우미(`test/support/visit_fixtures.dart`): `programSummaryJson({id = 31, title = '입질 없는 미용', active = true, startedOn = '2026-11-01', endedOn, sessionCount = 0, lastSessionOn})`, `programListJson({programs = const [], unlinkedCount = 0})`, `programJson({id = 31, petId = 11, title = '입질 없는 미용', name = '입질 없는 미용', goal, background, startedOn = '2026-11-01', endedOn, endNote, version = 1, baseline = const [], progress = const [], sessions = const []})`(`active` 는 `endedOn == null`), `programSessionJson({…})`, `programProgressJson({…})`. `VisitTestBackend` 의 기본 응답: 경로 `^/v1/shops/3/pets/\d+/training-programs$` 의 GET → `programListJson()`, `^/v1/shops/3/training-programs/(\d+)$` 의 GET → `programJson(id: 그 수)`(알림톡 내역·초안과 같은 정규식 폴백).

- [ ] **Step 1: 실패하는 테스트를 쓴다**

`program_models_test.dart`:
```dart
test('프로그램 목록을 읽는다 — 진행 중과 끝난 것, 잇지 않은 교육 기록 수', () { /* activePrograms.length, endedPrograms.single.endedOn, unlinkedCount == 2 */ });
test('프로그램을 읽는다 — 처음 긴장 정도·처음과 지금·회차', () { /* progress[1].now == null, sessions.first.sessionNo == 4(최근 것부터), tension 0 은 0 이다 */ });
test('만들기 요청 — 이름이 비면 키가 없고 지난 기록 잇기는 늘 실린다', () { /* ProgramCreate(name: '  ').toJson() == {'attach_past': true} */ });
test('고치기 요청 — 여덟 칸을 늘 싣는다', () { /* keys == {version,name,goal,background,started_on,baseline,ended,end_note}, started_on == '2026-11-01' */ });
```

`program_rules_test.dart`:
```dart
test('바꾼 칸만 얹는다 — 바꾸지 않은 칸은 읽은 값 그대로', () { /* base(goal 'A', background 'B'), patch(name: '새 이름') → goal 'A', background 'B', version == base.version */ });
test('빈 글은 지운다', () { /* patch(goal: '  ') → goal == null */ });
test('끝내면 까닭이 실리고 다시 열면 까닭이 비고 끝나지 않는다', () {});
test('끝난 프로그램의 이름만 고치면 끝난 채로 까닭도 그대로다', () {});
test('시작한 날 — 2026.12.01·20261201·2026-12-01 은 읽고, 2026.02.30·오늘 뒤·글자는 읽지 못한다', () {});
test('목록 줄 — 회차가 없으면 제목만', () { /* '입질 없는 미용 · 4회차', '입질 없는 미용' */ });
test('처음과 지금 — 값이 하나면 수 하나', () { /* '5 → 3', '5' */ });
test('회차 줄의 둘째 줄 — 한 것·긴장 정도·멈춤을 잇고 없는 것은 빠진다', () { /* '매트 · 욕조 · 긴장 정도 3 · 멈춤', 비면 '' */ });
test('수가 없는 상황 줄은 빠진다', () {});
```

`visit_commands_test.dart` 에 더한다:
```dart
test('프로그램 고치기가 409 면 다시 읽어 바꾼 칸만 새 값 위에 얹어 한 번 더 보낸다', () async { /* 첫 PUT 409 → GET 은 version 2·goal '다른 기기' → 둘째 PUT: version 2, goal '다른 기기', name 은 patch 의 것 */ });
test('두 번째도 409 면 그대로 던진다', () async {});
test('프로그램 쓰기는 실패해도 목록·초안을 다시 읽게 한다', () async { /* 500 뒤 petProgramsProvider 를 다시 읽으면 GET 이 한 번 더 */ });
```

- [ ] **Step 2: 실패를 확인한다** — `flutter test test/features/visit/api/program_models_test.dart test/features/visit/state/program_rules_test.dart test/features/visit/state/visit_commands_test.dart` → 컴파일 실패.
- [ ] **Step 3: 구현한다** — 위 Interfaces 그대로.
- [ ] **Step 4: 통과를 확인한다** — `flutter analyze`(경고 0), `flutter test`(전체 — 있던 테스트가 고치지 않고 통과한다).
- [ ] **Step 5: 커밋** — `feat(app): 교육 프로그램 — 모델·API·규칙·명령`

---

### Task 2: 프로그램 화면·고치기 화면·만들기 시트

**Files:**
- Create: `app/lib/features/visit/screens/program_screen.dart`, `app/lib/features/visit/screens/program_edit_screen.dart`, `app/lib/features/visit/screens/program_sheets.dart`
- Modify: `app/lib/core/router/app_router.dart`(경로 둘 — `'/visits/:visitId'` 들과 겹치지 않는 자리에)
- Test: `app/test/features/visit/screens/program_screen_test.dart`(새로), 골든 `goldens/program_screen.png`(새로)

**Interfaces:**
- Consumes: Task 1 의 모델·프로바이더·명령·규칙·문구, 3a 의 `LevelPicker`(`screens/level_picker.dart`)·`shownOptions`·`TrainingEdit`·`trainingFormProvider`.
- Produces:
  - 경로 `/training-programs/:programId` → `ProgramScreen(programId:)`, `/training-programs/:programId/edit` → `ProgramEditScreen(programId:)`
  - `Future<TrainingProgram?> showProgramCreateSheet(BuildContext context, {required int shopId, required int petId})` — `AppSheet` 에 `ProgramCreateSheet`. 만들면 그 프로그램으로 닫힌다.
  - `Future<String?> showProgramEndSheet(BuildContext context)` — 끝낸 까닭 한 칸(200자, 한 줄)과 [끝내기]. 끝내면 적은 글(빈 글이면 `''`)로, 그만두면 null 로 닫힌다.

**프로그램 화면**(`AsyncBody` 로 `trainingProgramProvider` 를 그린다. 404·권한은 `AsyncBody` 의 [돌아가기]):
1. 머리: 뒤로 가기, `···`(→ `AppSheet`: [고치기] → 고치기 화면, 사장이면 [지우기] → 한 번 묻는 시트 → `deleteProgram` → 닫는다. 실패는 스낵바 `messageFor`).
2. 제목(`title`) 아래 한 줄: 진행 중이면 `진행 중 · {M}월 {D}일 시작`, 끝났으면 `끝남 · {M}월 {D}일` 과 끝낸 까닭(있으면).
3. 목표·시작할 때의 상태: 있는 칸만 이름표와 글. 시작할 때의 상태는 세 줄을 넘으면(`TextPainter.didExceedMaxLines`) 세 줄로 접고 [더 보기]/[접기]. **둘 다 없으면** `programFillPrompt` 한 줄 → 고치기 화면.
4. `처음 → 지금`: `progress` 가 있을 때만. 줄마다 상황 이름(왼쪽, 말줄임)과 `progressText`(오른쪽). 색·판정 글 없음.
5. `회차`: 줄마다 `'{N}회차 · {M}월 {D}일'`, 아래 `sessionMeta`(긴장 정도·멈춤의 이름은 양식의 `labelOf` — 읽기 전·실패면 기본 이름), 아래 `noteHead`(있으면, 흐린 글 두 줄까지). 누르면 `/visits/{visit_id}`. 비어 있으면 `programSessionsEmpty` 와 `programSessionsEmptyNote`.
6. 맨 아래 버튼 하나: 진행 중이면 [끝내기] → `showProgramEndSheet` → `updateProgram(base, ProgramPatch(ended: true, endNote: 글))`. 끝났으면 [다시 열기] → `ProgramPatch(ended: false)`. 보내는 중에는 버튼이 눌리지 않고 실패는 스낵바.
7. 다녀오면(고치기·방문 상세) 다시 읽지 않아도 된다 — 쓰기가 무효화한다. 당겨서 새로고침은 `AsyncBody.onRefresh` 로 프로그램을 다시 읽는다.

**고치기 화면**(`AsyncBody` 로 프로그램을 읽고, 온 뒤 한 번만 칸을 채운다):
- 칸: 이름(50자·한 줄, `programNameNote`), 목표(500자·여러 줄), 시작할 때의 상태(2000자·여러 줄), 시작한 날(`startedOnText`, 틀리면 칸 아래 `programStartedOnInvalid` 이고 보내지 않는다), 처음 긴장 정도(Ruling 12 — 상황 칩 + 고른 상황마다 `LevelPicker`, 20줄까지).
- [저장]: 처음 값과 다른 칸만 `ProgramPatch` 에 담는다(처음 긴장 정도는 `levelRows` 가 처음과 다를 때만). 비었으면 보내지 않고 닫는다. `updateProgram(읽은 프로그램, patch)` 이 끝나면 닫고, 실패하면 화면에 남아 아래 문구(`messageFor`)를 보인다.
- 고친 것이 있으면 뒤로 가기 전에 묻는다(`PopScope` + `formLeaveAsk`).

**만들기 시트**(`ProgramCreateSheet`, `ConsumerStatefulWidget`): 제목 `programCreate`, 이름 칸(`autofocus`), `programNameNote`, Ruling 3 의 스위치(`petProgramsProvider((shopId, petId))` 의 `unlinkedCount`), [만들기]. 보내는 중·오류 글은 시트가 든다(`TrainingOptionSheet` 과 같은 모양 — 실패면 시트가 남아 `messageFor`).

- [ ] **Step 1: 실패하는 테스트를 쓴다** — `program_screen_test.dart`(`VisitTestBackend` 와 라우터로 띄운다):
```dart
testWidgets('제목·진행 중·목표·시작할 때의 상태가 보인다', (tester) async {});
testWidgets('시작할 때의 상태가 세 줄을 넘으면 접혀 있고 더 보기로 편다', (tester) async {});
testWidgets('처음과 지금 — 둘이면 화살표, 하나면 수 하나다', (tester) async { /* '5 → 3', '5', 판정하는 글이 없다 */ });
testWidgets('회차 줄 — 회차·날짜·한 것·긴장 정도가 보이고 누르면 방문 상세로 간다', (tester) async {});
testWidgets('회차가 없으면 빈 안내가 보인다', (tester) async {});
testWidgets('목표도 시작할 때의 상태도 없으면 적기 줄이 고치기 화면으로 간다', (tester) async {});
testWidgets('끝내기 — 까닭을 적어 끝내면 ended·end_note 가 실리고 끝남으로 보인다', (tester) async {});
testWidgets('다시 열기 — ended 가 false 로 실린다', (tester) async {});
testWidgets('지우기는 사장에게만 보이고, 묻고 지운 뒤 닫힌다', (tester) async { /* 직원: 시트에 지우기 없음 */ });
testWidgets('없는 프로그램이면 돌아가기가 보인다', (tester) async { /* 404 PROGRAM_NOT_FOUND */ });
testWidgets('고치기 — 이름과 처음 긴장 정도를 바꿔 저장하면 그 값이 실리고 닫힌다', (tester) async { /* PUT name, baseline [{option_id: 11, level: 4}], goal 은 읽은 값 그대로 */ });
testWidgets('고치기 — 409 면 다시 읽은 값 위에 바꾼 칸만 얹어 한 번 더 보낸다', (tester) async {});
testWidgets('고치기 — 시작한 날이 틀리면 문구가 보이고 보내지 않는다', (tester) async {});
testWidgets('고치기 — 고친 것이 있으면 나가기 전에 묻는다', (tester) async {});
testWidgets('고치기 — 양식을 읽지 못하면 처음 긴장 정도는 싣지 않고 나머지는 저장된다', (tester) async { /* PUT baseline == 읽은 값 그대로 */ });
testWidgets('만들기 시트 — 이름만 적어 만들고, 잇지 않은 기록이 있으면 스위치가 켜진 채 보인다', (tester) async { /* POST {name, attach_past: true} */ });
testWidgets('만들기 시트 — 스위치를 끄면 attach_past 가 false 다', (tester) async {});
testWidgets('만들기 시트 — 실패하면 시트가 남아 까닭을 보인다', (tester) async { /* 422 PET_PASSED_AWAY → 있는 문구 */ });
testWidgets('폭 320 에서 50자 이름과 30자 상황 이름이 넘치지 않는다', (tester) async { /* tester.takeException() == null */ });
testWidgets('프로그램 화면 골든', (tester) async { /* goldens/program_screen.png — 목표·시작할 때·처음 → 지금 셋·회차 둘 */ });
```
- [ ] **Step 2: 실패를 확인한다.**
- [ ] **Step 3: 구현한다.** 새 색·새 디자인 위젯을 만들지 않는다 — `AppCard`·`AppButton`·`AppChoiceChip`·`AppSwitch`·`AppSheet`·`AppSheetAction`·`Pressable`·`AppTypography`·`AppSpacing`·`LevelPicker`. 글자뿐인 누를 것은 높이 44 를 둔다.
- [ ] **Step 4: 통과를 확인한다** — `flutter analyze`, `flutter test test/features/visit test/design`, 골든은 `--update-goldens` 로 이 파일 것만 만들고 열어 본다.
- [ ] **Step 5: 커밋** — `feat(app): 교육 프로그램 — 프로그램 화면·고치기·만들기 시트`

---

### Task 3: 기록 화면 — 프로그램 만들기·보기

**Files:**
- Create: `app/lib/features/visit/screens/record_training_sheets.dart`
- Modify: `app/lib/features/visit/screens/record_screen.dart`, `app/lib/features/visit/screens/record_training_section.dart`, `app/lib/features/visit/screens/record_training_state.dart`
- Test: `app/test/features/visit/screens/record_screen_test.dart`, `app/test/features/visit/screens/record_training_section_test.dart`, 골든 `goldens/record_screen_training.png`(바뀌면 갱신)

**Interfaces:**
- Consumes: Task 1 의 명령, Task 2 의 `showProgramCreateSheet`·경로.
- Produces(옮기기 — 동작은 그대로): `record_training_sheets.dart` 의 `class TrainingOptionSheet extends StatefulWidget { const TrainingOptionSheet({super.key, required this.submit}); final Future<TrainingOption> Function(String label) submit; }`(지금의 `_OptionSheet`), `Future<bool> confirmRemoveTraining(BuildContext context)`(지금의 빼기 확인 시트 — 빼면 true).
- Produces(바뀜): `RecordTrainingSection` 에 선택 인자 `VoidCallback? onCreateProgram`, `ValueChanged<int>? onOpenProgram`, `Map<int, String> createdPrograms = const {}`. `RecordTrainingState` 에 `final createdPrograms = <int, String>{};`

**동작**
1. **옮기기 먼저**(Step 1). `record_screen.dart` 의 `_OptionSheet` 과 `_removeTraining` 의 시트를 새 파일로 옮긴다. 테스트를 고치지 않고 통과해야 한다.
2. **프로그램 줄**(Ruling 8·9·10): 열린 교육 부분에 늘 있다. 제목은 초안의 프로그램 → `createdPrograms` → 저장된 것(`saved.programId` 가 같을 때) 순으로 찾는다. 회차는 지금 규칙(저장된 것과 같은 프로그램이면 `saved.sessionNo`, 아니면 초안의 `nextSessionNo`, 모르면 제목만).
3. **만들기**: `onCreateProgram` → 기록 화면이 `showProgramCreateSheet(shopId, petId: detail.visit.pet!.petId)` → 만들었으면 `setState` 로 `createdPrograms[id] = title`, `edit = edit.withProgram(id)`. 그만두거나 실패면 아무것도 바뀌지 않는다. 저장 중(`_busy`)에는 누를 수 없다.
4. **보기**: `onOpenProgram(id)` → `context.push('/training-programs/$id')`. 적던 것은 그대로다(듣던 받아쓰기는 지금 규칙대로 화면이 가려질 때 `cancel`).
5. 저장은 지금 그대로 — `trainingInputOf` 가 `edit.programId` 를 싣는다.

- [ ] **Step 1: 시트를 옮기고 `flutter test test/features/visit/screens/record_screen_test.dart` 가 고치지 않고 통과하는 것을 본다. 커밋** — `refactor(app): 교육 기록 — 기록 화면의 시트를 같은 폴더의 파일로 옮긴다`
- [ ] **Step 2: 실패하는 테스트를 쓴다.** 3a 의 `'프로그램이 없으면 프로그램 줄이 없다'`(section 테스트)는 Ruling 8 로 뜻이 바뀌므로 `'프로그램이 없으면 프로그램 줄이 프로그램 만들기다'` 로 고친다 — 고치는 있는 테스트는 이 하나뿐이다.
```dart
// record_training_section_test.dart
testWidgets('프로그램이 없으면 프로그램 줄이 프로그램 만들기이고 누르면 만들기를 부른다', (tester) async {});
testWidgets('고르기 시트의 차례 — 진행 중, 잇지 않음, 프로그램 보기, 프로그램 만들기', (tester) async {});
testWidgets('끝낸 프로그램에 이어진 기록 — 잇지 않음을 골랐다가 그 프로그램으로 되돌릴 수 있다', (tester) async { /* saved.programId 32(초안에 없음) → 잇지 않음 → 시트에 32 의 줄이 남아 있다 → 고르면 programId == 32 */ });
testWidgets('만든 프로그램은 초안에 없어도 제목이 보인다', (tester) async { /* createdPrograms {40: '산책 교정'} */ });
// record_screen_test.dart (묶음 '교육 부분')
testWidgets('기록 화면에서 만든 프로그램이 곧바로 이어지고 저장에 실린다', (tester) async { /* 프로그램 만들기 → 이름 → 만들기 → 줄에 그 이름 → 저장 → training.program_id == 만든 id, 초안 GET 이 한 번 더 */ });
testWidgets('만들기가 실패하면 시트에 까닭이 보이고 적던 것은 그대로다', (tester) async { /* 422 PET_PASSED_AWAY → 시트를 닫으면 고른 칩·목표 글이 그대로 */ });
testWidgets('이어진 프로그램은 프로그램 보기로 프로그램 화면에 간다', (tester) async {});
testWidgets('저장 중에는 프로그램 줄이 눌리지 않는다', (tester) async {});
```
- [ ] **Step 3: 실패를 확인한다.**
- [ ] **Step 4: 구현한다.**
- [ ] **Step 5: 통과를 확인한다** — `flutter analyze`, `flutter test`(전체). `record_screen_training.png` 가 바뀌면 그 파일의 골든만 갱신하고 열어 본다(프로그램 줄 한 줄만 달라야 한다). 다른 골든이 바뀌면 멈추고 알린다.
- [ ] **Step 6: 커밋** — `feat(app): 교육 기록 — 기록 화면에서 프로그램을 만들고 본다`

---

### Task 4: 반려동물 상세의 교육 프로그램 줄·기록 찾기의 새 글 종류

**Files:**
- Create: `app/lib/features/visit/screens/pet_programs_section.dart`
- Modify: `app/lib/core/plugs/pet_records_plug.dart`, `app/lib/app.dart`, `app/lib/features/customer/screens/pet_detail_screen.dart`, `app/lib/core/router/app_router.dart`, `app/lib/features/visit/state/feed_controller.dart`(`petRecordsRefresher`), `app/lib/features/search/api/search_models.dart`, `app/lib/features/search/state/search_rules.dart`
- Test: `app/test/features/visit/screens/pet_programs_section_test.dart`(새로), `app/test/features/customer/screens/pet_detail_screen_test.dart`·`app/test/features/visit/screens/pet_records_view_test.dart`·`app/test/features/search/state/search_rules_test.dart`·`app/test/features/search/api/search_api_test.dart`(더한다)

**Interfaces:**
- Consumes: Task 1 의 `petProgramsProvider`·`programLine`·문구, Task 2 의 `showProgramCreateSheet`·경로.
- Produces:
  - `core/plugs/pet_records_plug.dart`: `typedef PetProgramsBuilder = Widget Function(int petId, {required bool passedAway});`, `final petProgramsPlugProvider = Provider<PetProgramsBuilder>((ref) => (petId, {required passedAway}) => const SizedBox.shrink());`
  - `class PetProgramsSection extends ConsumerWidget { const PetProgramsSection({super.key, required this.petId, required this.passedAway}); }` — `app.dart` 의 `buildRoot` 가 꽂는다.
  - `PetDetailScreen.recordsTab = 3`. 경로 `/pets/:petId?tab=records` 면 그 탭으로 연다(`owner` 는 그대로).
  - `SearchKind.trainingNote('training_note')`, `SearchKind.programNote('program_note')`. `destinationOf` 는 `programNote` 면 `'/pets/{openPetId}?tab=records'`(Ruling 11), 나머지는 지금 규칙.

**동작**
1. `pet_detail_screen.dart` 의 [기록] 탭: 맨 위에 `ref.watch(petProgramsPlugProvider)(pet.petId, passedAway: detail.pet.passedAway)`, 그 아래 지금의 찾기 줄과 피드.
2. `PetProgramsSection`: Ruling 1·2. 줄은 찾기 줄과 같은 모양(작은 그림 + 글, 높이 44)이다 — 프로그램 줄은 본문 글, `끝난 프로그램 N개`·`교육 프로그램 만들기` 는 흐린 글. 만들기 → `showProgramCreateSheet` → 만들었으면 `/training-programs/{id}` 로 간다. 끝난 프로그램 줄 → `AppSheet` 에 끝난 것마다 `AppSheetAction`(`programLine`) → 프로그램 화면.
3. `petRecordsRefresher` 는 그 아이의 피드와 함께 `petProgramsProvider((shopId, petId))` 도 무효화한다.
4. 기록 찾기: `kindLabel` 에 두 이름. 화면은 바꾸지 않는다(줄 모양·스크린리더 이름표는 지금 규칙이 그대로 맡는다).

- [ ] **Step 1: 실패하는 테스트를 쓴다**
```dart
// pet_programs_section_test.dart
testWidgets('프로그램이 없으면 교육 프로그램 만들기 한 줄뿐이다', (tester) async {});
testWidgets('진행 중인 프로그램마다 이름과 회차가 보이고 누르면 프로그램 화면으로 간다', (tester) async { /* '입질 없는 미용 · 4회차', 회차 0 이면 제목만 */ });
testWidgets('끝난 프로그램은 한 줄로 묶이고 시트에서 골라 간다', (tester) async { /* '끝난 프로그램 2개' */ });
testWidgets('만들면 프로그램 화면으로 간다', (tester) async { /* 잇지 않은 기록 1 → 스위치가 켜져 있다 → POST attach_past true → 경로 /training-programs/{id} */ });
testWidgets('직접 쉬게 둔 아이에게는 만들기 줄이 없고 있던 프로그램은 보인다', (tester) async {});
testWidgets('읽는 중이거나 읽지 못하면 아무것도 없다', (tester) async { /* 500 → 문구도 다시 시도도 없다 */ });
// pet_detail_screen_test.dart
testWidgets('[기록] 탭 맨 위에 교육 프로그램 자리가 기록에서 찾기 위에 있다', (tester) async { /* petProgramsPlugProvider 를 Text 로 바꿔 끼워 세로 위치를 견준다, passedAway 가 넘어간다 */ });
testWidgets('recordsTab 으로 열면 [기록] 탭이다', (tester) async {});
// pet_records_view_test.dart
test('반려동물 상세를 당기면 프로그램 목록도 다시 읽는다', () async {});
// search_rules_test.dart / search_api_test.dart
test('교육 기록은 방문 상세로, 교육 프로그램은 그 아이의 기록 탭으로 간다', () { /* '/visits/5', '/pets/11?tab=records' */ });
test('새 종류의 이름 — 교육 기록·교육 프로그램', () {});
test('교육 기록·교육 프로그램 줄을 읽는다(전에는 버렸다)', () {});
```
- [ ] **Step 2: 실패를 확인한다.**
- [ ] **Step 3: 구현한다.** customer 는 visit 를 import 하지 않는다(`test/design/feature_imports_test.dart`).
- [ ] **Step 4: 통과를 확인한다** — `flutter analyze`, `flutter test`(전체, 지금 있는 반려동물 상세·검색 골든이 바뀌지 않는다).
- [ ] **Step 5: 커밋** — `feat(app): 교육 프로그램 — 반려동물 상세의 줄과 기록 찾기의 새 글 종류`

---

### Task 5: 시뮬레이터 흐름·문서·전체 확인

**Files:**
- Create: `app/integration_test/program_flow_test.dart`, `app/tool/prepare_program_flow.sh`
- Modify: `app/CLAUDE.md`, `_docs/decisions/020-training-record.md`, `_docs/ui-glossary.md`(새 화면 요소의 이름이 없을 때만)

**Interfaces:**
- Consumes: Task 1~4 의 화면. 본은 `integration_test/training_flow_test.dart`·`flow_kit.dart`·`tool/prepare_training_flow.sh`, 검색을 기다리는 법은 `integration_test/search_flow_test.dart`.

**준비 스크립트**(`infra/` 에서 실행, 마지막 줄에 `--dart-define` 들): 매장·사장·직원·고객과 아이 하나(콩이), 기본 메뉴(목욕), 양식을 한 번 읽어 상황 `목욕` 과 한 것 하나의 ID 를 얻는다, 오늘 미용 중 방문 셋 A(9시)·B(11시)·C(13시). **방문 A 에는 프로그램 없이 교육 부분을 저장해 둔다**(`PUT …/record` — 한 것 하나, 상황 목욕 4). 토큰·전화번호를 찍지 않는다.

**흐름**(결과는 API 로 다시 읽어 견준다. 교육 글·프로그램 글을 출력하지 않는다):
1. 콩이의 반려동물 상세 [기록] 탭: 맨 위가 `교육 프로그램 만들기` 한 줄 → 시트에 `지난 교육 기록 1개 잇기`(켜짐) → 이름을 적고 [만들기] → 프로그램 화면에 `1회차` 줄. API: 방문 A 의 `training.program_id` 가 그 프로그램이고 `session_no == 1`.
2. 방문 B 의 기록 화면: 닫힌 줄이 `… 2회차` → 열어 상황 목욕 2 → [저장] → `session_no == 2`.
3. 프로그램 화면: `처음 → 지금` 의 목욕이 `4 → 2`(손계산 — 처음은 처음 적힌 회차 A 의 4, 지금은 가장 최근 회차 B 의 2), 회차 줄 둘(2회차가 위). 2회차 줄을 누르면 방문 B 의 상세.
4. [고치기]: 목표를 적고 처음 긴장 정도 목욕 5 → [저장] → `처음 → 지금` 이 `5 → 2`.
5. [끝내기] → 까닭을 적고 끝낸다 → `끝남`. 방문 B 의 기록 화면에서 프로그램 시트 → `잇지 않음` → 다시 시트에 끝낸 프로그램 줄이 있다 → 고른다 → [저장] → 이음 그대로(`session_no == 2`). 프로그램 화면 [다시 열기] → 진행 중.
6. 방문 C 의 기록 화면: [교육 기록 더하기] → 프로그램 시트 → `프로그램 만들기` → 다른 이름으로 만든다 → 줄에 그 이름 → 한 것 칩 하나 → [저장] → C 의 `program_id` 가 새 프로그램이고 `session_no == 1`.
7. 기록 찾기: 4에서 적은 목표의 낱말 → `교육 프로그램` 줄 → 누르면 콩이의 [기록] 탭(프로그램 줄이 보인다).
8. 직원으로 들어가 새 프로그램 화면의 `···` 에 [지우기]가 없다. 사장으로 [지우기] → 화면이 닫히고 방문 C 의 이음이 풀린다(API).

- [ ] **Step 1: 준비 스크립트와 흐름을 쓴다.**
- [ ] **Step 2: iOS 시뮬레이터에서 돌린다**(준비 → `flutter drive …`). 실패하면 원인을 찾는다 — 흐름·준비의 잘못이면 고치고, 화면의 결함이면 `lib/` 을 고치되 **따로 커밋**하고(`fix(app): 교육 프로그램 — …`) 위젯 테스트로 잡을 수 있으면 테스트를 먼저 더한다.
- [ ] **Step 3: 문서**
  - `app/CLAUDE.md`: 교육 기록 대목에 ⑰-3b 를 더한다 — 프로그램 화면·고치기(바꾼 칸만, 409 면 다시 읽어 한 번 더)·만들기 시트(지난 기록 잇기)·지우기는 사장만·반려동물 상세의 자리(`petProgramsPlugProvider`, 쉬는 아이에게 만들기 없음)·기록 화면의 프로그램 줄이 늘 보이고 만들기·보기가 있다·쓰기 뒤 무효화·흐름과 준비 스크립트. import 방향 대목의 자리 목록에 `petProgramsPlugProvider` 를, 기록 찾기 대목에 새 종류 둘과 `program_note` 가 [기록] 탭으로 가는 것을 더한다. 교육 기록 대목의 "프로그램 줄은 고를 프로그램이 있거나 … (만들기는 ⑰-3b)" 를 고친다.
  - `_docs/decisions/020-training-record.md`: `## ⑰-3b 앱에서 정한 것 (2026-12-10)` — 이 계획의 Rulings(앱 Ruling 17~30 으로 이어 번호)와 실행하면서 정한 것. "다음 계획에 넘기는 조건"의 3b 줄들(프로그램 만들기, 만든 뒤 `program_id` 를 상태에, 시트 옮기기, 끝낸 프로그램 되돌리기, 초안 다시 읽기)은 끝났다고 적고, 3c 가 받을 것이 바뀌었으면 고친다.
- [ ] **Step 4: 전체 확인** — `flutter analyze`(경고 0), `flutter test`(전체), iOS 흐름. Android 흐름은 컨트롤러가 끝에 돌린다.
- [ ] **Step 5: 커밋** — `test(app): 교육 프로그램 — 시뮬레이터 흐름, 문서`
