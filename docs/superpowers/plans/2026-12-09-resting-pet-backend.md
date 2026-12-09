# 쉬는 아이 — 백엔드 Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** 매장이 정한 기간 동안 방문도 예약도 없는 아이를 읽을 때 "쉬는 아이"로 세어 고객 목록과 다시 올 때가 된 아이에서 빼고, 사용자에게 가는 문구의 "무지개다리"를 "쉬는 아이"로 바꾼다.

**Architecture:** 저장하는 상태를 더하지 않는다. visit 스포크가 허브 포트 `VisitLedgerPort.resting` 으로 "기준일 0시와, 그 뒤에 시작하는 방문이 있는 아이 ID 들"을 한 번에 내주고, customer 스포크의 목록 쿼리와 반려동물 상세가 그것으로 센다. 직접 쉬게 둔 아이는 지금의 `pets.passed_away_at` 그대로다. 기간과 켜고 끄기는 `visit_shop_settings`(다시 올 때 설정)의 두 칸이다.

**Tech Stack:** Python 3.13 · FastAPI · SQLAlchemy 2 asyncio · Alembic(지금 head `0027`) · pytest. 명령은 전부 `infra/` 에서 docker compose 로 돈다.

**Spec:** `docs/superpowers/specs/2026-12-09-resting-pet-design.md`

## Global Constraints

- 모든 글(주석·문서·테스트 이름·커밋 메시지)은 한국어다. 커밋 끝에 `Co-Authored-By: Claude Fable 5.2 <noreply@anthropic.com>`. `git add` 는 경로를 적는다(`git add -A` 금지, 루트의 `.claude/` 는 건드리지 않는다). 푸시하지 않는다.
- **이름은 바꾸지 않는다**: `passed_away`·`passed_away_at`·`include_passed`·경로 `/passed-away`·오류 코드 `PET_PASSED_AWAY`·`PET_HAS_VISITS`, 코드의 주석·테스트 이름의 "무지개다리". 바꾸는 것은 사용자에게 가는 문구(오류 메시지·소개 글)뿐이다.
- **예전 앱의 호출은 응답이 한 글자도 달라지지 않는다**: `hide_resting` 을 보내지 않은 `GET /customers` 는 지금과 같은 가족·아이·`pet_count` 를 준다(응답에 `resting` 칸이 더해지는 것만 다르다).
- 저절로 쉬는 아이의 예약·프로그램·동의서·문진표를 막지 않는다. 막는 것은 `passed_away_at` 이 있는 아이뿐이다(지금 그대로).
- 세는 것은 방문뿐이다: 상태가 `reserved`·`in_progress`·`completed`(`COUNTED_STATUSES`)이고 `starts_at` 이 기준일 0시(매장 시간대) **이후(같으면 포함)** 인 방문. `canceled`·`no_show` 는 세지 않는다. 등록한 날은 `pets.created_at` 이다.
- 기준일 = 매장 시간대의 오늘에서 달력의 달로 N개월을 뺀 날(그 날짜가 없으면 그 달의 말일). 처음 값 `auto_rest=True`, `rest_after_months=6`, 범위 1~12.
- 스포크끼리 import 하지 않는다. customer 는 visit 의 표를 읽지 않는다. 새 경로는 없다. 잠금 순서·공개 경로 목록은 건드리지 않는다.
- 질의 수는 아이 수와 상관없이 고정이다. 아이 ID 들은 배열 인자 하나로 싣는다.
- 볼륨 삭제·`docker compose down -v`·DB 를 비우는 명령은 하지 않는다. 비밀값·`.env*` 를 출력하지 않는다.
- 작업 트리에는 커밋하지 않은 변경(직접 쉬게 둔 아이의 프로그램 만들기 막기 — `create_program_interactor.py`·`program_pet.py`·`errors.py`·`error_map.py`·테스트 둘·문서 셋)이 있다. 실행 전에 한 커밋으로 올려 둔다(Task 0).

## Review Focus

