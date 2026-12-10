# ⑰-3c 교육 기록 — 앱의 설정과 알림장 미리 보기 Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** 매장 앱에서 교육 기록의 양식을 고치고(기본 칸 끄기·이름, 한 것·상황 목록, 매장이 더한 칸), 알림장에 나갈 교육 줄을 켜고 끄며, 보내기 전 미리 보기에서 보호자가 받을 교육 부분을 그대로 본다. 3a·3b 가 넘긴 기록 화면의 빈틈도 메운다.

**Architecture:** 백엔드는 main 에 있다(⑰-1 — `GET /training-form`, `PUT /training-form/fields`, `POST·PUT·DELETE /training-options`, `POST·PUT·DELETE /record-fields`, 미리보기 응답의 `training`·`extras`). 앱은 `features/visit` 에 설정 명령·규칙·화면 셋(교육 기록 설정, 목록, 매장 칸)과 알림장 설정의 교육 구역, 미리 보기의 교육 부분을 더한다. 설정 목록(`features/shop`)은 경로로만 간다. 기본 칸 설정은 서버가 **아홉 칸 통째 교체**라 늘 방금 읽은 양식에서 한 칸만 바꿔 보낸다.

**Tech Stack:** Flutter 3.44 · Riverpod 3 · go_router. 명령은 `app/` 에서(`flutter analyze`, `flutter test`), 시뮬레이터 흐름은 `flutter drive`.

**Spec:** `docs/superpowers/specs/2026-12-08-training-record-design.md`(2절, 5절, 6.2·6.3, 7절 매장 칸, 8절 알림장, 10절 권한). 결정 기록 `_docs/decisions/020-training-record.md`(⑰-1 의 칸 코드·한도, 웹 Ruling 1~4 의 줄 순서와 모양, ⑰-3a·3b 앱 Ruling, "다음 계획에 넘기는 조건"의 3c 줄). ⑰-3 앱의 마지막 계획이다(3a 기록 화면·3b 프로그램 끝남).

## Global Constraints

- 모든 글(주석·문서·테스트 이름·커밋 메시지)은 한국어다. 커밋 끝에 `Co-Authored-By: <실제로 쓴 모델> <noreply@anthropic.com>`. `git add` 는 경로를 적는다(`git add -A` 금지, 루트의 `.claude/` 는 건드리지 않는다). 푸시하지 않는다. 브랜치는 `feat/training-17-app-settings`.
- `app/CLAUDE.md` 의 규칙을 지킨다: 기능 폴더는 `screens/state/api` 세 층, import 방향(`shop` 은 visit 를 import 하지 않는다 — 설정 목록은 경로로만 간다), 앱 문구는 해요체이고 `AppStrings` 에 둔다(`test/design/copy_tone_test.dart`), 서버 응답의 필드명을 변환하지 않는다, 모델은 `fromJson` 을 직접 쓴다, 서버에서 읽는 화면 본문은 `AsyncBody`(설정 화면 안의 따로 읽는 구역은 `AppErrorRetry.row`), 오류 문구는 `messageFor`/`loadMessageFor`, `print`·`debugPrint` 없음, 새 색·새 디자인 위젯 없음(`lib/design/widgets` 의 것을 쓴다).
- **백엔드·웹 코드를 고치지 않는다.** 읽는 것: `backend/apps/visit/adapter/inbound/api/schemas/` 의 `get_training_form_schema.py`·`update_training_fields_schema.py`·`add_training_option_schema.py`·`update_training_option_schema.py`·`add_record_field_schema.py`·`update_record_field_schema.py`·`report_view_schema.py`, `backend/apps/visit/domain/services/training_form.py`(`DEFAULT_FIELDS`), `backend/apps/visit/app/services/report_reader.py`(줄의 글 — 멈춤 `아이가 싫어해서 멈췄어요`, 체크 `예`/`아니오`), 웹의 `web/components/Training.tsx`(줄 순서와 모양).
- 경로(모두 `/v1/shops/{shop}` 아래): 양식 `GET /training-form` → `{levels, fields:[{code,label,default_label,hidden,hideable,report_visible,reportable}], options:{activity:[…],situation:[…]}, record_fields:{grooming:[…],training:[…]}}`. 기본 칸 `PUT /training-form/fields` 본문 `{fields:[{code,label|null,hidden,report_visible}]}` — **통째 교체, 보내지 않은 칸은 기본값으로 돌아간다**, 응답 `{fields:[…]}`. 항목 `POST /training-options` `{list: activity|situation, label}`(201, `record:write`), `PUT /training-options/{id}` `{label, position, hidden}`, `DELETE /training-options/{id}`(204 — **기본 항목(`code` 가 있다)은 지울 수 없다**, 끌 수만 있다). 매장 칸 `POST /record-fields` `{section: grooming|training, kind: text|number|check, label, unit, report_visible}`(201), `PUT /record-fields/{id}` `{label, unit, report_visible, position}`(종류·부분은 못 바꾼다), `DELETE /record-fields/{id}`(204). 항목·칸의 순서는 `position`(0~999) 다음 `id` 다 — **같은 `position` 이 있을 수 있다.**
- 권한: 항목 더하기는 `record:write`(직원도 — 기록 화면의 `+`), 그 밖의 설정 쓰기는 전부 `shop:update` — 앱은 사장에게만 바꾸게 하고(`isOwnerProvider`) 직원에게는 읽기 전용으로 연다(알림장 설정과 같다).
- 한도(서버와 같다): 칸·항목 이름 30자 한 줄(앞뒤 공백을 걷는다, 빈 이름 안 됨), 단위 10자(수 칸에만, 빈 글은 단위 없음), 항목은 목록마다 60개(끈 것 포함, 지운 것 제외), 매장 칸은 부분마다 20개. 기본 칸 `program` 은 끌 수 없고(`hideable` 거짓) `note`·`next_plan` 은 알림장에 켤 수 없다(`reportable` 거짓). 긴장 정도 단계의 이름·글은 바꿀 수 없다.
- 알림장 미리보기 응답의 `report.training` 은 `program`(글 하나)·`goal`·`homework`·`stopped`(`{label,text}`)·`activities`(`{label,items}`)·`tension`(`{label,level,name}`)·`reactions`(`{label,items:[{label,level,name}]}`)·`extras`(`[{label,value}]`) 이고 나가지 않는 줄은 null, 나갈 줄이 없으면 `training` 이 null 이다. `report.extras` 는 미용 부분의 매장 칸 가운데 보이는 것(`[{label,value}]`). 서버의 `REPORT_EMPTY` 는 보이는 사진·케어 메모·나갈 교육 줄·보이는 매장 칸이 모두 없을 때다.
- **톤**: 미리 보기·보호자가 받는 모습의 교육 부분은 웹과 같은 줄 순서·모양이다(색 딱지·칩·그림·막대 없음, 한 것은 ` · ` 로 이은 글). "AI"라는 말을 쓰지 않는다. 화면의 판정 글("좋아졌다/나빠졌다") 없음.
- **교육 글·매장 칸의 값·항목과 칸의 이름을 로그·오류 문구·테스트 출력·스크린샷 설명에 남기지 않는다.** 시뮬레이터 흐름은 같은지·들었는지·수만 본다. 알림장 링크 주소(토큰)를 찍지 않는다.
- 골든은 의도해서 바꿀 때만 갱신한다 — 새 골든은 `training_settings_screen.png`·`report_preview_training.png` 둘, 바뀌는 것은 `report_settings.png` 하나(교육 구역이 더해진다). 다른 골든이 바뀌면 멈추고 알린다.
- 포매터를 파일 전체에 돌리지 않는다. `flutter analyze` 경고 0, `flutter test` 전체 통과(시작 1742, 진행 기록에 적는다).
- 볼륨 삭제·`docker compose down -v`·DB 를 비우는 명령은 하지 않는다. 비밀값·`.env*`·토큰·전화번호를 출력하거나 문서에 남기지 않는다.

