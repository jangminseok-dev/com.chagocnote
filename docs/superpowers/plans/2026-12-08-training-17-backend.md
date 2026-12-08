# ⑰-1 교육 기록과 기록 양식 백엔드 Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** 방문 기록에 교육 부분(오늘의 목표·한 것·상황별 긴장 정도·멈춤·메모·다음에 할 것·집에서 해 볼 것)과 매장이 더한 칸의 값을 싣고, 아이별 프로그램으로 회차를 꿰어 `처음 → 지금`을 주며, 알림장·검색·익명화가 그 글을 함께 다루게 한다.

**Architecture:** 전부 `visit` 스포크다. 교육 부분과 매장 칸의 값은 지금의 기록 전체 교체(`PUT …/record`)에 실려 `visit_records` 의 하위 표에 들어가고(버전 하나), 프로그램은 따로 읽고 쓴다. 규칙(한도·회차 세기·처음과 지금·알림장에 보이는 줄·검색 글)은 순수 함수(`domain/services/training_rules.py`·`training_form.py`)다. 검색은 글 종류 둘(`training_note`·`program_note`)과 대상 하나(`program`)를 더한다.

**Tech Stack:** Python 3.13 · FastAPI · SQLAlchemy 2.0 asyncio · Alembic · pytest (`infra/` 에서 docker compose)

**Spec:** `docs/superpowers/specs/2026-12-08-training-record-design.md` (2·3·5~10·13절), 공통 기준 `docs/superpowers/specs/2026-11-16-next-designs-common.md` (1·3절)

## Global Constraints

- 문서·주석·테스트 이름·커밋 메시지는 한국어. 커밋 끝에 `Co-Authored-By: Claude Fable 5.2 <noreply@anthropic.com>`. 저장소 루트에서 `git add -A` 하지 않는다(경로를 적는다). 브랜치는 `feat/training-17-backend`.
- 긴장 정도는 0~5 의 정수다. 0 과 비움(null)은 다르다. 단계의 이름·글은 설계 5절의 표 그대로이고 매장이 바꾸지 못한다.
- 한도: 오늘의 목표 300자, 교육 메모 1000자, 다음에 할 것 300자, 집에서 해 볼 것 500자, 한 것 20개, 상황별 긴장 정도 20줄, 매장 칸은 부분마다 20개(이름 30자, 글 200자, 수 0~99999·소수 한 자리, 단위 10자), 프로그램 이름 50자·목표 500자·시작할 때의 상태 2000자·끝낸 까닭 200자·처음 긴장 정도 20줄, 아이 하나에 프로그램 30개, 목록 항목 이름 30자.
- **열려 있으면 저장되고 닫혀 있으면 없다** — 요청에 `training` 이 있으면(칸이 다 비어도) 교육 부분이 있는 것이고 회차로 센다. `training` 이 없거나 null 이면 교육 부분을 지운다. (전체 검토에서 바꿈: 키가 없으면 지금 값을 둔다 — 결정 기록 020)
- 교육 메모·다음에 할 것·프로그램의 목표·시작할 때의 상태·처음 긴장 정도는 **어떤 설정으로도** 공개 응답에 나가지 않는다.
- 새 표마다 `shop_id` 가 있고(기록의 하위 표는 방문으로 거른다), 리포지토리 메서드는 `ShopContext` 를 첫 인자로 받는다. 다른 매장의 프로그램·항목·칸 ID 를 본문에 실으면 422 `TRAINING_REF_INVALID`, 경로에 실으면 404.
- 권한: 교육 부분·프로그램 쓰기, 목록에 항목 더하기 = `require_permission("record:write")`. 프로그램 지우기 = `record:delete`. 메뉴의 교육 표시, 항목의 끄기·이름·순서·지우기, 매장 칸, 기본 칸 설정 = `shop:update`. 읽기 = `get_shop_context`. 새 권한·로그인 없는 경로를 만들지 않는다.
- 잠금 순서: 고객 행(`CustomerDirectoryPort.lock_family`) → 방문 행 → 프로그램 행. 잠금을 쥔 채 외부 HTTP 를 부르지 않는다.
- 검색되는 글에 닿는 쓰기는 `SearchSourceChanged` 를 낸다 — 기록은 지금처럼 `("visit", visit_id)`, 프로그램은 `("program", program_id)`.
- 교육 글·프로그램 글·매장 칸의 값·아이 이름을 로그·오류 메시지·예외 문자열에 싣지 않는다.
- 유한하지 않은 수(NaN·무한대)는 422 다.
- 마이그레이션은 `0027`, 결정 기록은 `_docs/decisions/020-training-record.md`.
- 명령은 모두 `infra/` 에서: 단위 `docker compose run --rm --no-deps backend pytest apps tests -q -p no:cacheprovider -m "not integration and not network"`, 통합 `docker compose run --rm backend pytest apps tests -q -p no:cacheprovider -m integration`, 계약 `docker compose run --rm --no-deps backend lint-imports --config .importlinter`, 라우트 표 `docker compose run --rm --no-deps auth python scripts/print_routes.py`.

## Review Focus

1. **끄거나 지운 항목·칸을 쓴 지난 기록을 다시 저장** — 값이 사라지거나 422 가 나면 안 된다. 이 매장의 것이면 끈 것·지운 것도 받는다 → Task 4 `test_끄거나_지운_항목과_칸을_쓴_기록을_그대로_다시_저장한다`.
2. **사진도 케어 메모도 없는 교육 방문의 알림장** — 보이는 교육 줄이 하나라도 있으면 보낼 수 있고, 교육 줄을 전부 끄면 422 `REPORT_EMPTY` → Task 6.
3. **지운 프로그램을 가리키는 기록 저장** — 앱이 예전 `program_id` 를 들고 저장하면 422 `TRAINING_REF_INVALID` 이고 기록은 그대로다(다시 불러오면 이음이 풀려 있다). 끝낸 프로그램은 이미 이어진 기록에서는 그대로 받고 새로 잇지는 못한다 → Task 5.
4. **기록을 지우거나 방문을 취소한 뒤의 회차 번호와 `처음 → 지금`** — 저장하지 않고 세므로 남은 회차로 다시 매겨진다 → Task 1 `session_numbers`·`first_and_now`, Task 5 인터랙터 테스트.
5. **0 과 비움** — 긴장 정도 0 을 저장하면 0 으로 읽히고(null 이 아니다) 알림장에 "0 편안함"으로 나간다. 체크 칸의 `false` 와 비움도 다르다 → Task 4·6.

## Rulings (계획 때 정한 것 — 설계가 만드는 사람에게 맡긴 곳)

- **기본 항목은 행이다.** 매장이 양식을 읽을 때 모자란 기본 항목을 넣는다(`ensure_defaults` — `INSERT … ON CONFLICT DO NOTHING`). 앱은 양식을 읽어야 항목 ID 를 알므로 저장하는 길에서는 부르지 않는다. 기록은 항목을 ID 로만 가리킨다. 공개 조회는 `ensure_defaults` 를 부르지 않는다.
- **기본 칸은 행이 아니다.** 코드의 표(`DEFAULT_FIELDS`)에 있고, 매장이 바꾼 것(이름·끄기·알림장에 보이기)만 `training_field_overrides` 에 둔다. 알림장의 교육 줄을 켜고 끄는 것이 곧 이 `report_visible` 이다 — 알림장 설정(`ReportSettings`)은 바꾸지 않는다.
- 기본 칸 코드: `program`·`goal`·`activities`·`reactions`·`tension`·`stopped`·`note`·`next_plan`·`homework`. `program` 은 끌 수 없고, `note`·`next_plan` 은 알림장에 켤 수 없다(422).
- 목록 하나에 항목은 60개까지(끈 것 포함, 지운 것 제외) — 설계에 없는 상한이다.
- 그날 전체 긴장 정도를 "상황 가운데 가장 큰 수로 채우는 것"은 앱의 일이다. 서버는 받은 값을 그대로 둔다.
- 프로그램 이름을 비우면 NULL 로 두고, 보여 줄 때 `교육 N`(그 아이의 프로그램을 ID 순으로 센 차례)을 만든다. 익명화도 이름을 NULL 로 한다.
- 회차 = 그 프로그램에 이어진 교육 부분을 가진 방문을 (시작 시각, ID) 순으로 센 차례. 기록은 시작한 방문에만 있으므로 취소·노쇼는 저절로 빠진다.
- 검색: 방문의 교육 글은 문서 하나(`training_note`, 원본 ID 는 방문 — 목표·교육 메모·다음에 할 것·집에서 해 볼 것·매장 글 칸의 값을 줄바꿈으로 이은 글), 프로그램은 문서 하나(`program_note`, 원본 ID 는 프로그램 — 이름·목표·시작할 때의 상태·끝낸 까닭). 대상(scope) `program` 을 더하고 `visit` 의 원본 구현이 둘 다 답한다.
- 메뉴 고치기의 `is_training` 은 보내지 않으면 지금 값을 둔다(리뷰 주소와 같은 `kept` 방식).
- 교육 부분을 여는 화면이 미리 채울 것은 `GET /visits/{visit_id}/training-draft` 하나로 준다.
- 프로그램을 끝내고 다시 여는 것은 `PUT` 하나의 `ended` 칸으로 한다(경로를 따로 두지 않는다).