1. **`hide_resting` 없는 호출** — 저절로 쉬는 아이가 있어도 가족·아이·`pet_count` 가 지금과 같다(Task 3).
2. **매장 시간대의 경계** — 기준일 당일 0시(KST)에 시작한 방문은 UTC 로는 전날이지만 "이후"로 센다. 그 1초 전은 세지 않는다(Task 2).
3. **달 말일** — 8월 31일에서 6개월을 빼면 2월 말일, 3월 31일에서 1개월을 빼면 2월 말일(Task 1).
4. **섞인 가족** — 쉬는 아이와 쉬지 않는 아이가 한 가족이면 가족은 나오고 쉬는 아이만 카드와 `pet_count` 에서 빠진다. 모두 쉬면 가족이 빠진다. 검색어가 있으면 모두 나온다(Task 3).
5. **갓 등록한 아이·다른 매장** — 방문이 없어도 등록한 날이 기준일 이후면 쉬는 아이가 아니다. 다른 매장의 방문으로 우리 아이가 깨어나지 않는다(Task 2·3).

## Rulings (계획 때 정한 것)

- `hide_resting` 은 `include_passed=false` 이고 검색어가 없을 때만 적용한다. `include_passed=true` 와 함께 오면 무시한다(설계는 이 조합을 말하지 않는다 — 앱은 그렇게 보내지 않는다).
- `resting` 은 목록의 아이, `GET /pets/{pet_id}` 의 그 아이와 형제 줄에만 정확하다. 쓰기의 응답(표시·되돌리기·수정이 돌려주는 상세)은 포트를 부르지 않고 `resting = passed_away` 를 준다 — 앱은 쓰기 뒤에 상세를 다시 읽는다.
- `REVISIT_WITHIN_DAYS`(365)는 어댑터에서 도메인(`visit/domain/services/resting.py`)으로 옮기고, 후보 쿼리는 날짜를 인자로 받는다.

---

### Task 0: 미리 해 둔 변경을 커밋한다

- [ ] 브랜치 `fix/training-passed-away-pet` 에서 `feat/resting-pet` 을 만든다(`git checkout -b feat/resting-pet`).
- [ ] `git status --short` 의 수정 파일 아홉(위 Global Constraints 의 목록)과 설계·계획 문서 둘을 경로로 `git add` 하고 두 커밋으로 올린다: `feat(backend): ⑰ 직접 쉬게 둔 아이에게는 교육 프로그램을 만들 수 없다(422 PET_PASSED_AWAY)` / `docs: 쉬는 아이 설계와 백엔드 계획`.
- [ ] `docker compose run --rm --no-deps backend pytest apps tests -q -p no:cacheprovider -m "not integration and not network"` → `3042 passed`.

### Task 1: 설정 두 칸과 기준일

**Files:**
- Modify: `backend/apps/visit/domain/value_objects/revisit_settings.py`, `backend/apps/visit/domain/services/revisit_rules.py`
- Create: `backend/apps/visit/domain/services/resting.py`, `backend/alembic/versions/0028_resting_pet.py`
- Modify: `backend/apps/visit/adapter/outbound/orm/visit_orm.py`(`VisitShopSettingsOrm`), `backend/apps/visit/adapter/outbound/pg/revisit_settings_pg_repository.py`, `backend/apps/visit/adapter/inbound/api/schemas/revisit_settings_schema.py`
- Test: `backend/apps/visit/tests/domain/test_resting.py`(새로), `backend/apps/visit/tests/domain/test_revisit_rules.py`, 다시 올 때 설정의 스키마·라우터·인터랙터 테스트(있는 파일에 더한다), `backend/tests/integration/test_revisit_wiring.py`

**Interfaces — Produces:**
- `RevisitSettings` 의 끝에 두 칸: `auto_rest: bool = True`, `rest_after_months: int = 6`. `REST_MONTHS_RANGE = (1, 12)`.
- `visit/domain/services/resting.py`:
  - `REVISIT_WITHIN_DAYS = 365`
  - `rest_cutoff(today: date, settings: RevisitSettings) -> date | None` — 꺼져 있으면 None.
  - `revisit_earliest(today: date, settings: RevisitSettings) -> date` — `rest_cutoff(...)` 가 있으면 그것, 없으면 `today - 365일`.