## Review Focus

1. **기본 칸의 통째 교체** — 한 칸의 스위치·이름을 바꿔도 다른 여덟 칸의 이름·끄기·알림장 값이 그대로여야 한다. 양식을 다시 읽는 중·읽기 실패(이전 값)일 때 누른 것은 받지 않는다(낡은 값 위에 덮어 보내면 방금 바꾼 칸이 되돌아간다). 기본 이름과 같은 이름은 `null` 로 보낸다(Task 1·3·4).
2. **같은 `position` 의 순서 바꾸기** — 양식을 처음 읽기 전에 더한 항목은 기본 항목과 `position` 이 겹친다(알려진 한계 2). ▲▼ 를 누르면 보이는 순서가 실제로 바뀌어야 한다(Task 1·5).
3. **여러 번 보내는 순서 바꾸기의 중간 실패** — 몇 개만 바뀐 채 멈춰도 화면은 다시 읽은 서버 순서를 보이고 까닭을 알린다. 두 번 눌러도 겹쳐 보내지 않는다(Task 1·5).
4. **교육 줄만 있는 알림장** — 사진·케어 메모가 없어도 나갈 교육 줄이나 보이는 매장 칸이 있으면 미리 보기가 그 줄을 보이고 [보내기]가 된다. 줄을 다 끄면 지금의 빈 알림장 문구다(Task 2).
5. **끈 칸** — 기록에서 끈 칸은 알림장 설정의 스위치가 눌리지 않고 까닭을 적는다. 기록 화면은 끈 목표에 초안을 채우지 않고 끈 긴장 정도에 상황의 가장 큰 수를 채우지 않는다(Task 3·6).

## Rulings (계획 때 정한 것 — 결정 기록 020 에 "⑰-3c 앱에서 정한 것"으로 옮긴다, 번호는 앱 Ruling 37 부터)

1. **설정의 자리**: 설정 목록(`features/shop/screens/settings_screen.dart`)의 `알림장` 위에 `교육 기록` 한 줄 → `/settings/training`(`visit/screens/settings/training_settings_screen.dart`). 사장·직원 모두 보이고 직원에게는 읽기 전용이다(맨 위 한 줄 `교육 기록 설정은 사장님만 바꿀 수 있어요.`).
2. **두 단계**(공통 3절): 첫 화면에 `기록 칸`(기본 칸 아홉 — 스위치·이름), `긴장 정도 단계`(시트로 여섯 단계의 뜻, 바꿀 수 없다는 한 줄), `고르는 목록`(`한 것 · N개`·`상황 · N개` → `/settings/training/options/activity|situation`), `매장이 더한 칸`(`미용 부분 · N개`·`교육 부분 · N개` → `/settings/training/fields/grooming|training`), 끝에 `알림장에 나가는 줄은 알림장 설정에서 정해요` 한 줄 → `/settings/report`. 수 N 은 지운 것을 빼고 끈 것을 넣은 수다. 모르는 `:list`·`:section` 은 첫 화면을 보인다.
3. **알림장 줄은 알림장 설정에서 켠다**(설계 8절 — 알림장 설정 화면의 `교육` 묶음). 교육 기록 설정에는 알림장 스위치가 없다. 알림장 설정의 `교육` 구역은 양식을 따로 읽고(`trainingFormProvider`), 읽지 못하면 그 구역만 `AppErrorRetry.row` 다.
4. **기본 칸 쓰기는 방금 읽은 양식의 아홉 칸에서 한 칸만 바꿔 통째로 보낸다.** 양식이 읽는 중이거나 실패(이전 값)면 누른 것을 받지 않는다. 보내는 중에도 받지 않는다. 낙관적으로 그리지 않고 다시 읽은 값으로 그린다(알림장 설정과 같다).
5. **이름**: 앞뒤 공백을 걷고, 비면 저장하지 않고 그 자리에서 말한다. 기본 이름과 같으면 `null`(기본 이름 — 차곡노트가 기본 이름을 바꾸면 따라간다). 기본 칸의 이름 시트에는 이름을 바꿨을 때만 `기본 이름으로` 가 있다.
6. **순서는 ▲▼**(메뉴 설정과 같다 — 끌어 옮기기 없음). 옮긴 뒤의 목록을 0 부터 다시 매기고 **값이 바뀌는 것만** 차례로 보낸다(같은 `position` 이 있어도 순서가 바뀐다). 하나가 실패하면 거기서 멈추고, 성공하든 실패하든 양식을 다시 읽는다. 보내는 동안 다른 누름은 받지 않는다. 맨 위의 ▲·맨 아래의 ▼ 는 눌리지 않는다.
7. **지우기**: 매장이 더한 항목과 매장 칸만 지운다(한 번 묻는다). 기본 항목은 끄기만 있다(지우기 줄이 없다). 매장 칸에는 끄기가 없다(서버에 없다 — 알림장에서 빼려면 `알림장에 보이기` 를 끈다). 칸의 종류는 만들 때만 고른다(`종류는 만든 뒤 바꿀 수 없어요.`).
8. **한도에 닿으면** 더하기 줄이 눌리지 않고 까닭을 적는다(항목 60개·칸 20개 — 지운 것은 세지 않고 끈 것은 센다).
9. **미리 보기의 교육 부분**: 케어 메모 카드 아래에 미용 부분의 매장 칸 카드(제목 없음, 짝 줄) → `오늘의 교육` 제목과 카드. 줄 순서는 웹 Ruling 1(프로그램 → 오늘의 목표 → 한 것 → 긴장 정도 → 상황별 긴장 정도 → 멈춤 → 집에서 해 볼 것 → 교육 부분의 매장 칸), 모양은 웹 Ruling 3(쌓은 줄: 목표·한 것·멈춤·집에서 해 볼 것 — 작은 이름 위·글 아래, 줄바꿈을 살린다 / 짝 줄: 긴장 정도 `{수} {이름}`·상황별의 한 줄씩·매장 칸 — 이름 왼쪽·값 오른쪽 / 프로그램은 이름 없이 글 한 줄). 빈 것은 그리지 않는다(웹 Ruling 4). 미리 보기 응답에서 모양이 깨진 줄은 그 줄만 버린다.
10. **보낼 것이 있는가** = 빼지 않은 사진·영상이 있거나, 케어 메모가 있거나, `training` 이 있거나, `extras` 가 비지 않았다(서버의 `REPORT_EMPTY` 와 같다).
11. **알림장 설정의 `교육` 구역**: 줄 일곱(웹 순서 — 프로그램·오늘의 목표·한 것·긴장 정도·상황별 긴장 정도·멈춤·집에서 해 볼 것, 이름은 양식의 지금 이름)의 스위치와, 매장이 더한 칸(미용 부분 → 교육 부분, 부분 이름을 작은 글로)의 `알림장에 보이기` 스위치. 기록에서 끈 칸은 스위치가 눌리지 않고 `기록에서 끈 칸이에요` 를 적는다. 구역 끝에 `교육 메모·다음에 할 것은 매장만 봐요.` 한 줄. 그 아래 **보호자가 받는 모습**(공통 3절) — 지금 켠 줄만 미리 보기와 같은 위젯으로, 값은 아래 Task 3 의 본보기 글. 켠 줄이 없으면 `꺼져 있어요 — 교육 부분이 알림장에 나가지 않아요.`
12. **끈 칸에 저절로 채우지 않는다**(3a 가 넘긴 것): `오늘의 목표` 를 끈 매장은 초안의 목표를 칸에 넣지 않는다. `긴장 정도` 를 끈 매장은 손대지 않은 그날 전체 긴장 정도를 상황의 가장 큰 수로 보내지 않는다(저장된 값은 그대로 다시 싣는다 — 3a 의 끈 칸 규칙).
13. **보호자만의 방문에도 미용 부분의 매장 칸을 적는다**(3a 가 넘긴 것 — 서버는 받는다). 그 방문은 양식만 읽고 초안은 읽지 않으며 교육 부분은 없다. 저장은 `field_values` 만 싣고 `training` 키는 싣지 않는다.
14. **틀린 칸으로 굴린다**: 기록 화면에서 [저장]을 눌렀을 때 수 칸이 틀리면 첫 틀린 칸이 보이게 굴린다(`Scrollable.ensureVisible`). 프로그램 고치기 화면의 시작한 날이 틀릴 때도 같다.
15. **긴 시트는 굴러간다**: 반려동물 상세의 끝난 프로그램 시트와 기록 화면의 프로그램 고르기 시트는 줄 목록을 화면 높이의 0.6 안에 두고 굴린다(`AppSheet` 는 고치지 않는다 — 다른 시트의 골든이 그대로다).
16. **`프로그램 보기` 에서 돌아오면 초안을 다시 읽어**(기다리거나 한 번 다시 읽기 — 3b 의 `_readDraft`) 지금 이어 둔 프로그램이 진행 중 목록에도 없고 저장된 기록의 프로그램도 아니면 이음을 풀고(`잇지 않음`) `createdPrograms` 에서 뺀다 — 끝낸 것·다른 기기에서 지운 것·404 로 닫힌 것을 함께 덮는다(3b 앱 Ruling 35 를 넓힌다). 초안을 읽지 못하면 그대로 둔다.
17. **초안을 모르면 줄을 누를 때 늘 먼저 기다린다**(3b 앱 Ruling 33 을 넓힌다) — 이어진 것이 있어도 고르기 시트를 열기 전에 초안을 기다리거나 한 번 다시 읽고, 다시 읽기도 실패하면 스낵바만.