---

### Task 1: 엔티티·기본 양식·규칙 (순수 함수)

**Files:**
- Create: `backend/apps/visit/domain/entities/training.py`, `backend/apps/visit/domain/services/training_form.py`, `backend/apps/visit/domain/services/training_rules.py`
- Modify: `backend/apps/visit/domain/entities/visit_record.py`, `backend/apps/visit/domain/value_objects/record_input.py`, `backend/apps/visit/domain/entities/menu.py`, `backend/apps/visit/domain/errors.py`, `backend/apps/visit/adapter/inbound/api/error_map.py`
- Test: `backend/apps/visit/tests/domain/test_training_form.py`, `backend/apps/visit/tests/domain/test_training_rules.py`, `backend/apps/visit/tests/adapter/test_report_error_map.py`(코드 표가 있는 자리)

**Interfaces:**
- Produces (모두 frozen dataclass, `training.py`):
  - `ACTIVITY = "activity"`, `SITUATION = "situation"`, `LISTS = (ACTIVITY, SITUATION)`; `GROOMING = "grooming"`, `TRAINING = "training"`, `SECTIONS`; `FIELD_KINDS = ("text", "number", "check")`.
  - `TrainingOption(id: int, list: str, code: str | None, label: str, position: int, hidden: bool, removed: bool)`
  - `Reaction(option_id: int, level: int)`
  - `TrainingRecord(program_id: int | None, goal: str | None, activity_ids: tuple[int, ...], reactions: tuple[Reaction, ...], tension: int | None, stopped: bool, note: str | None, next_plan: str | None, homework: str | None)`
  - `RecordField(id: int, section: str, label: str, kind: str, unit: str | None, report_visible: bool, position: int, removed: bool)`
  - `FieldValue(field_id: int, text: str | None = None, number: Decimal | None = None, checked: bool | None = None)`
  - `FieldSetting(code: str, label: str | None, hidden: bool, report_visible: bool)` — `label` None 이면 기본 이름.
  - `TrainingProgram(id: int, shop_id: int, customer_id: int, pet_id: int, name: str | None, goal: str | None, background: str | None, started_on: date, ended_on: date | None, end_note: str | None, baseline: tuple[Reaction, ...], version: int)` — `active` 프로퍼티(`ended_on is None`).
  - `Session(visit_id: int, starts_at: datetime, training: TrainingRecord)`
  - `Progress(option_id: int, first: int, now: int | None)`
  - `VisitRecord.training: TrainingRecord | None = None`, `VisitRecord.field_values: tuple[FieldValue, ...] = ()`(맨 뒤 칸). `RecordInput` 도 같은 두 칸(기본값 같음). `Menu.is_training: bool = False`(맨 뒤).
- Produces (`training_form.py`):
  - `LEVELS: tuple[Level, ...]` — `Level(value: int, name: str, text: str)` 여섯, 글은 설계 5절 표 그대로. `level_name(value: int) -> str`.
  - `DEFAULT_OPTIONS: dict[str, tuple[tuple[str, str], ...]]` — `activity`: `("mat","매트")`,`("tub","욕조")`,`("touch","터치 둔감화")`,`("sound","도구 소리")`,`("play","놀이")`,`("nosework","노즈워크")`,`("rest","쉬는 시간")`; `situation`: `("bath","목욕")`,`("towel","수건")`,`("dry","드라이")`,`("brush","빗질")`,`("clipper","클리퍼")`,`("scissors","가위")`,`("face","얼굴")`,`("ears","귀")`,`("paws","발")`,`("nails","발톱")`.
  - `DEFAULT_FIELDS: tuple[FieldDefault, ...]` — `FieldDefault(code, label, hideable, report_default, reportable)`, 이 순서와 값: `program/프로그램/False/True/True`, `goal/오늘의 목표/True/True/True`, `activities/한 것/True/True/True`, `reactions/상황별 긴장 정도/True/False/True`, `tension/긴장 정도/True/False/True`, `stopped/멈춤/True/False/True`, `note/교육 메모/True/False/False`, `next_plan/다음에 할 것/True/False/False`, `homework/집에서 해 볼 것/True/True/True`.
  - `merged_settings(overrides: Iterable[FieldSetting]) -> tuple[FieldSetting, ...]` — `DEFAULT_FIELDS` 순서로 아홉 개, 바꾼 것만 덮는다.
  - `label_of(setting: FieldSetting) -> str` — 바꾼 이름 또는 기본 이름.
  - `check_field_settings(settings: Sequence[FieldSetting]) -> None` — 모르는 코드·겹친 코드·30자 넘는 이름·끌 수 없는 칸을 끔·켤 수 없는 칸을 알림장에 켬 → `VisitInputError`.
  - `check_option(label: str, existing: int) -> None`(30자, 목록 하나에 60개), `check_field(section: str, kind: str, label: str, unit: str | None, existing: int) -> None`(부분마다 20개, 단위는 `number` 일 때만·10자).
- Produces (`training_rules.py`):
  - `check_training(visit: Visit, training: TrainingRecord) -> None` — 아이 없는 방문이면 `TrainingWithoutPetError`; 한 것·상황 20 넘음, 겹친 항목 ID, 0~5 밖 → `VisitInputError`.
  - `check_field_values(fields: Mapping[int, RecordField], values: Sequence[FieldValue], has_training: bool) -> None` — 없는 칸은 `TrainingRefError`; 겹친 칸·종류와 맞지 않는 값(글 칸에 수 등)·둘 이상 채운 값 → `VisitInputError`. 교육 부분의 칸인데 `has_training` 이 거짓이면 `VisitInputError`.
  - `session_numbers(sessions: Sequence[Session]) -> dict[int, int]` — `{visit_id: 회차}`, (starts_at, visit_id) 순으로 1 부터.
  - `first_and_now(baseline: Sequence[Reaction], sessions: Sequence[Session]) -> tuple[Progress, ...]` — 상황마다: 처음 = 처음 긴장 정도, 없으면 그 상황이 처음 적힌 회차의 값. 지금 = 가장 최근 회차의 값. 값이 하나뿐이면 `now=None`. 처음에 적힌 차례대로.
  - `program_title(name: str | None, order: int) -> str` — 이름 또는 `f"교육 {order}"`.
  - `report_lines(training: TrainingRecord, settings: Sequence[FieldSetting]) -> frozenset[str]` — 알림장에 나갈 기본 칸 코드(끄지 않았고, 알림장에 켰고, 값이 비지 않은 것. `stopped` 는 True 일 때만, `tension` 은 None 이 아닐 때, `program` 은 `program_id` 가 있을 때).
  - `training_text(training: TrainingRecord | None, texts: Sequence[str]) -> str | None` — 검색 글. 목표·교육 메모·다음에 할 것·집에서 해 볼 것·`texts`(매장 글 칸의 값)를 공백 뗀 뒤 줄바꿈으로 잇는다. 비면 None.
  - `program_text(program: TrainingProgram) -> str | None` — 이름·목표·시작할 때의 상태·끝낸 까닭.