- 응답·요청 스키마에 `auto_rest`(StrictBool)·`rest_after_months`(StrictInt). 요청은 지금 규칙대로 보낸 칸만 바뀐다.

- [ ] **Step 1: 실패하는 테스트를 쓴다** (`test_resting.py`)

```python
def test_기준일은_달력의_달로_뺀다():
    s = RevisitSettings(rest_after_months=6)
    assert rest_cutoff(date(2026, 12, 9), s) == date(2026, 6, 9)
    assert rest_cutoff(date(2026, 8, 31), s) == date(2026, 2, 28)          # 없는 날짜는 그 달의 말일
    assert rest_cutoff(date(2026, 3, 31), RevisitSettings(rest_after_months=1)) == date(2026, 2, 28)
    assert rest_cutoff(date(2026, 3, 9), RevisitSettings(rest_after_months=12)) == date(2025, 3, 9)

def test_자동_전환을_끄면_기준일이_없고_다시_올_때는_한_해다():
    off = RevisitSettings(auto_rest=False)
    assert rest_cutoff(date(2026, 12, 9), off) is None
    assert revisit_earliest(date(2026, 12, 9), off) == date(2025, 12, 9)
    assert revisit_earliest(date(2026, 12, 9), RevisitSettings()) == date(2026, 6, 9)
```

`test_revisit_rules.py` 에: `rest_after_months` 가 0·13 이면 `VisitInputError`, 1·12 는 통과. 스키마 테스트에: `{"rest_after_months": 3}` 만 보내면 `changes()` 가 그 칸 하나, `{"auto_rest": false}` 도 같다. 통합 테스트에: 처음 GET 이 `auto_rest: true, rest_after_months: 6`, PUT `{"rest_after_months": 3}` 뒤 GET 이 3 이고 다른 칸은 그대로, 13 은 422.

- [ ] **Step 2: 돌려서 실패를 본다** — `docker compose run --rm --no-deps backend pytest apps/visit/tests/domain/test_resting.py -q -p no:cacheprovider` → ImportError.
- [ ] **Step 3: 구현한다.** 달 빼기는 표준 라이브러리로(`calendar.monthrange`) — `sales_period.py` 의 `_same_day` 와 같은 식. 마이그레이션 `0028`(Revises `0027`): `auto_rest` Boolean NOT NULL 기본 true, `rest_after_months` SmallInteger NOT NULL 기본 6, CHECK `ck_visit_shop_settings_rest_after_months`(`BETWEEN 1 AND 12`). ORM 의 CHECK 문자열도 같게. 리포지토리의 `_COLUMNS`·`update` 에 두 칸을 끝에 더한다(`RevisitSettings(*row)` 의 순서).
- [ ] **Step 4: 통과를 본다** — 위 테스트들, `docker compose run --rm backend pytest tests/integration/test_revisit_wiring.py -q -p no:cacheprovider`, 스키마 정합 테스트(ORM ↔ 마이그레이션)가 있으면 그것도.
- [ ] **Step 5: 커밋** — `feat(backend): 쉬는 아이 — 다시 올 때 설정에 자동 전환과 개월 수, 기준일 규칙(0028)`

### Task 2: visit 이 쉬는 아이의 사실을 내주고, 다시 올 때가 된 아이에서 뺀다

**Files:**
- Create: `backend/apps/hub/app/dtos/resting.py`
- Modify: `backend/apps/hub/app/ports/visit_ledger_port.py`, `backend/apps/visit/app/use_cases/visit_ledger_interactor.py`
- Modify: `backend/apps/visit/app/ports/output/visit_history_repository.py`, `backend/apps/visit/adapter/outbound/pg/visit_pg_repository.py`, `backend/apps/visit/app/services/revisit.py`
- Modify(가짜): `backend/apps/visit/tests/helpers/fakes.py`, `backend/apps/customer/tests/helpers/fakes.py`(`FakeLedger`), `VisitLedgerPort` 를 구현하는 다른 가짜가 있으면 그것도
- Test: `backend/apps/visit/tests/app/use_cases/test_visit_ledger_interactor.py`, `backend/apps/visit/tests/adapter/test_visit_pg_repository.py`, `backend/apps/visit/tests/app/use_cases/test_list_revisits_interactor.py`, `backend/tests/integration/test_revisit_wiring.py`