---

### Task 1: 설정·알림장의 모델·API·규칙·명령

**Files:**
- Create: `app/lib/features/visit/state/training_settings_rules.dart`, `app/lib/features/visit/state/training_settings_commands.dart`
- Modify: `app/lib/features/visit/api/training_models.dart`, `app/lib/features/visit/api/visit_api.dart`, `app/lib/features/visit/api/report_models.dart`, `app/lib/features/visit/state/report_rules.dart`(과 `hasSomethingToShow` 를 부르는 곳 전부), `app/lib/l10n/app_strings.dart`
- Test: `app/test/features/visit/state/training_settings_rules_test.dart`(새로), `app/test/features/visit/state/training_settings_commands_test.dart`(새로), `app/test/features/visit/api/training_models_test.dart`·`report_models_test.dart`(있으면 더하고 없으면 새로), `app/test/features/visit/state/report_rules_test.dart`, `app/test/support/visit_fixtures.dart`, `app/test/support/visit_test_backend.dart`

**Interfaces:**
- Produces (모델): `TrainingFieldSetting` 에 `defaultLabel`·`hideable`·`reportable` 을 더한다(예전 서버처럼 키가 없으면 `defaultLabel = label`, `hideable = code != 'program'`, `reportable = code != 'note' && code != 'next_plan'`). `Map<String, dynamic> toRequestJson()` → `{code, label: label == defaultLabel ? null : label, hidden, report_visible}`. `TrainingFieldSetting copyWith({String? label, bool? hidden, bool? reportVisible})`. `TrainingForm.fieldList` → 서버 차례의 `List<TrainingFieldSetting>`.
- Produces (알림장 모델, `report_models.dart`): `ReportTrainingLine{label, text}`, `ReportTrainingList{label, items: List<String>}`, `ReportTrainingLevel{label, level, name}`, `ReportTrainingReactions{label, items: List<ReportTrainingLevel>}`(item 의 `label` 은 상황 이름), `ReportExtra{label, value}`, `ReportTraining{program: String?, goal, activities, tension, reactions, stopped, homework, extras: List<ReportExtra>}` 과 `static ReportTraining? tryParse(Object? json)`(모양이 깨진 줄은 그 줄만 null, 남은 줄이 하나도 없으면 null — 빈 `items` 의 한 것·상황별도 없는 줄이다). `VisitReportPreview` 에 `ReportTraining? training`, `List<ReportExtra> extras`(기본 빈 목록, 깨진 줄은 버린다).
- Produces (API, `VisitApi`): `Future<List<TrainingFieldSetting>> updateTrainingFields(int shopId, List<TrainingFieldSetting> fields)`, `Future<TrainingOption> updateTrainingOption(int shopId, int optionId, {required String label, required int position, required bool hidden})`, `Future<void> removeTrainingOption(int shopId, int optionId)`, `Future<RecordField> addRecordField(int shopId, {required FieldSection section, required FieldKind kind, required String label, String? unit, bool reportVisible = false})`, `Future<RecordField> updateRecordField(int shopId, int fieldId, {required String label, required String? unit, required bool reportVisible, required int position})`, `Future<void> removeRecordField(int shopId, int fieldId)`. 항목 더하기는 3a 의 `VisitCommands.addTrainingOption` 을 그대로 쓴다.
- Produces (규칙, `training_settings_rules.dart`): `String? cleanSettingLabel(String input)`(앞뒤 공백을 걷고 비면 null), `String? settingLabelProblem(String input)`(비면 `AppStrings.settingNameEmpty`, 30자(코드 포인트)를 넘으면 `AppStrings.settingNameTooLong`, 줄바꿈·제어 문자가 있으면 `AppStrings.settingNameOneLine`, 아니면 null), `String? fieldUnitProblem(String input)`(10자를 넘으면 `AppStrings.fieldUnitTooLong`), `List<(T, int)> renumbered<T>(List<T> ordered, int index, {required bool up, required int Function(T) positionOf})`(index 를 이웃과 맞바꾼 목록을 0 부터 다시 매겨 **값이 바뀌는 것만** 그 목록 차례로 — 맨 위의 up·맨 아래의 down·범위 밖은 빈 목록).
- Produces (명령, `trainingSettingsCommandsProvider` → `TrainingSettingsCommands`, 모든 메서드가 성공하든 실패하든 `trainingFormProvider(shopId)` 를 무효화한다):
  - `Future<void> setField(int shopId, TrainingForm form, String code, {String? label, bool resetLabel = false, bool? hidden, bool? reportVisible})` — `form.fieldList` 에서 그 칸만 바꾼 아홉을 `updateTrainingFields` 로(`resetLabel` 이면 이름은 기본 이름).
  - `Future<void> setOption(int shopId, TrainingOption option, {String? label, bool? hidden})` — 지금 `position` 을 그대로 싣는다.
  - `Future<void> moveOption(int shopId, List<TrainingOption> ordered, int index, {required bool up})` — `renumbered` 의 것만 차례로 `updateTrainingOption`(이름·끄기는 그 항목의 지금 값), 실패하면 거기서 던진다.
  - `Future<void> removeOption(int shopId, int optionId)`.
  - `Future<RecordField> addRecordField(int shopId, {required FieldSection section, required FieldKind kind, required String label, String? unit, bool reportVisible = false})`.
  - `Future<void> setRecordField(int shopId, RecordField field, {String? label, String? unit, bool clearUnit = false, bool? reportVisible})` — 나머지는 그 칸의 지금 값(`position` 포함).
  - `Future<void> moveRecordField(int shopId, List<RecordField> ordered, int index, {required bool up})` — `moveOption` 과 같은 규칙.
  - `Future<void> removeRecordField(int shopId, int fieldId)`.