- Produces (오류, `errors.py` + `error_map.py`): `TrainingWithoutPetError`(code `TRAINING_WITHOUT_PET`, 422, "보호자만의 방문에는 교육 기록을 적을 수 없습니다."), `TrainingRefError`(`TRAINING_REF_INVALID`, 422, "고른 프로그램·항목·칸을 찾을 수 없습니다. 다시 불러와 주세요."), `ProgramNotFoundError`(`PROGRAM_NOT_FOUND`, 404), `ProgramVersionConflictError`(`PROGRAM_VERSION_CONFLICT`, 409, "다른 기기가 먼저 프로그램을 바꿨습니다. 다시 불러와 주세요."), `TrainingOptionNotFoundError`(`TRAINING_OPTION_NOT_FOUND`, 404), `RecordFieldNotFoundError`(`RECORD_FIELD_NOT_FOUND`, 404).

- [ ] **Step 1: 실패하는 테스트를 쓴다**
  - `test_training_form.py`: `test_단계는_여섯이고_0은_편안함_5는_공격이다`(`[l.name for l in LEVELS] == ["편안함","살짝 긴장","긴장","많이 긴장","심함","공격"]`), `test_기본_칸은_아홉이고_바꾼_것만_덮는다`(`merged_settings([FieldSetting("tension","FAS",False,True)])` → 다섯째가 그것, 나머지는 기본값), `test_프로그램은_끌_수_없고_교육_메모와_다음에_할_것은_알림장에_켤_수_없다`(셋 다 `VisitInputError`), `test_모르는_코드와_겹친_코드는_VISIT_INPUT`, `test_목록_하나에_61번째_항목은_VISIT_INPUT`, `test_부분마다_21번째_칸은_VISIT_INPUT`, `test_단위는_수_칸에만_붙는다`.
  - `test_training_rules.py`: `test_아이_없는_방문의_교육_부분은_TRAINING_WITHOUT_PET`, `test_한_것_21개_상황_21줄_겹친_항목_긴장_6은_VISIT_INPUT`, `test_긴장_0은_받는다`, `test_회차는_시작_시각_순으로_1부터`(visits 12/1·11/24·11/30 → `{a:3, b:1, c:2}`), `test_처음과_지금`: baseline `[목욕 5]`, 회차 `[목욕 4, 드라이 4]`·`[목욕 3]`·`[발 5]` → `(Progress(목욕,5,3), Progress(드라이,4,None), Progress(발,5,None))`, `test_처음_긴장_정도가_없으면_첫_회차의_값이_처음이다`, `test_회차를_하나_빼면_지금이_앞_회차의_값이_된다`(Review Focus 4), `test_칸_값은_종류와_맞아야_한다`, `test_없는_칸은_TRAINING_REF_INVALID`, `test_교육_부분이_없는데_교육_칸의_값이_오면_VISIT_INPUT`, `test_알림장에_나갈_줄`(목표·집에서 해 볼 것만 적고 기본 설정 → `{"goal","homework"}`; tension 0 에 `tension` 을 켜면 `"tension"` 포함 — Review Focus 5; stopped False 는 켜도 없음), `test_검색_글은_빈_칸을_빼고_잇는다`, `test_프로그램_이름이_없으면_교육_N`.
- [ ] **Step 2: 실패를 확인한다** — `docker compose run --rm --no-deps backend pytest apps/visit/tests/domain/test_training_form.py apps/visit/tests/domain/test_training_rules.py -q -p no:cacheprovider` → import 실패.
- [ ] **Step 3: 구현한다** — 위 Interfaces. 엔티티에 더한 칸은 기본값을 가져 지금의 생성 코드가 그대로 돈다.
- [ ] **Step 4: 통과를 확인한다** — 같은 명령, 그리고 visit 단위 전체 → 통과.
- [ ] **Step 5: 커밋** — `git commit -m "feat(backend): ⑰ 교육 기록의 엔티티·기본 양식·규칙(긴장 정도 0~5, 회차, 처음과 지금)"`

### Task 2: 표와 ORM (0027)

**Files:**
- Create: `backend/alembic/versions/0027_training_record.py`, `backend/apps/visit/adapter/outbound/orm/training_orm.py`
- Modify: `backend/apps/visit/adapter/outbound/orm/visit_orm.py`(`ServiceMenuOrm.is_training`), `backend/apps/visit/adapter/outbound/orm/__init__.py`(새 ORM 을 싣는 자리가 있으면), `backend/apps/search/domain/entities/search_document.py`, `backend/apps/search/adapter/outbound/orm/search_orm.py`(제약은 상수에서 나온다), `backend/apps/hub/app/dtos/search_events.py`
- Test: `backend/tests/test_schema_drift.py`(고치지 않고 돌린다), `backend/tests/integration/test_search_schema.py`

**Interfaces:**
- Produces (표 — 제약 이름은 `ck_<표>_<칸>`):
  - `service_menus.is_training boolean NOT NULL DEFAULT false`
  - `training_options(id bigint PK, shop_id bigint NOT NULL, list varchar(10) NOT NULL CHECK IN ('activity','situation'), code varchar(20), label varchar(30) NOT NULL, position smallint NOT NULL, hidden boolean NOT NULL DEFAULT false, removed_at timestamptz)`, 색인 `ix_training_options_shop_id`, 부분 유일 색인 `uq_training_options_shop_list_code(shop_id, list, code) WHERE code IS NOT NULL`
  - `training_field_overrides(shop_id bigint, code varchar(20), label varchar(30), hidden boolean NOT NULL, report_visible boolean NOT NULL, PK (shop_id, code))`
  - `record_fields(id bigint PK, shop_id bigint NOT NULL, section varchar(10) NOT NULL CHECK IN ('grooming','training'), label varchar(30) NOT NULL, kind varchar(10) NOT NULL CHECK IN ('text','number','check'), unit varchar(10), report_visible boolean NOT NULL DEFAULT false, position smallint NOT NULL, removed_at timestamptz)`, 색인 `ix_record_fields_shop_id`
  - `training_programs(id bigint PK, shop_id bigint NOT NULL, customer_id bigint NOT NULL, pet_id bigint NOT NULL, name varchar(50), goal varchar(500), background varchar(2000), started_on date NOT NULL, ended_on date, end_note varchar(200), version integer NOT NULL DEFAULT 1, created_by_member_id bigint NOT NULL, created_at·updated_at timestamptz NOT NULL DEFAULT now())`, 색인 `ix_training_programs_shop_pet(shop_id, pet_id)`·`ix_training_programs_shop_customer(shop_id, customer_id)`
  - `training_program_reactions(program_id bigint FK training_programs ON DELETE CASCADE, option_id bigint FK training_options, level smallint NOT NULL CHECK BETWEEN 0 AND 5, PK (program_id, option_id))`
  - `visit_training_records(visit_id bigint PK FK visit_records(visit_id) ON DELETE CASCADE, program_id bigint FK training_programs ON DELETE SET NULL, goal varchar(300), tension smallint CHECK (tension IS NULL OR tension BETWEEN 0 AND 5), stopped boolean NOT NULL DEFAULT false, note varchar(1000), next_plan varchar(300), homework varchar(500))`, 색인 `ix_visit_training_records_program_id`
  - `visit_training_activities(visit_id bigint FK visit_training_records ON DELETE CASCADE, option_id bigint FK training_options, PK 둘)`
  - `visit_training_reactions(visit_id bigint FK visit_training_records ON DELETE CASCADE, option_id bigint FK training_options, level smallint NOT NULL CHECK BETWEEN 0 AND 5, PK (visit_id, option_id))`
  - `visit_record_field_values(visit_id bigint FK visit_records(visit_id) ON DELETE CASCADE, field_id bigint FK record_fields, text_value varchar(200), number_value numeric(6,1), bool_value boolean, PK (visit_id, field_id))`
  - `search_documents` 의 `ck_search_documents_kind` 에 `training_note`·`program_note`, `search_jobs` 의 `ck_search_jobs_scope` 에 `program` 을 더한다(제약을 지우고 다시 만든다, downgrade 는 그 글 종류·대상의 줄을 지운 뒤 되돌린다).