**Interfaces — Consumes:** Task 1 의 `rest_cutoff`·`revisit_earliest`.

**Interfaces — Produces:**

```python
# hub/app/dtos/resting.py
@dataclass(frozen=True)
class RestingFacts:
    """저절로 쉬는 아이를 세는 데 쓰는 사실. visit 이 내주고 customer 가 센다."""
    since: datetime | None            # 기준일 0시(매장 시간대, aware). 자동 전환이 꺼져 있으면 None
    months: int | None                # 매장이 정한 개월 수. 꺼져 있으면 None
    active_pet_ids: frozenset[int]    # since 이후에 시작하는 방문(예약됨·미용 중·완료)이 있는 아이

NO_REST = RestingFacts(since=None, months=None, active_pet_ids=frozenset())
```

- `VisitLedgerPort.resting(self, ctx: ShopContext, pet_ids: Sequence[int] | None = None) -> RestingFacts` — `pet_ids` 가 None 이면 매장 전체, 있으면 그 아이들 가운데서만. 오늘은 구현이 자기 시계로 센다(`pet_revisit` 과 같다).
- `VisitHistoryRepository.pets_active_since(self, ctx: ShopContext, since: datetime, pet_ids: Sequence[int] | None) -> set[int]` — 질의 하나.
- `VisitHistoryRepository.revisit_candidates(self, ctx: ShopContext, earliest: date, since: datetime)` — 첫 인자가 `today` 에서 "마지막 완료 방문의 날이 이 날 이후"인 `earliest` 로 바뀐다. `revisit_board` 가 `revisit_earliest(today, settings)` 를 넘긴다.
- `FakeLedger.rest: RestingFacts = NO_REST`(테스트가 바꿔 끼운다), 부른 인자를 `journal` 에 `("resting", pet_ids)` 로 남긴다.

- [ ] **Step 1: 실패하는 테스트를 쓴다**

`test_visit_ledger_interactor.py`:
```python
async def test_resting_은_기준일_0시와_그_뒤에_방문이_있는_아이를_준다():
    # 오늘 2026-12-09(KST), 기본 6개월 → since == 2026-06-09 00:00 KST
    # 가짜 history.pets_active_since 가 {101} 을 주게 하고, 받은 since·pet_ids 를 단언한다
    facts = await ledger.resting(ctx())
    assert facts == RestingFacts(since=kst(6, 9, 0), months=6, active_pet_ids=frozenset({101}))

async def test_자동_전환이_꺼져_있으면_NO_REST_이고_방문을_읽지_않는다(): ...
async def test_pet_ids_를_주면_그대로_넘긴다(): ...
```

`test_visit_pg_repository.py`(실제 DB): 아이 다섯 — ① 기준일 0시 정각(KST) 완료 방문 ② 그 1초 전 완료 방문만 ③ 기준일 뒤 `canceled`·`no_show` 만 ④ 앞날 `reserved` 만 ⑤ 다른 매장의 기준일 뒤 방문. `pets_active_since(ctx, since, None) == {①, ④}`, `pets_active_since(ctx, since, [②, ④]) == {④}`. `revisit_candidates(ctx, earliest, since)` 는 마지막 완료 방문의 날이 `earliest` 당일이면 들고 하루 앞이면 빠진다.

`test_list_revisits_interactor.py`: 7개월 전 완료 방문만 있는 아이는 `due` 에 없고 5개월 전은 있다. `auto_rest=False` 면 7개월 전도 있다. 통합 테스트에 같은 것을 실제 경로로 한 건(`GET /revisits?bucket=due` 와 수).