- Produces (`report_rules.dart`): `bool hasSomethingToShow(VisitReportPreview preview, Map<int, bool> changes)` — Ruling 10. 부르는 곳을 모두 바꾼다.

- [ ] **Step 1: 실패하는 테스트를 쓴다**
  - `training_settings_rules_test.dart`: `cleanSettingLabel('  목표  ') == '목표'`, `cleanSettingLabel('   ') == null`; `settingLabelProblem('')`·`('a' * 31)`·`('한\n줄')` 이 각 문구, `('가' * 30)` 은 null; `fieldUnitProblem('가' * 11)` 문구; `renumbered` — 위치 `[0,1,2]` 에서 index 2 를 up → `[(c,1),(b,2)]`; **같은 위치** `[0,0,1]`(a,b,c — 지금 차례) 에서 index 1(b) 을 up → 새 차례 b,a,c 를 0 부터 매겨 b 는 0 그대로(빠진다), 결과는 정확히 `[(a,1),(c,2)]`; 맨 위 up·맨 아래 down 은 빈 목록.
  - 모델: 양식 JSON 의 `default_label`·`hideable`·`reportable` 을 읽고, 키가 없으면 위 기본값; `toRequestJson()` 이 기본 이름과 같은 이름을 `null` 로; `fieldList` 가 서버 차례.
  - 알림장 모델: `training` 의 여덟 칸을 읽는다; `goal` 이 숫자(깨짐)면 그 줄만 null 이고 나머지는 남는다; `activities.items` 가 빈 배열이고 다른 줄이 없으면 `training == null`; `extras` 의 깨진 줄은 버린다; `training`·`extras` 키가 없으면 null·빈 목록.
  - `report_rules_test.dart`: 사진·메모가 없어도 `training` 이 있으면 참, `extras` 만 있어도 참, 넷 다 없으면 거짓(지금 테스트들은 새 서명으로 옮긴다).
  - `training_settings_commands_test.dart`(`VisitTestBackend` 로 요청을 받아 본다): `setField(…, 'stopped', hidden: true)` 의 본문이 아홉 칸이고 `stopped` 만 `hidden: true`, 나머지 여덟은 양식 그대로(바꾼 이름은 그 이름, 바꾸지 않은 것은 `null`); `resetLabel` 이면 그 칸의 `label` 이 `null`; `moveOption` 이 같은 위치의 둘을 바꿀 때 PUT 이 `renumbered` 의 차례·값으로 나가고, 두 번째 PUT 이 500 이면 세 번째는 나가지 않고 던지며 양식 GET 이 한 번 더 있다; `setRecordField(reportVisible: true)` 의 본문이 `{label, unit, report_visible: true, position}` 을 지금 값으로; 실패한 `removeOption` 뒤에도 양식을 다시 읽는다.

- [ ] **Step 2: 테스트가 실패하는지 본다**

Run: `cd app && flutter test test/features/visit/state/training_settings_rules_test.dart test/features/visit/state/training_settings_commands_test.dart test/features/visit/state/report_rules_test.dart`
Expected: FAIL — 정의되지 않은 이름(컴파일 오류).

- [ ] **Step 3: 위 Interfaces 대로 구현한다.** `AppStrings` 에는 이 계획의 모든 문구를 이번에 넣는다(아래 표). `VisitTestBackend` 에 새 경로의 기본 응답을 더한다(양식 PUT 은 보낸 칸으로 만든 `{fields}`, 항목·칸 PUT 은 보낸 값으로 만든 행, DELETE 204).