- Produces (상수): `search_document.VISIT_KINDS = ("care_note", "internal_note", "visit_memo", "training_note")`, `KINDS = VISIT_KINDS + ("pet_memo", "condition_note", "customer_memo", "program_note")`, `SCOPES = ("visit", "pet", "customer", "program")`; `search_events.SEARCH_SCOPES` 도 같은 넷.
- ORM 클래스 이름: `TrainingOptionOrm`, `TrainingFieldOverrideOrm`, `RecordFieldOrm`, `TrainingProgramOrm`, `TrainingProgramReactionOrm`, `VisitTrainingRecordOrm`, `VisitTrainingActivityOrm`, `VisitTrainingReactionOrm`, `VisitRecordFieldValueOrm`.

- [ ] **Step 1: 실패하는 테스트를 쓴다** — `test_search_schema.py` 에 `test_교육_글_종류와_프로그램_대상을_받는다`(kind `training_note`·`program_note` 문서와 scope `program` 줄이 들어가고, kind `xx` 는 제약에 걸린다).
- [ ] **Step 2: 실패를 확인한다** — `docker compose run --rm backend pytest tests/integration/test_search_schema.py -q -p no:cacheprovider -m integration` → 제약 위반으로 실패.
- [ ] **Step 3: 구현한다** — 마이그레이션(0025 의 모양을 따른다)·ORM·상수. `docker compose run --rm backend alembic upgrade head`.
- [ ] **Step 4: 통과를 확인한다** — 같은 명령과 `docker compose run --rm backend pytest tests/test_schema_drift.py -q -p no:cacheprovider` → 통과. `alembic downgrade -1` 뒤 `upgrade head` 가 된다. search 단위 전체 통과(`targets` 는 Task 7 이 고친다 — 여기서는 `program` 필터가 없어도 지금 테스트가 통과한다).
- [ ] **Step 5: 커밋** — `git commit -m "feat(backend): ⑰ 교육 기록의 표(0027) — 항목·기본 칸 설정·매장 칸·프로그램·기록의 교육 부분, 검색 글 종류와 대상"`

### Task 3: 양식 — 목록·기본 칸 설정·매장 칸, 메뉴의 교육 표시

**Files:**
- Create: `backend/apps/visit/app/ports/output/training_form_repository.py`, `backend/apps/visit/adapter/outbound/pg/training_form_pg_repository.py`, `backend/apps/visit/adapter/outbound/mappers/training_mapper.py`, 슬라이스 여덟(각각 `app/ports/input/<이름>_use_case.py`·`app/dtos/<이름>_dto.py`·`app/use_cases/<이름>_interactor.py`·`adapter/inbound/api/schemas/<이름>_schema.py`·`adapter/inbound/api/v1/<이름>_router.py`·`dependencies/<이름>_provider.py`): `get_training_form`, `update_training_fields`, `add_training_option`, `update_training_option`, `remove_training_option`, `add_record_field`, `update_record_field`, `remove_record_field`
- Modify: `backend/apps/visit/dependencies/visit_wiring.py`(`build_training_form_repository`), `backend/main.py`(라우터 여덟), 메뉴 쪽 — `app/ports/output/menu_repository.py`·`adapter/outbound/pg/menu_pg_repository.py`·`adapter/outbound/mappers`(메뉴 매퍼)·`app/dtos/create_menu_dto.py`·`update_menu_dto.py`·`menu_view_dto.py`·`app/use_cases/create_menu_interactor.py`·`update_menu_interactor.py`·`adapter/inbound/api/schemas/create_menu_schema.py`·`update_menu_schema.py`·메뉴 응답 스키마, `backend/apps/visit/tests/helpers/fakes.py`(`FakeTrainingForm`, `FakeMenus`)
- Test: `backend/apps/visit/tests/adapter/test_training_form_pg_repository.py`, `backend/apps/visit/tests/app/use_cases/test_training_form_interactors.py`, `backend/apps/visit/tests/adapter/test_training_form_routers.py`, `test_update_menu_router.py`, `test_menu_pg_repository.py`

**Interfaces:**
- Consumes: Task 1 의 엔티티·`training_form` 함수, Task 2 의 표.
- Produces (`TrainingFormRepository`):
  - `ensure_defaults(ctx) -> None` — 기본 항목 가운데 없는 것만 넣는다(코드로 가린다). 두 번 불러도 같다.
  - `list_options(ctx) -> list[TrainingOption]`(지운 것 제외, (list, position, id) 순), `options_by_ids(ctx, ids: Sequence[int]) -> dict[int, TrainingOption]`(지운 것도, 다른 매장 것은 없다)
  - `add_option(ctx, list: str, label: str) -> TrainingOption`(맨 뒤), `update_option(ctx, option_id: int, label: str, position: int, hidden: bool) -> TrainingOption`, `remove_option(ctx, option_id: int, now: datetime) -> None` — 없거나 다른 매장이면 `TrainingOptionNotFoundError`.
  - `field_overrides(ctx) -> list[FieldSetting]`, `replace_field_overrides(ctx, settings: Sequence[FieldSetting]) -> None`(통째로 바꾼다)
  - `list_fields(ctx) -> list[RecordField]`(지운 것 제외, (section, position, id) 순), `fields_by_ids(ctx, ids) -> dict[int, RecordField]`(지운 것도), `add_field(ctx, section, label, kind, unit, report_visible) -> RecordField`, `update_field(ctx, field_id, label, unit, report_visible, position) -> RecordField`, `remove_field(ctx, field_id, now) -> None` — 없으면 `RecordFieldNotFoundError`.
- Produces (경로, 모두 `/v1/shops/{shop_id}` 아래):
  - `GET /training-form` (get_shop_context) → `{levels: [{value, name, text}], fields: [{code, label, default_label, hidden, hideable, report_visible, reportable}], options: {activity: [{id, code, label, position, hidden}], situation: […]}, record_fields: {grooming: [{id, label, kind, unit, report_visible, position}], training: […]}}`. 읽기 전에 `ensure_defaults`.
  - `PUT /training-form/fields` (shop:update) 본문 `{fields: [{code, label: str|null, hidden, report_visible}]}`(9개까지) → 위의 `fields`. `check_field_settings` 뒤 통째로 바꾼다. 보내지 않은 코드는 기본값으로 돌아간다.
  - `POST /training-options` (**record:write**) `{list, label}` → 항목 201. `PUT /training-options/{option_id}` (shop:update) `{label, position 0~999, hidden}` → 항목. `DELETE /training-options/{option_id}` (shop:update) → 204 — 기본 항목(`code` 있음)이면 `VisitInputError("기본 항목은 지울 수 없고 끌 수 있습니다.")`.
  - `POST /record-fields` (shop:update) `{section, kind, label, unit: str|null, report_visible: bool = false}` → 칸 201. `PUT /record-fields/{field_id}` `{label, unit, report_visible, position}`(종류·부분은 바꾸지 못한다 — 칸이 없다). `DELETE /record-fields/{field_id}` → 204.
  - 메뉴: `create`·`update` 요청과 응답에 `is_training: bool`. 고치기는 보내지 않으면 지금 값. `MenuRepository.create(ctx, name, default_duration_minutes, price, is_training: bool = False)`, `update(…, price, is_training: bool | None = None)`(None 이면 그대로). `MenuView.is_training`.
- 글 칸(`label`·`unit`)은 `reject_control_chars` 를 거친다(`schemas/text_validators.py`).