- [ ] **Step 2: 실패를 본다.**
- [ ] **Step 3: 구현한다.** `resting` 은 설정을 읽어 `rest_cutoff` 가 None 이면 `NO_REST` 를 돌려주고 방문을 읽지 않는다. `since` 는 `start_of_day(ctx, cutoff)`. `pets_active_since` 는 `shop_id`·`pet_id IS NOT NULL`·`status IN COUNTED_STATUSES`·`starts_at >= since`, `pet_ids` 가 있으면 `pet_id = ANY(:ids)`(배열 인자 하나), `DISTINCT pet_id`.
- [ ] **Step 4: 통과를 본다** — visit 단위 전체, `test_fakes_are_ports`, 통합 `test_revisit_wiring.py`·`test_sales_wiring.py`.
- [ ] **Step 5: 커밋** — `feat(backend): 쉬는 아이 — visit 이 기준일과 방문이 있는 아이를 내주고, 다시 올 때가 된 아이에서 뺀다`

### Task 3: 고객 목록과 반려동물 상세

**Files:**
- Modify: `backend/apps/customer/domain/entities/pet.py`(`created_at: datetime`), 그 매퍼(`customer/adapter/outbound/pg/` 의 `to_pet`)와 테스트 빌더
- Create: `backend/apps/customer/app/services/resting.py`
- Modify: `backend/apps/customer/app/dtos/customer_search_dto.py`, `backend/apps/customer/app/ports/output/customer_search_port.py`, `backend/apps/customer/adapter/outbound/pg/customer_search_pg_adapter.py`
- Modify: `backend/apps/customer/app/dtos/list_customers_dto.py`, `backend/apps/customer/app/use_cases/list_customers_interactor.py`, `backend/apps/customer/adapter/inbound/api/v1/list_customers_router.py`, `backend/apps/customer/adapter/inbound/api/schemas/list_customers_schema.py`
- Modify: `backend/apps/customer/app/dtos/customer_view_dto.py`, `backend/apps/customer/app/services/detail_reader.py`, `backend/apps/customer/app/use_cases/get_pet_interactor.py`, `backend/apps/customer/adapter/inbound/api/schemas/get_pet_schema.py`
- Test: `backend/apps/customer/tests/app/use_cases/test_list_customers_interactor.py`·`test_get_pet_interactor.py`, `backend/apps/customer/tests/adapter/test_customer_search_pg_adapter.py`·`test_list_customers_router.py`·`test_get_pet_router.py`, `backend/tests/integration/test_customer_flow_wiring.py`

**Interfaces — Consumes:** Task 2 의 `RestingFacts`·`NO_REST`·`VisitLedgerPort.resting`.

**Interfaces — Produces:**
- `customer/app/services/resting.py`: `is_resting(pet: Pet, rest: RestingFacts) -> bool` — `pet.passed_away` 이거나, `rest.since` 가 있고 `pet.id not in rest.active_pet_ids` 이고 `pet.created_at < rest.since`.
- `SearchRequest.rest: RestingFacts | None = None`(맨 뒤, None 이면 숨기지 않는다), `CustomerSearchPort.count_pets(ctx, words, include_passed, rest: RestingFacts | None = None)`.
- 어댑터의 "보이는 아이" 조건(가족 거르기와 `count_pets` 가 같은 것을 쓴다): `passed_away_at IS NULL` 그리고 (`rest` 가 없거나 · `rest.since` 가 없거나 · `id = ANY(:active_ids)` · `created_at >= rest.since`).
- `ListCustomersQuery.hide_resting: bool`(라우터 쿼리 `hide_resting: bool = False`), `PetSummaryView.resting: bool`, 목록 응답의 아이에 `resting`.
- `PetDetailView.resting: bool`, `SiblingView.resting: bool`, `PetOverviewView.rest_after_months: int | None`; `read_pet_detail(..., rest: RestingFacts | None = None)` — None 이면 `resting = passed_away`. `GET /pets/{pet_id}` 응답에 `resting`·형제의 `resting`·`rest_after_months`.

- [ ] **Step 1: 실패하는 테스트를 쓴다**