| 키 | 글 |
|---|---|
| `settingsTraining`·`trainingSettingsTitle` | `교육 기록` |
| `trainingSettingsOwnerOnly` | `교육 기록 설정은 사장님만 바꿀 수 있어요.` |
| `trainingFieldsSection` | `기록 칸` |
| `trainingFieldsHint` | `끈 칸은 기록 화면과 알림장에서 빠지고, 적어 둔 값은 남아요.` |
| `trainingFieldDefaultName(String name)` | `기본 이름 $name` |
| `trainingFieldNameTitle` | `칸 이름` |
| `trainingFieldNameReset` | `기본 이름으로` |
| `trainingLevelsRow` | `긴장 정도 단계` |
| `trainingLevelsFixed` | `단계의 뜻은 어느 매장에서나 같아서 바꿀 수 없어요. 칸 이름은 바꿀 수 있어요.` |
| `trainingListsSection` | `고르는 목록` |
| `trainingListActivity`·`trainingListSituation` | `한 것`·`상황` |
| `trainingCountLine(String name, int n)` | `$name · $n개` |
| `trainingRecordFieldsSection` | `매장이 더한 칸` |
| `recordSectionGrooming`·`recordSectionTraining` | `미용 부분`·`교육 부분` |
| `trainingReportLinkRow` | `알림장에 나가는 줄은 알림장 설정에서 정해요` |
| `trainingOptionsHint` | `끈 항목은 새 기록에 나오지 않고, 지난 기록에는 그대로 보여요. 기본 항목은 지울 수 없고 끌 수 있어요.` |
| `trainingOptionAdd` | `항목 더하기` |
| `trainingOptionRemoveConfirm` | `이 항목을 지울까요? 새 기록에 나오지 않고, 지난 기록에는 그대로 보여요.` |
| `trainingOptionLimit` | `항목은 60개까지 둘 수 있어요.` |
| `recordFieldAdd` | `칸 더하기` |
| `recordFieldKindText`·`recordFieldKindNumber`·`recordFieldKindCheck` | `글`·`수`·`체크` |
| `recordFieldKindFixed` | `종류는 만든 뒤 바꿀 수 없어요.` |
| `recordFieldUnit` | `단위` |
| `recordFieldUnitHint` | `예: 분, 회` |
| `recordFieldReportVisible` | `알림장에 보이기` |
| `recordFieldMeta(...)` | 글 `글 · 200자까지`, 수 `수 · {단위}`(단위가 없으면 `수`), 체크 `체크` — 뒤에 알림장에 보이면 ` · 알림장에 보여요` |
| `recordFieldRemoveConfirm` | `이 칸을 지울까요? 새 기록과 알림장에서 빠지고, 지난 기록에 적은 값은 남아요.` |
| `recordFieldLimit` | `칸은 부분마다 20개까지 둘 수 있어요.` |
| `settingNameEmpty`·`settingNameTooLong`·`settingNameOneLine` | `이름을 적어 주세요.`·`이름은 30자까지 적을 수 있어요.`·`이름은 한 줄로 적어 주세요.` |
| `fieldUnitTooLong` | `단위는 10자까지 적을 수 있어요.` |
| `moveUpOf(String name)`·`moveDownOf(String name)` | 스크린리더 이름표 `$name 위로`·`$name 아래로` |
| `reportTrainingSection` | `교육` |
| `reportTrainingFieldHidden` | `기록에서 끈 칸이에요` |
| `reportTrainingInternalNote` | `교육 메모·다음에 할 것은 매장만 봐요.` |
| `reportTrainingPreviewOff` | `꺼져 있어요 — 교육 부분이 알림장에 나가지 않아요.` |
| `reportTrainingTitle` | `오늘의 교육` |

- [ ] **Step 4: 테스트가 통과하는지 본다** — 같은 명령, 그리고 `flutter analyze` 경고 0, 전체 `flutter test`.

- [ ] **Step 5: 커밋** — `git add` 로 위 파일들, `feat(app): 교육 기록 설정 — 모델·API·규칙·명령과 알림장의 교육 줄`.

### Task 2: 알림장 미리 보기의 교육 부분

**Files:**
- Create: `app/lib/features/visit/screens/report_training_part.dart`
- Modify: `app/lib/features/visit/screens/report_preview_screen.dart`
- Test: `app/test/features/visit/screens/report_training_part_test.dart`(새로), `app/test/features/visit/screens/report_preview_screen_test.dart`, 새 골든 `app/test/features/visit/screens/goldens/report_preview_training.png`

**Interfaces:**
- Consumes: Task 1 의 `ReportTraining`·`ReportExtra`·`VisitReportPreview.training`·`.extras`·`hasSomethingToShow(preview, changes)`.
- Produces: `class ReportTrainingPart extends StatelessWidget` — `const ReportTrainingPart({super.key, required ReportTraining? training, required List<ReportExtra> extras})`. 둘 다 비면 `SizedBox.shrink()`. 미용 부분의 매장 칸 카드(`ValueKey('report-section-extras')`, 제목 없음)와 `오늘의 교육` 제목·카드(`ValueKey('report-section-training')`). 줄마다 `ValueKey('report-line-{program|goal|activities|tension|reactions|stopped|homework|extras}')`. Task 3 의 보호자가 받는 모습이 같은 위젯을 쓴다.

- [ ] **Step 1: 실패하는 테스트를 쓴다**
  - `report_training_part_test.dart`: 여덟 줄이 다 있는 `training` 의 줄 키 세로 차례가 웹 Ruling 1 과 같다; 한 것은 `매트 · 욕조` 한 글이다(칩 없음); 긴장 정도는 `2 긴장`; 상황별은 이름 아래 줄마다 `{상황} {수} {이름}`; 집에서 해 볼 것의 줄바꿈이 남는다; `training: null, extras: []` 이면 아무것도 그리지 않는다; `extras` 만 있으면 `오늘의 교육` 제목이 없다; 폭 320 에서 30자 이름·200자 값이 넘치지 않는다.
  - `report_preview_screen_test.dart`: 사진·케어 메모 없이 `training` 만 있는 미리 보기 → `오늘의 교육` 이 케어 메모 카드 아래에 보이고 빈 알림장 문구가 없고 [보내기]가 눌린다; 교육 줄이 없고 사진·메모도 없으면 지금의 빈 알림장 문구(기존 테스트 그대로); 교육 부분이 없는 미리 보기의 골든 `report_preview.png` 는 그대로다.
  - 골든 `report_preview_training.png`: 사진 둘·케어 메모·미용 매장 칸 하나·교육 줄 다섯(프로그램·목표·한 것·긴장 정도·집에서 해 볼 것)과 교육 매장 칸 하나.

- [ ] **Step 2: 실패를 본다** — `flutter test test/features/visit/screens/report_training_part_test.dart test/features/visit/screens/report_preview_screen_test.dart`.

- [ ] **Step 3: 구현한다** — 카드·글 모양은 미리 보기의 케어 메모 카드(`AppCard`)와 `_Label`·`AppTypography` 를 쓴다. 짝 줄은 이름이 제 폭만큼(반 폭까지), 값이 남은 폭을 쓴다(웹 Ruling 3). 미리 보기 화면은 케어 메모 카드 바로 아래에 `ReportTrainingPart` 를 두고, 빈 알림장 판정을 Task 1 의 서명으로 바꾼다.

- [ ] **Step 4: 통과를 본다** — 같은 명령(골든은 `--update-goldens` 로 새 파일만 만든다), `flutter analyze`, 전체 `flutter test`(바뀐 골든이 새 파일 하나뿐인지 `git status` 로 본다).

- [ ] **Step 5: 커밋** — `feat(app): 알림장 미리 보기 — 교육 부분과 매장 칸`.

### Task 3: 알림장 설정의 교육 구역

**Files:**
- Create: `app/lib/features/visit/screens/settings/report_training_section.dart`
- Modify: `app/lib/features/visit/screens/settings/report_settings_screen.dart`, `app/lib/features/visit/state/training_settings_rules.dart`
- Test: `app/test/features/visit/screens/settings/report_training_section_test.dart`(새로), `app/test/features/visit/screens/settings/report_settings_screen_test.dart`(골든 `report_settings.png` 갱신 — 교육 구역이 보이는 모습으로), `app/test/features/visit/state/training_settings_rules_test.dart`