- [ ] **Step 1: 실패하는 테스트를 쓴다**
  - 저장소: `test_ensure_defaults_는_기본_항목_17개를_넣고_두_번_불러도_17개다`, `test_다른_매장의_항목과_칸은_보이지_않고_고치면_NOT_FOUND`, `test_지운_항목은_목록에_없고_ID_로는_읽힌다`, `test_기본_칸_설정은_통째로_바뀐다`, `test_칸은_부분과_순서대로_읽힌다`.
  - 인터랙터: `test_양식을_처음_읽으면_기본_항목이_생긴다`, `test_기본_칸_이름을_바꾸면_label_과_default_label_이_다르다`(`tension` → "FAS", `default_label == "긴장 정도"`), `test_프로그램을_끄면_VISIT_INPUT`, `test_기본_항목은_지우지_못하고_끌_수는_있다`, `test_목록_61번째는_VISIT_INPUT`, `test_수_칸에_단위를_붙인다`("쉬는 시간"/number/"분"), `test_교육_부분_21번째_칸은_VISIT_INPUT`.
  - 라우터: `test_항목_더하기는_직원도_된다`(role staff → 201), `test_항목_끄기와_칸_만들기는_직원이_못_한다`(403), `test_양식은_멤버가_읽고_칸을_고정한다`(키 집합), `test_제어_문자가_든_이름은_422`.
  - 메뉴: `test_is_training_을_보내지_않으면_지금_값을_둔다`, `test_교육_메뉴로_만들고_읽는다`.
- [ ] **Step 2: 실패를 확인한다** — `docker compose run --rm backend pytest apps/visit/tests -q -p no:cacheprovider -k "training_form or menu"` → 실패.
- [ ] **Step 3: 구현한다** — 위 Interfaces. 슬라이스의 모양은 `get_report_settings`·`update_report_settings` 를 따른다. 라우터는 `main.py` 의 visit 묶음에 싣는다.
- [ ] **Step 4: 통과를 확인한다** — 같은 명령, visit 단위 전체, `lint-imports` → 통과. `test_fakes_are_ports` 통과.
- [ ] **Step 5: 커밋** — `git commit -m "feat(backend): ⑰ 기록 양식 — 한 것·상황 목록, 기본 칸의 이름·끄기·알림장에 보이기, 매장 칸, 메뉴의 교육 표시"`

### Task 4: 기록 저장·읽기에 교육 부분과 매장 칸의 값

**Files:**
- Modify: `backend/apps/visit/adapter/outbound/pg/visit_record_pg_repository.py`, `backend/apps/visit/adapter/outbound/mappers/visit_record_mapper.py`, `backend/apps/visit/app/use_cases/put_visit_record_interactor.py`, `backend/apps/visit/dependencies/put_visit_record_provider.py`, `backend/apps/visit/adapter/inbound/api/schemas/put_visit_record_schema.py`, `backend/apps/visit/app/dtos/record_view_dto.py`, `backend/apps/visit/adapter/inbound/api/schemas/record_view_schema.py`, `backend/apps/visit/app/services/record_reader.py`와 그것을 부르는 곳(`describe_record(` 를 grep — 기록 쓰기·덧붙이기·방문 상세), `backend/apps/visit/tests/helpers/fakes.py`(`FakeRecords`)·`builders.py`
- Test: `backend/apps/visit/tests/adapter/test_visit_record_pg_repository.py`, `backend/apps/visit/tests/app/use_cases/test_put_visit_record_interactor.py`, `backend/apps/visit/tests/adapter/test_put_visit_record_router.py`, `backend/tests/integration/test_visit_record_wiring.py`

**Interfaces:**
- Consumes: Task 1 `check_training`·`check_field_values`, Task 3 `TrainingFormRepository.options_by_ids`·`fields_by_ids`.
- Produces:
  - 요청 칸(`PutVisitRecordRequestSchema`): `training: TrainingInput | None = None`, `field_values: list[FieldValueInput] = []`(40개까지, 칸 ID 겹치면 422).
    - `TrainingInput`: `program_id: EntityId | None = None`, `goal`(300)·`note`(1000)·`next_plan`(300)·`homework`(500) — 지금의 `Note` 처럼 공백을 떼고 제어 문자를 막는다(목표·다음에 할 것은 줄바꿈도 막는다), `activity_ids: list[EntityId]`(20), `reactions: list[{option_id: EntityId, level: StrictInt 0~5}]`(20), `tension: StrictInt 0~5 | None = None`, `stopped: StrictBool = False`.
    - `FieldValueInput`: `field_id: EntityId`, `text: str(200) | None = None`, `number: Decimal(ge 0, le 99999, 소수 한 자리, allow_inf_nan=False) | None = None`, `checked: StrictBool | None = None`. 빈 글은 None 으로 한다.
  - 응답 칸(`RecordSchema`·`RecordView`): `training: TrainingView | None`, `field_values: list[FieldValueView]`.
    - `TrainingView(program_id: int | None, program_title: str | None, session_no: int | None, goal, activities: list[OptionView], reactions: list[ReactionView], tension: int | None, stopped: bool, note, next_plan, homework)`; `OptionView(id, label)`; `ReactionView(option_id, label, level)`; `FieldValueView(field_id, section, label, kind, unit, text, number, checked)`.
    - `program_title`·`session_no` 는 Task 5 가 채운다 — 이 과제에서는 None 이다.
  - `VisitRecordRepository.save`·`get`·`list_many` 가 `VisitRecord.training`·`field_values` 를 쓰고 읽는다(하위 표는 통째로 바꾼다. `training` 이 None 이면 `visit_training_records` 줄을 지운다).
  - `PutVisitRecordInteractor(..., form: TrainingFormRepository)`(키워드). `describe_record(ctx, record, menus, library, form)`.
- 규칙(잠근 뒤): `check_training(visit, wanted.training)` → 고른 항목(`activity_ids` 는 `activity` 목록, `reactions` 는 `situation` 목록)과 칸이 이 매장의 것인지(`options_by_ids`·`fields_by_ids` — **끈 것·지운 것도 받는다**), 아니면 `TrainingRefError` → `check_field_values`. `program_id` 의 확인은 Task 5 가 더한다.

- [ ] **Step 1: 실패하는 테스트를 쓴다**
  - 저장소: `test_교육_부분과_칸_값을_저장하고_읽는다`, `test_training_이_None_이면_교육_부분_줄이_지워진다`, `test_기록을_지우면_교육_부분과_칸_값도_지워진다`(CASCADE), `test_긴장_0과_체크_false_는_None_이_아니다`(Review Focus 5).
  - 인터랙터: `test_교육_부분을_함께_저장한다`, `test_칸을_하나도_적지_않은_교육_부분도_있는_것이다`(`saved.training is not None`), `test_training_을_빼면_교육_부분이_지워진다`, `test_아이_없는_방문은_TRAINING_WITHOUT_PET`, `test_다른_매장의_항목이면_TRAINING_REF_INVALID_이고_아무것도_바뀌지_않는다`, `test_상황_자리에_한_것_항목을_넣으면_TRAINING_REF_INVALID`, `test_끄거나_지운_항목과_칸을_쓴_기록을_그대로_다시_저장한다`(Review Focus 1), `test_교육_부분이_있어도_버전은_하나다`(버전이 다르면 409, 교육 부분도 그대로), `test_교육만_적은_저장에_금액_권한이_필요하지_않다`.
  - 라우터: `test_training_과_field_values_를_명령으로_옮긴다`, `test_긴장_6_한_것_21개_NaN_수는_422`, `test_training_이_없는_예전_본문은_지금처럼`.
  - 통합: `test_교육_부분을_저장하고_방문_상세로_읽는다`.
- [ ] **Step 2: 실패를 확인한다** — `docker compose run --rm backend pytest apps/visit/tests -q -p no:cacheprovider -k "record"` → 실패.
- [ ] **Step 3: 구현한다** — 위 규칙대로. 읽기는 방문 수와 상관없이 하위 표마다 질의 하나(`_assemble` 의 방식).
- [ ] **Step 4: 통과를 확인한다** — 같은 명령, 단위 전체, 통합(`-k record`) → 통과.
- [ ] **Step 5: 커밋** — `git commit -m "feat(backend): ⑰ 기록에 교육 부분과 매장 칸의 값 — 열려 있으면 저장, 버전은 하나"`