`test_list_customers_interactor.py`:
```python
async def test_hide_resting_이_없으면_지금과_같고_resting_만_더해진다():
    # 가족 1: 아이 101(방문 있음)·102(저절로 쉼). ledger.rest 에 since 와 active={101}
    view = await list_(hide_resting=False)
    assert [p.pet_id for p in view.items[0].pets] == [101, 102]
    assert [p.resting for p in view.items[0].pets] == [False, True]
    assert view.pet_count == 2
    assert ("resting", (101, 102)) in journal          # 그 쪽의 아이들만 묻는다

async def test_hide_resting_이면_쉬는_아이가_카드와_수에서_빠진다():
    view = await list_(hide_resting=True)
    assert [p.pet_id for p in view.items[0].pets] == [101] and view.pet_count == 1
    assert ("resting", None) in journal                # 매장 전체를 한 번 묻는다

async def test_검색어가_있거나_include_passed_면_hide_resting_을_적용하지_않는다(): ...
async def test_직접_쉬게_둔_아이는_resting_이_참이다(): ...
async def test_갓_등록한_아이는_방문이_없어도_쉬는_아이가_아니다(): ...
```

`test_customer_search_pg_adapter.py`(실제 DB): 가족 셋 — ㉮ 아이 둘 중 하나만 active ㉯ 아이 하나, active 아님, 오래전 등록 ㉰ 아이 하나, active 아님, 어제 등록. `rest` 를 주면 `search` 가 ㉮·㉰ 만, `count_pets` 가 2. `rest=None` 이면 셋 다와 4. 다른 매장의 아이 ID 가 `active_pet_ids` 에 있어도 그 매장의 가족은 나오지 않는다. 정렬 셋과 커서가 `rest` 와 함께 돈다(쪽을 넘겨도 빠지거나 겹치지 않는다).

`test_get_pet_interactor.py`: 저절로 쉬는 아이의 상세는 `resting=True`·`passed_away_at=None`·`rest_after_months=6`, 형제의 `resting` 도 맞고, 포트에는 그 아이와 형제의 ID 만 넘긴다. 자동 전환이 꺼져 있으면 `rest_after_months=None`.

통합(`test_customer_flow_wiring.py`): 일곱 달 전 완료 방문만 있는 아이 → `GET /customers` 는 그대로, `GET /customers?hide_resting=true` 에서 가족이 빠지고 `pet_count` 가 준다 → 그 아이에게 예약을 잡으면(막히지 않는다, 201) 다시 나온다 → 설정에서 `auto_rest=false` 로 끄면 예약 없이도 나온다.

- [ ] **Step 2: 실패를 본다.**
- [ ] **Step 3: 구현한다.** 인터랙터: `hiding = query.hide_resting and not query.include_passed and not words`. `hiding` 이면 `rest = await ledger.resting(ctx)` 를 먼저 받아 `SearchRequest(rest=rest)`·`count_pets(..., rest)` 에 넘기고 카드에서 `is_resting` 인 아이를 뺀다. 아니면 쪽을 읽은 뒤 `rest = await ledger.resting(ctx, 그 쪽의 아이 ID 들)` 로 `resting` 만 채운다. 어느 쪽이든 포트는 한 번이다.
- [ ] **Step 4: 통과를 본다** — customer 단위 전체, 통합 `test_customer_flow_wiring.py`·`test_customer_locking.py`, `docker compose run --rm --no-deps backend lint-imports --config .importlinter`.
- [ ] **Step 5: 커밋** — `feat(backend): 쉬는 아이 — 고객 목록의 hide_resting 과 resting, 반려동물 상세의 resting`

### Task 4: 문구·흐름·문서