**Interfaces:**
- Consumes: Task 1 의 `TrainingSettingsCommands.setField`·`setRecordField`, Task 2 의 `ReportTrainingPart`.
- Produces: `class ReportTrainingSection extends ConsumerStatefulWidget` — `const ReportTrainingSection({super.key, required int shopId, required bool canEdit})`. 알림장 설정 화면의 리뷰 구역과 가족 구역 사이에 `ValueKey('report-training-section')` 로 둔다. 규칙 `({ReportTraining? training, List<ReportExtra> extras}) sampleTrainingOf(TrainingForm form)` — 켠 줄만(끈 칸·`reportable` 이 아닌 칸·알림장에 보이지 않는 매장 칸은 없다), 이름은 양식의 지금 이름, 값은 본보기 글: 프로그램 `입질 없는 미용 · 4회차`, 오늘의 목표 `드라이 30초 버티기`, 한 것은 끄지 않은 한 것의 앞 둘을 ` · ` 로(없으면 줄 없음), 긴장 정도 `2` 와 양식의 2 단계 이름, 상황별은 끄지 않은 상황의 앞 둘에 3·1, 멈춤 `아이가 싫어해서 멈췄어요`, 집에서 해 볼 것 `하루 두 번 발 만지기 놀이`, 매장 칸은 글 `적은 글`·수 `3{단위}`·체크 `예`(본보기 글은 `AppStrings` 에 둔다).

- [ ] **Step 1: 실패하는 테스트를 쓴다**
  - `report_training_section_test.dart`: 스위치 일곱이 웹 순서이고 이름이 양식의 이름(바꾼 이름이면 바꾼 이름); 끈 칸(`hidden`)의 스위치는 눌리지 않고 `기록에서 끈 칸이에요` 가 보인다; `긴장 정도` 를 켜면 PUT `/training-form/fields` 의 본문이 아홉 칸이고 `tension` 만 `report_visible: true`; 다시 읽는 중·다시 읽기 실패 동안 누른 것은 보내지 않는다; 매장 칸 스위치는 PUT `/record-fields/{id}` 에 지금 이름·단위·위치와 바뀐 `report_visible`; 직원(`isOwner` 거짓)은 스위치가 눌리지 않는다; 양식 읽기 실패면 구역만 `AppErrorRetry.row`([다시 시도]로 다시 읽는다); 보호자가 받는 모습은 켠 줄만 보이고, 켠 것이 없으면 `꺼져 있어요 — …`; 보내기 실패는 구역 안 한 줄 문구(`messageFor`).
  - 규칙: `sampleTrainingOf` 가 끈 칸·`reportable` 이 아닌 칸을 빼고, 끈 한 것은 건너뛰며, 매장 칸의 단위를 붙인다.
  - `report_settings_screen_test.dart` 의 골든 테스트에 양식 응답을 꽂아 교육 구역이 보이는 모습으로 `report_settings.png` 를 갱신한다(다른 테스트는 그대로 통과).

- [ ] **Step 2: 실패를 본다** — `flutter test test/features/visit/screens/settings/ test/features/visit/state/training_settings_rules_test.dart`.

- [ ] **Step 3: 구현한다** — 모양은 화면의 `보여 줄 항목` 카드(이름·설명 줄 + `AppSwitch`)를 따른다. 구역 제목은 `교육`(캡션). 쓰기는 Ruling 4 그대로(보내는 중·다시 읽는 중 잠금, 실패 문구는 구역 안).

- [ ] **Step 4: 통과를 본다** — 같은 명령(`report_settings.png` 만 `--update-goldens`), `flutter analyze`, 전체 `flutter test`.

- [ ] **Step 5: 커밋** — `feat(app): 알림장 설정 — 교육 줄과 매장 칸을 켜고 끄고 보호자가 받는 모습을 본다`.

### Task 4: 교육 기록 설정 화면(첫 단계)

**Files:**
- Create: `app/lib/features/visit/screens/settings/training_settings_screen.dart`, `app/lib/features/visit/screens/settings/training_settings_sheets.dart`(이름 시트·단계 시트 — Task 5 가 더한다)
- Modify: `app/lib/core/router/app_router.dart`, `app/lib/core/router/screen_keys.dart`, `app/lib/features/shop/screens/settings_screen.dart`
- Test: `app/test/features/visit/screens/settings/training_settings_screen_test.dart`(새로, 골든 `training_settings_screen.png`), `app/test/features/shop/screens/settings_screen_test.dart`(줄 하나)

**Interfaces:**
- Consumes: Task 1 의 `setField`·`settingLabelProblem`·`cleanSettingLabel`.
- Produces: 경로 `/settings/training` → `TrainingSettingsScreen`(키 `ScreenKeys.trainingSettings`). Task 5 의 화면이 쓸 `Future<String?> showSettingNameSheet(BuildContext context, {required String title, required String initial, String? defaultLabel, String? resetLabel})`(저장하면 다듬은 이름, `기본 이름으로` 를 누르면 빈 글 `''`, 닫으면 null — 시트 안에서 `settingLabelProblem` 을 보이고 문제가 있으면 닫지 않는다).

- [ ] **Step 1: 실패하는 테스트를 쓴다**
  - 기본 칸 아홉 줄이 서버 차례, `program` 줄에는 스위치가 없다; 바꾼 이름의 줄 아래에 `기본 이름 {기본 이름}`; 스위치를 끄면 본문 아홉 칸에 그 칸만 `hidden: true`; 줄을 눌러 이름 시트 → 빈 이름이면 시트에 문구가 남고 보내지 않는다 → `오늘 할 것` 저장 → 그 칸만 그 이름; 기본 이름과 같은 이름은 `null`; 바꾼 칸의 시트에 `기본 이름으로` → 그 칸 `label: null`.
  - `긴장 정도 단계` 를 누르면 여섯 단계의 수·이름·글과 바꿀 수 없다는 한 줄.
  - `한 것 · N개`·`상황 · N개`·`미용 부분 · N개`·`교육 부분 · N개` 의 수(끈 것 포함)와 누르면 각 경로로 간다(Task 5 전에는 경로만 단언 — 라우터 대역이나 `GoRouter` 의 위치로); `알림장에 나가는 줄은 …` 은 `/settings/report`.
  - 직원은 맨 위에 `교육 기록 설정은 사장님만 바꿀 수 있어요.` 가 있고 스위치·이름 시트가 열리지 않는다(목록 줄은 들어가 볼 수 있다).
  - 양식 읽기 실패는 `AsyncBody` 의 처음 실패([다시 시도]).
  - 설정 목록에 `교육 기록` 줄이 `알림장` 위에 사장·직원 모두 있다.
  - 골든 `training_settings_screen.png`(사장, 이름 하나 바꾸고 칸 하나 끈 양식).

- [ ] **Step 2: 실패를 본다** — `flutter test test/features/visit/screens/settings/training_settings_screen_test.dart test/features/shop/screens/settings_screen_test.dart`.

- [ ] **Step 3: 구현한다** — 한 화면 `ListView`: 맨 위 안내·실패 한 줄(자리는 늘 둔다 — 알림장 설정과 같다), 구역마다 캡션 제목 + `AppCard` 의 줄. 쓰기는 Ruling 4. 글자만 있는 누를 줄의 높이는 44 이상. `/settings/training/options/:list`·`/settings/training/fields/:section` 경로는 이 과제에서 첫 화면으로 두고 Task 5 가 바꾼다.