### Task 5: 프로그램 — 만들기·잇기·처음과 지금·미리 채울 것

**Files:**
- Create: `backend/apps/visit/app/ports/output/training_program_repository.py`, `backend/apps/visit/adapter/outbound/pg/training_program_pg_repository.py`, `backend/apps/visit/app/services/program_reader.py`, 슬라이스 여섯: `list_pet_programs`, `create_program`, `get_program`, `update_program`, `delete_program`, `get_training_draft`
- Modify: `backend/apps/visit/dependencies/visit_wiring.py`(`build_training_program_repository`), `backend/main.py`(`get_training_draft_router` 는 `get_visit_router` **앞**), `backend/apps/visit/app/use_cases/put_visit_record_interactor.py`·프로바이더(프로그램 확인과 `program_title`·`session_no`), `backend/apps/visit/app/services/record_reader.py`, `backend/apps/visit/tests/helpers/fakes.py`(`FakePrograms`)
- Test: `backend/apps/visit/tests/adapter/test_training_program_pg_repository.py`, `backend/apps/visit/tests/app/use_cases/test_program_interactors.py`, `test_get_training_draft_interactor.py`, `test_put_visit_record_interactor.py`, `backend/apps/visit/tests/adapter/test_program_routers.py`, `backend/tests/integration/test_training_program_wiring.py`

**Interfaces:**
- Consumes: Task 1 `session_numbers`·`first_and_now`·`program_title`, Task 3 `options_by_ids`, Task 4 의 교육 부분.
- Produces (`TrainingProgramRepository`):
  - `get(ctx, program_id) -> TrainingProgram`(없으면 `ProgramNotFoundError`), `lock(ctx, program_id) -> TrainingProgram`(FOR UPDATE), `list_for_pet(ctx, pet_id) -> list[TrainingProgram]`(ID 순), `create(ctx, pet_id, customer_id, name, goal, background, started_on, baseline, member_id) -> TrainingProgram`, `save(ctx, program: TrainingProgram) -> TrainingProgram`(처음 긴장 정도는 통째로 바꾼다), `delete(ctx, program_id) -> None`
  - `sessions(ctx, program_ids: Sequence[int]) -> dict[int, list[Session]]`((starts_at, visit_id) 순), `unlinked_sessions(ctx, pet_id) -> list[Session]`(그 아이의, 프로그램에 잇지 않은 교육 부분), `attach(ctx, program_id, visit_ids: Sequence[int]) -> None`, `recent_sessions(ctx, pet_id, before: datetime, limit: int) -> list[Session]`(늦은 것부터)
- Produces (경로):
  - `GET /pets/{pet_id}/training-programs` (get_shop_context) → `{programs: [{id, title, active, started_on, ended_on, session_count, last_session_on}], unlinked_count}`. 진행 중이 앞, 그 안에서 최근에 만든 것부터.
  - `POST /pets/{pet_id}/training-programs` (record:write) `{name: str(50)|null, goal: str(500)|null, background: str(2000)|null, started_on: date|null, baseline: [{option_id, level}](20), attach_past: bool = true}` → 201 상세. 아이가 이 매장의 아이가 아니면 404 `PROGRAM_NOT_FOUND`(`CustomerDirectoryPort.briefs` 로 확인 — 목록 읽기도 같다). 31번째면 `VisitInputError("한 아이에 프로그램은 30개까지 만들 수 있습니다.")`. `started_on` 이 없으면 매장 시간대의 오늘. `attach_past` 면 잇지 않은 교육 부분을 모두 잇는다.
  - `GET /training-programs/{program_id}` (get_shop_context) → `{id, pet_id, title, name, goal, background, started_on, ended_on, end_note, active, version, baseline: [{option_id, label, level}], progress: [{option_id, label, first, now}], sessions: [{visit_id, session_no, date, activities: [label], tension, stopped, note_head}]}` — `sessions` 는 최근 것부터, `note_head` 는 교육 메모의 앞 80자, `date` 는 매장 시간대.
  - `PUT /training-programs/{program_id}` (record:write) `{version, name, goal, background, started_on, baseline, ended: bool, end_note: str(200)|null}` → 상세. 버전이 다르면 409. `ended` 가 참이 되면 `ended_on` = 오늘(이미 끝났으면 그대로), 거짓이 되면 `ended_on`·`end_note` 를 비운다.
  - `DELETE /training-programs/{program_id}` (record:delete) → 204. 이어진 기록은 남고 이음만 풀린다(FK SET NULL).
  - `GET /visits/{visit_id}/training-draft` (get_shop_context) → `{programs: [{id, title, next_session_no}](진행 중만), program_id: int|null, goal: str|null, activity_ids: [int], situation_ids: [int]}` — `program_id` 는 진행 중이 하나일 때 그것. `goal` 은 그 프로그램(없으면 그 아이)의 이 방문보다 앞선 가장 최근 교육 부분의 `next_plan`. `activity_ids`·`situation_ids` 는 그 회차에 고른 것. 아이 없는 방문이면 전부 비어 있다.
- 기록 쪽에 더하는 것: `PutVisitRecordInteractor(..., programs: TrainingProgramRepository)`. `training.program_id` 가 있으면 — 이 매장·이 아이의 프로그램이어야 하고(아니면 `TrainingRefError`), 끝낸 프로그램은 **지금 기록이 이미 그 프로그램에 이어져 있을 때만** 받는다(새로 잇기는 `TrainingRefError`). 프로그램 행을 방문 행 **뒤에** 잠근다. `describe_record(ctx, record, menus, library, form, programs)` 가 `program_title`·`session_no` 를 채운다(`program_reader.session_info(ctx, record, programs) -> tuple[str | None, int | None]`).
- 프로그램을 쓰는 길은 모두 `lock_family(ctx, customer_id, ())` → `lock(program_id)`(만들기는 고객 행만) 순서이고, 끝에 `SearchSourceChanged(ctx, "program", program.id)` 를 낸다(지우기도).

- [ ] **Step 1: 실패하는 테스트를 쓴다**
  - 저장소: `test_프로그램과_처음_긴장_정도를_만들고_읽는다`, `test_다른_매장의_프로그램은_PROGRAM_NOT_FOUND`, `test_회차는_시작_시각_순으로_읽힌다`, `test_프로그램을_지우면_기록은_남고_이음만_풀린다`, `test_잇지_않은_교육_부분만_잇는다`.
  - 인터랙터: `test_이름_없이_만들면_교육_1`, `test_만들_때_지난_교육_기록을_잇는다`와 `test_attach_past_가_거짓이면_잇지_않는다`, `test_31번째는_VISIT_INPUT`, `test_상세에_처음과_지금이_있다`(baseline 목욕 5, 회차 목욕 4·3 → `{"first": 5, "now": 3}`), `test_기록을_지우면_회차가_다시_매겨진다`(Review Focus 4 — 회차 셋 가운데 둘째의 기록을 지우면 셋째가 `session_no == 2`), `test_끝내면_ended_on_이_오늘이고_다시_열면_비워진다`, `test_버전이_다르면_PROGRAM_VERSION_CONFLICT`, `test_쓰기마다_program_검색_이벤트를_낸다`, journal 에서 `lock_family` < `lock_program`.
  - 기록: `test_다른_아이의_프로그램이면_TRAINING_REF_INVALID`, `test_지운_프로그램을_가리키면_TRAINING_REF_INVALID_이고_기록은_그대로다`·`test_끝낸_프로그램은_이미_이어진_기록에서만_받는다`(Review Focus 3), `test_저장한_응답에_프로그램_제목과_회차가_있다`.
  - 초안: `test_진행_중이_하나면_그것을_고르고_지난_다음에_할_것이_목표가_된다`, `test_진행_중이_둘이면_고르지_않는다`, `test_지난_회차에_고른_항목을_준다`, `test_아이_없는_방문은_빈_초안`, `test_이_방문보다_뒤의_회차는_보지_않는다`.
  - 라우터: `test_프로그램_지우기는_record_delete_가_있어야_한다`, `test_상세의_칸을_고정한다`, `test_다른_매장의_아이면_404`.
  - 통합: `test_프로그램을_만들고_회차_둘을_적고_처음과_지금을_읽는다`.