**Files:**
- Modify(문구): `backend/apps/customer/app/use_cases/customer_directory_interactor.py`(예약), `backend/apps/customer/app/use_cases/issue_intake_form_interactor.py`(문진표), `backend/apps/customer/app/use_cases/delete_pet_interactor.py`(삭제), `backend/apps/visit/app/use_cases/create_program_interactor.py`(프로그램), `backend/apps/visit/tests/helpers/fakes.py`(가짜가 던지는 같은 문구), `customer_myself_interactor.py`·`visit_myself_interactor.py` 의 소개 글
- Modify(흐름): `backend/scripts/check_customer_flow.sh`, `backend/scripts/check_revisit_flow.sh`
- Create: `_docs/decisions/021-resting-pet.md`
- Modify(문서): `backend/apps/customer/_docs/CLAUDE.md`, `backend/apps/visit/_docs/CLAUDE.md`, `_docs/decisions/020-training-record.md`

**정확한 문구(설계 7절):**

| 자리 | 문구 |
|---|---|
| 예약 | `쉬는 아이에게는 예약을 잡을 수 없습니다. 먼저 되돌려 주세요.` |
| 프로그램 | `쉬는 아이에게는 교육 프로그램을 만들 수 없습니다. 먼저 되돌려 주세요.` |
| 문진표 | `쉬는 아이에게는 보낼 수 없습니다. 먼저 되돌려 주세요.` |
| 삭제 | `방문 기록이나 교육 프로그램이 있는 반려동물은 지울 수 없습니다. 쉬는 아이로 두어 주세요.` |

- [ ] **Step 1:** 문구를 단언하는 테스트가 있으면 새 문구로 먼저 고쳐 실패를 본다. 없으면 삭제 문구를 단언하는 테스트 한 건을 `test_delete_pet_interactor` 에 더한다.
- [ ] **Step 2:** 문구를 바꾼다. 소개 글은 화면 이름을 "쉬는 아이로 두기·되돌리기"로 쓰고 경로와 칸 이름(`/passed-away`·`passed_away`)은 그대로라고 한 구절 덧붙인다. `hide_resting`·`resting`·`rest_after_months`·`auto_rest` 를 소개 글에 더한다. `grep -rn "무지개다리" backend/apps --include="*.py" | grep -v "/tests/"` 의 결과 가운데 **문자열 리터럴**(주석·독스트링이 아닌 것)에 "무지개다리"가 남지 않아야 한다.
- [ ] **Step 3: 흐름.** `check_revisit_flow.sh` 에 확인 줄을 더한다 — 일곱 달 전 완료 방문만 있는 아이가 `due` 에 없다 / `hide_resting=true` 목록에 없다 / 예약을 잡으면 목록에 돌아온다 / `auto_rest=false` 면 `due` 에 다시 있다 / 설정을 처음 값으로 되돌린다. `check_customer_flow.sh` 는 출력 라벨의 "무지개다리"를 "쉬는 아이"로 바꾸고 `resting` 이 참인지 한 줄 더한다. 두 스크립트와 `check_visit_flow.sh`·`check_training_flow.sh`·`check_intake_flow.sh` 를 돌려 끝 줄을 본다(실행 중인 backend 가 새 코드를 읽게 `docker compose restart backend`, 마이그레이션은 `docker compose run --rm backend alembic upgrade head`).
- [ ] **Step 4: 문서.** 결정 기록 021(뜻, 직접·저절로의 표, 읽을 때 세는 까닭, 이름을 바꾸지 않은 까닭, `hide_resting` 을 새 쿼리로 둔 까닭, Rulings 셋, 알려진 한계: 쓰기 응답의 `resting` 은 직접만 본다·아이 수가 수천을 넘으면 길 B). 스포크 문서 둘에 한 대목씩. 020 의 "알려진 한계"에 한 줄(아이를 뺀 방문에 남은 교육 부분이 예전 앱의 저장에서 그대로 남는다)과 6번 줄의 문구를 새 말로, `customer/_docs/CLAUDE.md` 의 삭제 규칙 줄에 "교육 프로그램"을 더한다.
- [ ] **Step 5: 전체 확인과 커밋** — 단위 전체, 통합 전체, `lint-imports`, `docker compose run --rm --no-deps auth python scripts/print_routes.py`(경로 수가 그대로다). 커밋 `feat(backend): 쉬는 아이 — 사용자에게 가는 문구, 흐름 스크립트, 결정 기록 021`