- [ ] **Step 4: 통과를 본다** — 같은 명령, `flutter analyze`, 전체 `flutter test`.

- [ ] **Step 5: 커밋** — `feat(app): 교육 기록 설정 — 기록 칸을 끄고 이름을 바꾼다`.

### Task 5: 고르는 목록과 매장이 더한 칸

**Files:**
- Create: `app/lib/features/visit/screens/settings/training_options_screen.dart`, `app/lib/features/visit/screens/settings/record_fields_screen.dart`
- Modify: `app/lib/features/visit/screens/settings/training_settings_sheets.dart`, `app/lib/core/router/app_router.dart`, `app/lib/core/router/screen_keys.dart`
- Test: `app/test/features/visit/screens/settings/training_options_screen_test.dart`, `app/test/features/visit/screens/settings/record_fields_screen_test.dart`(새로)

**Interfaces:**
- Consumes: Task 1 의 명령 전부와 `VisitCommands.addTrainingOption`, Task 4 의 `showSettingNameSheet`.
- Produces: `TrainingOptionsScreen({required TrainingList list})`(`/settings/training/options/activity|situation`, 키 `ScreenKeys.trainingOptions`), `RecordFieldsScreen({required FieldSection section})`(`/settings/training/fields/grooming|training`, 키 `ScreenKeys.recordFields`). 줄 키 `ValueKey('option-{id}')`·`ValueKey('record-field-{id}')`, ▲▼ 키 `ValueKey('move-up-{id}')`·`ValueKey('move-down-{id}')`.

- [ ] **Step 1: 실패하는 테스트를 쓴다**
  - 목록: 항목이 `position`·`id` 차례(끈 것도 스위치가 꺼진 채 보인다); 스위치 → PUT 에 지금 이름·위치와 바뀐 `hidden`; 줄을 누르면 이름 시트(매장이 더한 항목에만 `지우기` → 한 번 묻고 DELETE, 기본 항목에는 지우기가 없다); `항목 더하기` → 이름 시트 → POST `{list, label}`; 같은 `position` 인 둘에서 아래 것의 ▲ → PUT 들이 `renumbered` 대로 나가고 다시 읽은 차례로 보인다; 보내는 동안 ▲ 를 다시 눌러도 PUT 이 겹치지 않는다; 두 번째 PUT 이 실패하면 문구가 보이고 다시 읽은 차례로 그린다; 맨 위 ▲·맨 아래 ▼ 는 눌리지 않는다; 60개(끈 것 포함)면 `항목 더하기` 가 눌리지 않고 `항목은 60개까지 …`.
  - 매장 칸: 줄은 이름과 `recordFieldMeta` 한 줄; `칸 더하기` → 시트(종류 `글`·`수`·`체크` 칩, 이름, 수일 때만 단위, `알림장에 보이기` 스위치 기본 꺼짐, `종류는 만든 뒤 …`) → POST 의 본문; 줄을 누르면 고치기 시트(종류는 글로만 보이고 못 바꾼다, 이름·단위·알림장에 보이기, `지우기`) → PUT 은 바뀐 칸과 지금 `position`; 단위 11자는 시트에 문구가 남고 보내지 않는다; 수가 아닌 칸에는 단위 칸이 없고 `unit: null`; 20개면 더하기가 눌리지 않는다; ▲▼ 는 목록과 같은 규칙.
  - 직원: 스위치·▲▼·더하기가 눌리지 않고 시트가 열리지 않는다.
  - 모르는 `:list`·`:section` 경로는 교육 기록 설정 첫 화면을 보인다.

- [ ] **Step 2: 실패를 본다** — `flutter test test/features/visit/screens/settings/training_options_screen_test.dart test/features/visit/screens/settings/record_fields_screen_test.dart`.

- [ ] **Step 3: 구현한다** — 줄 모양·▲▼ 는 메뉴 설정 화면(`menu_settings_screen.dart`)을 따르되 맞바꾸기 대신 Ruling 6(`moveOption`·`moveRecordField`). 화면 머리는 목록·부분 이름, 본문은 `AsyncBody`. 한 번에 하나의 쓰기만(`_busy`), 실패 문구는 화면 맨 위 한 줄.

- [ ] **Step 4: 통과를 본다** — 같은 명령, `flutter analyze`, 전체 `flutter test`.

- [ ] **Step 5: 커밋** — `feat(app): 교육 기록 설정 — 고르는 목록과 매장이 더한 칸`.

### Task 6: 기록 화면이 넘겨받은 것

**Files:**
- Modify: `app/lib/features/visit/state/training_rules.dart`, `app/lib/features/visit/screens/record_training_state.dart`, `app/lib/features/visit/screens/record_screen.dart`, `app/lib/features/visit/screens/record_training_section.dart`, `app/lib/features/visit/screens/record_field_inputs.dart`, `app/lib/features/visit/screens/pet_programs_section.dart`, `app/lib/features/visit/screens/program_edit_screen.dart`
- Test: `app/test/features/visit/state/training_rules_test.dart`, `app/test/features/visit/screens/record_screen_test.dart`, `app/test/features/visit/screens/record_training_section_test.dart`, `app/test/features/visit/screens/pet_programs_section_test.dart`, `app/test/features/visit/screens/program_screen_test.dart`

**Interfaces:**
- Produces: `trainingInputOf(TrainingEdit edit, TrainingTexts texts, {bool tensionHidden = false})` — `tensionHidden` 이고 손대지 않았으면 `tension: null`(손댔거나 저장된 값을 연 것은 그대로). `RecordTrainingState.openDraft(TrainingDraft draft, {bool goalHidden = false})` — 끈 목표에는 초안의 목표를 넣지 않는다.

- [ ] **Step 1: 실패하는 테스트를 쓴다**
  - 규칙: `tensionHidden` 이면 상황 수만 고른 새 교육 부분의 `tension` 이 null, 저장된 값으로 연 것(`editOfSaved`)은 그 값.
  - 기록 화면 — Ruling 12: `goal` 을 끈 양식 + 초안 목표 → 목표 칸이 없고 저장 본문의 `goal` 이 null; `tension` 을 끈 양식 + 상황에 4 → 저장 본문의 `tension` 이 null.
  - Ruling 13: 아이가 없는 방문 + 미용 매장 칸 하나 → 칸이 보이고 저장 본문에 `field_values` 가 있고 `training` 키가 없다; 초안은 읽지 않는다(요청 수); 교육 줄이 없다. 아이가 있는 방문의 기존 테스트는 그대로다.
  - Ruling 14: 화면 아래쪽 수 칸에 `abc` → [저장] → 그 칸이 화면 안에 보인다(`tester.getRect` 가 보이는 영역 안) 와 문구; 프로그램 고치기에서 처음 긴장 정도 줄을 많이 둔 채 시작한 날 `2026.13.40` → [저장] → 그 칸이 보인다.
  - Ruling 15: 끝난 프로그램 12개의 시트(폭 320·높이 640)에서 마지막 줄에 굴려 닿아 누를 수 있다; 진행 중 프로그램 12개의 고르기 시트도 같다.
  - Ruling 16: `프로그램 보기` 로 연 프로그램을 끝내고(또는 404 로 [돌아가기]) 돌아오면 초안을 다시 읽고, 이어 둔 것이 진행 중 목록에 없으면 줄이 `잇지 않음` 이고 저장 본문에 `program_id` 가 없다; 저장된 기록의 프로그램(끝낸 것)은 풀지 않는다; 초안 다시 읽기가 실패하면 이음은 그대로다.
  - Ruling 17: 저장된 교육 부분이 진행 중 프로그램에 이어져 있고 초안이 500 이면, 줄을 눌러도 고르기 시트가 곧바로 뜨지 않고 초안을 다시 읽는다 — 다시 읽기가 성공하면 다른 진행 중 프로그램까지 있는 시트, 실패하면 스낵바만.