- [ ] **Step 2: 실패를 확인한다** — `docker compose run --rm backend pytest apps/visit/tests -q -p no:cacheprovider -k "program or training_draft or put_visit_record"` → 실패.
- [ ] **Step 3: 구현한다** — 위 Interfaces. 상세의 조립은 `program_reader.describe_program(ctx, program, order, sessions, form) -> ProgramView` 한 곳이 한다.
- [ ] **Step 4: 통과를 확인한다** — 같은 명령, 단위 전체, 통합(`-k "program or record"`), `lint-imports` → 통과.
- [ ] **Step 5: 커밋** — `git commit -m "feat(backend): ⑰ 아이별 프로그램 — 회차 잇기, 처음과 지금, 교육 부분을 열 때 미리 채울 것"`

### Task 6: 알림장의 교육 부분

**Files:**
- Modify: `backend/apps/visit/app/dtos/report_view_dto.py`, `backend/apps/visit/app/services/report_reader.py`와 그것을 부르는 넷(`read_public_report_interactor.py`·`read_guardian_report_interactor.py`·`send_visit_report_interactor.py`·`get_visit_report_interactor.py`)과 그 프로바이더, `backend/apps/visit/adapter/inbound/api/schemas/public_report_schema.py`, `report_view_schema.py`(매장의 미리보기), `backend/apps/visit/domain/services/report_rules.py`(`check_not_empty`)
- Test: `backend/apps/visit/tests/app/services/test_report_reader.py`, `backend/apps/visit/tests/app/use_cases/test_send_visit_report_interactor.py`, `test_read_public_report_interactor.py`, `backend/apps/visit/tests/adapter/test_read_public_report_router.py`, `backend/tests/integration/test_visit_report_schema.py`·`test_public_report_wiring.py`

**Interfaces:**
- Consumes: Task 1 `report_lines`·`label_of`·`level_name`·`merged_settings`·`program_title`, Task 3 `field_overrides`·`options_by_ids`·`fields_by_ids`, Task 5 `session_info`.
- Produces:
  - `ReportView.training: ReportTrainingView | None = None`, `ReportView.extras: tuple[ReportExtraView, ...] = ()`(미용 부분의 매장 칸 가운데 `알림장에 보이기`를 켠 것, 값이 있는 것만).
  - `ReportTrainingView(program: str | None, goal: ReportLineView | None, activities: ReportListView | None, homework: ReportLineView | None, tension: ReportLevelView | None, reactions: ReportReactionsView | None, stopped: ReportLineView | None, extras: tuple[ReportExtraView, ...])` — `program` 은 `"입질 없는 미용 · 4회차"`. `ReportLineView(label: str, text: str)`, `ReportListView(label, items: tuple[str, ...])`, `ReportLevelView(label, level: int, name: str)`, `ReportReactionsView(label, items: tuple[ReportReactionView(label, level, name), ...])`, `ReportExtraView(label: str, value: str)` — 수는 단위를 붙인 글(`"10분"`), 체크는 `"예"`/`"아니오"`. `stopped` 의 `text` 는 `"아이가 싫어해서 멈췄어요"`.
  - 나갈 줄이 하나도 없으면 `training` 은 None 이다. `label` 은 매장이 바꾼 이름이다.
  - 공개 응답(`PublicReportSchema`): `training: PublicTrainingSchema | None = None`, `extras: list[PublicExtraSchema] | None = None` — 칸을 하나하나 적는다(`_Public` 을 잇는다). **없는 줄은 null 이 아니라 칸이 없다**(`body` 의 `exclude` — 지금의 리뷰 줄과 같은 방식). `training` 자체가 없으면 `training` 칸이 없고, `extras` 가 비면 `extras` 칸이 없다.
  - `describe_report(..., form: TrainingFormRepository, programs: TrainingProgramRepository, …)`. 미리보기(`include_hidden=True`)도 같은 줄을 보인다 — 끈 줄을 미리보기에 보이지 않는다.
  - `check_not_empty(record, hidden_ids, has_training_lines: bool)` — 사진도 케어 메모도 없어도 `has_training_lines` 면 통과. 부르는 쪽(`send_visit_report_interactor`)이 `bool(report_lines(...))` 또는 보이는 매장 칸이 있는지로 넘긴다.

- [ ] **Step 1: 실패하는 테스트를 쓴다**
  - 조립: `test_기본_설정이면_프로그램_목표_한_것_집에서_해_볼_것만_나간다`(tension·reactions·stopped 는 None), `test_교육_메모와_다음에_할_것은_어떤_설정으로도_없다`(뷰의 어느 칸에도 그 글이 없다 — `repr(view)` 에 글이 없음을 확인), `test_긴장_정도를_켜면_0도_나간다`(`ReportLevelView("긴장 정도", 0, "편안함")` — Review Focus 5), `test_바꾼_이름으로_나간다`("FAS"), `test_비운_칸은_줄째_없다`, `test_끈_칸은_알림장에_켜_있어도_없다`, `test_교육_부분이_없으면_training_은_None`, `test_매장_칸은_보이기를_켠_것만_단위와_함께`("쉬는 시간 10분"), `test_지운_항목의_이름도_그대로_나간다`.
  - 보내기: `test_사진과_케어_메모가_없어도_교육_줄이_있으면_보낸다`, `test_교육_줄을_전부_끄면_REPORT_EMPTY`(Review Focus 2).
  - 공개 응답: `test_공개_응답의_교육_칸을_고정한다`(키 집합 — `training` 아래는 `program·goal·activities·homework·extras` 만), `test_공개_응답에_내부_칸의_이름이_없다`(본문 JSON 글에 `note`·`next_plan`·`background`·`baseline` 키가 없다), `test_교육_부분이_없는_알림장의_본문은_지금과_같다`(키 집합이 지금과 같다).
  - 통합: `test_보호자의_지난_알림장도_교육_부분을_같은_모양으로_받는다`.
- [ ] **Step 2: 실패를 확인한다** — `docker compose run --rm backend pytest apps/visit/tests -q -p no:cacheprovider -k "report"` → 실패.
- [ ] **Step 3: 구현한다** — 위 Interfaces.
- [ ] **Step 4: 통과를 확인한다** — 같은 명령, 단위 전체, 통합(`-k report`) → 통과.
- [ ] **Step 5: 커밋** — `git commit -m "feat(backend): ⑰ 알림장의 교육 부분 — 매장이 켠 줄만, 내부 칸은 나가지 않는다"`

### Task 7: 검색·익명화·반려동물 삭제

**Files:**
- Modify: `backend/apps/visit/app/services/search_documents.py`, `backend/apps/visit/app/use_cases/visit_search_source_interactor.py`·`dependencies/visit_search_source_provider.py`, `backend/apps/search/domain/services/targets.py`, `backend/apps/search/dependencies/indexer_provider.py`(`"program": ports.visit_source(db)`), `backend/apps/search/adapter/inbound/api/schemas/search_records_schema.py`(주석)·`search_myself_interactor.py`(찾는 글 설명), `backend/apps/hub/app/dtos/search_source.py`(주석), `backend/apps/hub/app/ports/search_source_port.py`·`visit_ledger_port.py`(설명), `backend/scripts/reindex_search.py`, `backend/apps/visit/app/use_cases/visit_ledger_interactor.py`·`dependencies/visit_ledger_provider.py`, `backend/apps/visit/app/ports/output/visit_record_repository.py`·`training_program_repository.py`와 두 pg 구현·가짜
- Test: `backend/apps/visit/tests/app/use_cases/test_visit_search_source_interactor.py`, `test_visit_ledger_interactor.py`, `backend/apps/search/tests/domain/test_targets.py`(있는 자리), `backend/tests/test_rebuild_customer_search.py` 옆의 reindex 테스트(있는 자리), `backend/tests/integration/test_search_indexer_wiring.py`