- [ ] **Step 2: 실패를 본다** — `flutter test test/features/visit/state/training_rules_test.dart test/features/visit/screens/record_screen_test.dart test/features/visit/screens/record_training_section_test.dart test/features/visit/screens/pet_programs_section_test.dart test/features/visit/screens/program_screen_test.dart`.

- [ ] **Step 3: 구현한다** — 기록 화면은 아이가 없는 방문도 양식을 읽되(초안은 읽지 않는다) 교육 줄은 그리지 않는다. 굴리기는 칸마다 `GlobalKey` 를 두고 `Scrollable.ensureVisible`. 시트의 줄 목록은 `ConstrainedBox(maxHeight: 화면 높이 × 0.6)` + `SingleChildScrollView`. 돌아온 뒤의 초안 다시 읽기는 3b 의 `_readDraft` 를 쓴다.

- [ ] **Step 4: 통과를 본다** — 같은 명령, `flutter analyze`, 전체 `flutter test`(골든 `record_screen.png`·`record_screen_training.png` 는 그대로여야 한다).

- [ ] **Step 5: 커밋** — `fix(app): 교육 기록 — 끈 칸·보호자만의 방문·틀린 칸·긴 시트·돌아온 뒤의 이음`.

### Task 7: 시뮬레이터 흐름·문서·전체 확인

**Files:**
- Create: `app/integration_test/training_settings_flow_test.dart`, `app/tool/prepare_training_settings_flow.sh`
- Modify: `app/CLAUDE.md`, `_docs/decisions/020-training-record.md`, (필요하면) `_docs/ui-glossary.md`

- [ ] **Step 1: 준비 스크립트** — `infra/` 에서 돈다, `set -euo pipefail`, 마지막 줄에 `--dart-define` 들만 찍는다(토큰·전화번호를 찍지 않는다). `prepare_program_flow.sh` 와 같은 틀: 매장·사장·직원·고객·콩이, 메뉴 목욕, 양식을 한 번 읽어 기본 항목을 넣는다. 콩이의 방문 A(완료)에 사진·케어 메모 없이 교육 부분(한 것 하나·상황 하나에 2)만 저장한다. 같은 고객의 보호자만의 방문 B(미용 중). 
- [ ] **Step 2: 흐름**(`program_flow_test.dart` 의 `flow_kit` 도구, 결과는 API 로 다시 읽어 견준다, 글은 출력하지 않는다):
  1. 사장: 설정 → `교육 기록` → `오늘의 목표` 이름을 바꾸고 `멈춤` 을 끈다 → API 의 아홉 칸에서 그 둘만 바뀌었다.
  2. `한 것` → 항목 더하기 → 새 항목을 ▲ 로 한 칸 올린다 → 기본 항목 하나를 끈다 → API 의 차례·끄기가 같다.
  3. `매장이 더한 칸` → 교육 부분에 수 칸(단위 `초`, 알림장에 보이기 켬), 미용 부분에 글 칸 하나.
  4. 설정 → 알림장 → `교육`: `긴장 정도` 를 켠다 → `멈춤` 스위치는 눌리지 않는다 → 보호자가 받는 모습에 긴장 정도 줄이 생긴다.
  5. 방문 A 의 기록 고치기: 목표 칸의 이름이 바꾼 이름, 멈춤 칸이 없다, 새 항목이 칩에 있고 끈 항목은 없다 → 수 칸에 `abc` → [저장] → 그 칸이 보이고 문구 → `30` → [저장].
  6. 방문 A 의 알림장 미리 보기: `오늘의 교육` 이 있고 줄 차례가 웹 순서, 긴장 정도 줄과 수 칸 줄(`30초`)이 있고 멈춤 줄이 없다, 빈 알림장 문구가 없고 [보내기]가 눌린다(보내지는 않는다) → 미리보기 API 의 `training` 과 같은지 본다.
  7. 방문 B(보호자만): 기록 화면에 미용 부분의 글 칸이 있다 → 적고 저장 → API 의 `field_values` 에 들었다.
  8. 직원으로 다시 로그인: 설정 → `교육 기록` 이 읽기 전용(안내 한 줄, 스위치가 눌리지 않는다) → 방문 A 의 기록 화면의 `+` 로 항목을 더할 수 있다.
- [ ] **Step 3: iOS 시뮬레이터에서 통과할 때까지 돌린다**(개발 스택이 떠 있어야 한다). 흐름이 화면의 결함을 드러내면 `lib/` 을 따로 고치고(`fix(app): …`, 위젯 테스트를 먼저 더할 수 있으면 더한다) 전체 `flutter test` 를 다시 돈다. Android 는 컨트롤러가 마지막에 돈다 — 흐름은 플랫폼에 기대지 않게 쓴다.
- [ ] **Step 4: 문서** — `app/CLAUDE.md`: 교육 기록 대목 끝에 `교육 기록 설정·알림장의 교육 부분(⑰-3c)` 대목(화면 셋과 경로, 통째 교체 규칙, ▲▼ 의 다시 매기기, 직원 읽기 전용, 알림장 설정의 교육 구역, 미리 보기의 교육 부분과 보낼 것 판정, 끈 칸·보호자만의 방문·굴리기·긴 시트·돌아온 뒤의 이음, 흐름 파일). 설정 화면을 소유 기능 폴더에 두는 줄(`visit/screens/settings/`)에 교육 기록을 더한다. `_docs/decisions/020-training-record.md`: `## ⑰-3c 앱에서 정한 것 (날짜)` — 이 계획의 Rulings 1~17 을 앱 Ruling 37~53 으로, 실행 중 정한 것을 그다음 번호로. "다음 계획에 넘기는 조건"의 3c 줄들에 끝난 것을 적고(`— **⑰-3c 에서 끝났다**`), 내보내기를 막던 줄에는 미리 보기가 나왔다는 것을 적되 **매장 사용자에게 내보낼지는 사용자가 정한다**고 쓴다. `_docs/ui-glossary.md` 에 새 이름이 필요할 때만 더한다.
- [ ] **Step 5: 전체 확인** — `flutter analyze` 0, 전체 `flutter test`, iOS 흐름 8/8, 바뀐 골든이 계획의 셋뿐인지.
- [ ] **Step 6: 커밋** — `test(app): 교육 기록 설정 — 시뮬레이터 흐름, 문서`.