**Interfaces:**
- Consumes: Task 1 `training_text`·`program_text`, Task 5 저장소.
- Produces:
  - `visit_documents(visit, record, timezone, field_texts: Sequence[str] = ()) -> list[SourceDocument]` — 지금의 셋에 `training_note` 하나(글이 있을 때만). `field_texts` 는 그 기록의 매장 **글** 칸 값.
  - `VisitSearchSourceInteractor.documents` 가 scope `program` 도 답한다 — `SourceDocument(kind="program_note", source_id=program.id, customer_id, pet_id, visit_id=None, happened_on=None, body=…)`. 없는 프로그램·빈 글이면 빈 목록.
  - `targets._FILTERS["program"] = TargetFilter(by_source=("program_note",), by_pet=())`.
  - `reindex_search.py`: `_SOURCES["program"] = "SELECT p.shop_id, p.id FROM training_programs p"`, 고아 정리 쪽에 `program_note`, `visit` 쪽 kind 목록에 `training_note`, 끝의 안내 글에 프로그램 수.
  - `VisitRecordRepository.clear_notes` 가 교육 부분의 글 넷과 매장 칸의 `text_value` 도 비운다(수·체크·고른 항목은 남긴다). `TrainingProgramRepository.clear_texts(ctx, customer_id) -> None`(이름·목표·시작할 때의 상태·끝낸 까닭), `pet_has_programs(ctx, pet_id) -> bool`.
  - `VisitLedgerInteractor(..., programs: TrainingProgramRepository)`: `clear_customer_memos` 가 `programs.clear_texts` 를 부르고, `pet_has_visits` 가 `방문이 있다 or 프로그램이 있다` 를 돌려준다.
- 검색 결과 줄: `program_note` 는 방문이 없으므로 지금 규칙대로 `open_pet_id = pet_id` 다 — `search_records_interactor` 는 고치지 않는다.

- [ ] **Step 1: 실패하는 테스트를 쓴다**
  - `test_교육_글은_training_note_하나로_나온다`(목표·메모가 줄바꿈으로 이어진 `body`), `test_교육_글이_없으면_training_note_가_없다`, `test_매장_글_칸의_값도_든다`, `test_program_대상은_program_note_를_준다`와 `test_다른_매장의_프로그램은_빈_목록`, `test_targets_program_은_원본_ID_로_묶는다`.
  - `test_익명화는_교육_글과_프로그램_글을_비우고_수는_남긴다`(tension·reactions 그대로), `test_프로그램만_있는_아이도_pet_has_visits_가_참이다`.
  - 통합: `test_프로그램을_고치면_색인기가_program_note_를_다시_쓴다`, `test_익명화_뒤에는_교육_글이_검색되지_않는다`.
- [ ] **Step 2: 실패를 확인한다** — `docker compose run --rm backend pytest apps/visit/tests apps/search/tests -q -p no:cacheprovider -k "search_source or ledger or targets"` → 실패.
- [ ] **Step 3: 구현한다** — 위 Interfaces.
- [ ] **Step 4: 통과를 확인한다** — 같은 명령, 단위 전체, 통합(`-k "search or ledger"`), `lint-imports`, `tests/test_hub_port_binding.py` → 통과.
- [ ] **Step 5: 커밋** — `git commit -m "feat(backend): ⑰ 교육 글·프로그램 글의 검색, 익명화에서 비우기, 프로그램이 있는 아이의 삭제 막기"`

### Task 8: 흐름 스크립트·`myself`·문서

**Files:**
- Create: `backend/scripts/check_training_flow.sh`, `_docs/decisions/020-training-record.md`
- Modify: `backend/apps/visit/app/use_cases/visit_myself_interactor.py`, `backend/apps/visit/_docs/CLAUDE.md`, `CLAUDE.md`(잠금 순서에 "방문 행 → 프로그램 행" 한 줄, 검색 이벤트 문장에 프로그램 쓰기, 명령어 표에 흐름 스크립트), `_docs/architecture.md`(visit 의 표 목록이 있으면), `backend/tests/test_print_routes.py`(경로 수를 세는 자리가 있으면)
- Test: `backend/apps/visit/tests/app/use_cases/`의 myself 테스트, `backend/apps/visit/tests/adapter/test_visit_myself_router.py`

**Interfaces:**
- Consumes: 앞 과제의 경로 전부.
- Produces: `check_training_flow.sh` — `check_revisit_flow.sh` 의 모양(dev 스택, 가짜 로그인, 줄마다 `ok`/`FAIL`, 끝에 `N/N`)으로 다음을 센다.
  1. 양식을 읽으면 기본 항목 17개·기본 칸 9개·단계 6개
  2. 교육 메뉴가 아닌 방문에 교육 부분을 실어 저장 → 읽힌다
  3. 프로그램을 이름 없이 만든다 → `교육 1`, 지난 교육 기록 1개가 이어져 1회차
  4. 둘째 방문에 초안을 읽는다 → 목표가 지난 `다음에 할 것`
  5. 회차 둘 뒤의 `처음 → 지금`을 손계산과 견준다(목욕 5 → 3)
  6. 알림장에 교육 부분이 있고 `note`·`next_plan` 이 없다
  7. `긴장 정도`를 알림장에 켜면 줄이 생기고 이름을 "FAS"로 바꾸면 그 이름으로 나간다
  8. 사진·케어 메모가 없는 교육 방문의 알림장을 보낸다 → 200, 교육 줄을 다 끄면 422 `REPORT_EMPTY`
  9. 수 칸 "쉬는 시간(분)"을 만들고 값을 적는다 → 알림장에 보이기를 켜면 "쉬는 시간 10분"
  10. 직원이 항목을 더한다 → 201, 직원이 항목을 끈다 → 403
  11. 교육 메모의 낱말로 검색 → 그 방문이 걸린다, 프로그램의 시작할 때의 상태로 검색 → 그 아이가 걸린다
  12. 다른 매장의 프로그램 ID 로 저장 → 422 `TRAINING_REF_INVALID`, 다른 매장에서 프로그램 읽기 → 404
  13. 프로그램을 지운다 → 기록은 남고 회차가 없다
  14. 고객을 익명화 → 교육 글이 검색되지 않고, 긴장 정도의 수는 남아 있다
- `myself`: 새 경로 열넷과 규칙(열려 있으면 저장, 회차는 세는 값, 알림장에 나가지 않는 칸, 권한)을 적는다.
- 결정 기록 `020`: Rulings 절의 내용과 실행에서 달라진 것.

- [ ] **Step 1: 실패하는 테스트를 쓴다** — `test_myself_에_교육_기록의_경로와_규칙이_있다`(경로 문자열 열넷이 INTRO 에 있다).
- [ ] **Step 2: 실패를 확인한다** — `docker compose run --rm --no-deps backend pytest apps/visit/tests -q -p no:cacheprovider -k myself` → 실패.
- [ ] **Step 3: 구현한다** — `myself`·흐름 스크립트·문서.
- [ ] **Step 4: 통과를 확인한다** — 단위 전체, 통합 전체, `lint-imports`, 라우트 표(새 경로 열넷이 권한과 함께 보이고 로그인 없는 경로는 늘지 않았다), `docker compose up -d` 뒤 `bash ../backend/scripts/check_training_flow.sh` → `14/14`. 지금의 흐름 스크립트 가운데 기록·알림장·검색에 닿는 셋(`check_report_flow.sh`·`check_search_flow.sh`·`check_visit_flow.sh`)도 그대로 통과한다.
- [ ] **Step 5: 커밋** — `git commit -m "test(backend): ⑰ 교육 기록 흐름 스크립트(14/14), myself, 결정 기록 020·문서"`
