from datetime import datetime, timedelta, timezone

from customer.app.dtos.customer_search_dto import SearchPage
from customer.app.dtos.list_customers_dto import ListCustomersQuery
from customer.app.use_cases.list_customers_interactor import ListCustomersInteractor
from customer.domain.entities.pet import PetCondition
from customer.domain.services.search_terms import SearchWord
from customer.tests.helpers.fakes import FakeLedger, FakeLibrary, FakeSearch, family, today
from customer.tests.helpers.profiles import ctx
from hub.app.dtos.resting import NO_REST, RestingFacts


def _query(**overrides):
    fields = dict(ctx=ctx(), q="5678 콩", sort="name", include_passed=False, cursor="abc", hide_resting=False)
    fields.update(overrides)
    return ListCustomersQuery(**fields)


def _setup():
    journal, customers, pets, _, _ = family()
    kim = customers.seed(name="김민지", phone="01012345678")
    park = customers.seed(name="박서준", phone="0212345678")
    pets.seed(kim.id, "콩이", conditions=[PetCondition("allergy", "알레르기", None, None)])
    pets.seed(kim.id, "별이", passed_away=True)
    pets.seed(park.id, "보리")
    search = FakeSearch(journal, SearchPage(customer_ids=[park.id, kim.id], next_cursor="next"), pet_count=2)
    return kim, park, search, ListCustomersInteractor(customers, pets, search, FakeLedger(journal), FakeLibrary(), today)


async def test_검색_순서대로_가족_카드를_만들고_번호는_가린다():
    kim, park, search, interactor = _setup()
    view = await interactor.list_customers(_query())
    assert [(c.customer_id, c.name, c.phone_masked) for c in view.items] == [
        (park.id, "박서준", "02-12··-5678"), (kim.id, "김민지", "010-12··-5678"),
    ]
    assert [(p.name, p.age_label, p.has_conditions) for p in view.items[1].pets] == [("콩이", "5살", True)]
    assert (view.next_cursor, view.pet_count) == ("next", 2)
    _, request = search.requests[0]
    assert request.words == (SearchWord("last4", "5678"), SearchWord("text", "콩"))
    assert (request.sort, request.include_passed, request.cursor, request.limit) == ("name", False, "abc", 30)


async def test_무지개다리를_포함하면_카드에도_보인다():
    kim, _, _, interactor = _setup()
    view = await interactor.list_customers(_query(include_passed=True))
    card = next(c for c in view.items if c.customer_id == kim.id)
    assert [(p.name, p.passed_away) for p in card.pets] == [("콩이", False), ("별이", True)]


async def test_검색_줄에_있어도_원본에_없는_가족은_빼고_원본을_따른다():
    journal, customers, pets, _, _ = family()
    kim = customers.seed()
    pets.seed(kim.id)
    search = FakeSearch(journal, SearchPage(customer_ids=[999, kim.id], next_cursor=None))
    view = await ListCustomersInteractor(customers, pets, search, FakeLedger(journal), FakeLibrary(),
                                         today).list_customers(_query())
    assert [c.customer_id for c in view.items] == [kim.id]


async def test_반려동물_줄마다_프로필_사진을_페이지_한_번에_묻는다():
    journal, customers, pets, _, _ = family()
    kim, park = customers.seed(), customers.seed(name="박서준", phone="0212345678")
    kong, bori = pets.seed(kim.id, "콩이"), pets.seed(park.id, "보리")
    ledger, library = FakeLedger(journal), FakeLibrary()
    ledger.covers, library.ready = {kong.id: 51}, {51}
    search = FakeSearch(journal, SearchPage(customer_ids=[kim.id, park.id], next_cursor=None))
    view = await ListCustomersInteractor(customers, pets, search, ledger, library, today).list_customers(_query())
    assert [(p.name, p.photo) for c in view.items for p in c.pets] == [("콩이", "t/51"), ("보리", None)]
    assert [e for e in journal if e[0] == "latest_covers"] == [("latest_covers", sorted([kong.id, bori.id]))]


# ---- 쉬는 아이(hide_resting) ----

LONG_AGO = datetime(2025, 1, 1, tzinfo=timezone.utc)
SINCE = datetime(2026, 3, 22, tzinfo=timezone(timedelta(hours=9)))


def _resting_setup(*, rest=None):
    """가족 하나: 아이 둘(방문 있음 · 저절로 쉼). 둘 다 SINCE 보다 먼저 등록했다."""
    journal, customers, pets, _, _ = family()
    kim = customers.seed(name="김민지", phone="01012345678")
    active = pets.seed(kim.id, "콩이", created_at=LONG_AGO)
    resting = pets.seed(kim.id, "별이", created_at=LONG_AGO)
    ledger = FakeLedger(journal)
    ledger.rest = rest or RestingFacts(since=SINCE, months=6, active_pet_ids=frozenset({active.id}))
    search = FakeSearch(journal, SearchPage(customer_ids=[kim.id], next_cursor=None), pet_count=2)
    interactor = ListCustomersInteractor(customers, pets, search, ledger, FakeLibrary(), today)
    return journal, kim, active, resting, search, interactor


async def test_hide_resting_이_없으면_지금과_같고_resting_만_더해진다():
    journal, _, active, resting, search, interactor = _resting_setup()
    view = await interactor.list_customers(_query(q=None))
    assert [p.pet_id for p in view.items[0].pets] == [active.id, resting.id]
    assert [p.resting for p in view.items[0].pets] == [False, True]
    assert view.pet_count == 2
    assert ("resting", (active.id, resting.id)) in journal   # 그 쪽의 아이들만 묻는다
    assert search.requests[0][1].rest is None                # 검색은 거르지 않는다
    assert search.requests[1][3] is None


async def test_hide_resting_이면_쉬는_아이가_카드와_수에서_빠진다():
    journal, _, active, resting, search, interactor = _resting_setup()
    view = await interactor.list_customers(_query(q=None, hide_resting=True))
    assert [p.pet_id for p in view.items[0].pets] == [active.id]
    assert [p.resting for p in view.items[0].pets] == [False]
    assert ("resting", None) in journal                      # 매장 전체를 한 번 묻는다
    assert [e for e in journal if e[0] == "resting"] == [("resting", None)]
    assert search.requests[0][1].rest.months == 6            # 검색과 수 세기가 같은 사실을 받는다
    assert search.requests[1][3] is search.requests[0][1].rest


async def test_검색어가_있으면_hide_resting_을_적용하지_않는다():
    journal, _, active, resting, search, interactor = _resting_setup()
    view = await interactor.list_customers(_query(q="콩", hide_resting=True))
    assert [(p.pet_id, p.resting) for p in view.items[0].pets] == [(active.id, False), (resting.id, True)]
    assert search.requests[0][1].rest is None
    assert [e for e in journal if e[0] == "resting"] == [("resting", (active.id, resting.id))]


async def test_include_passed_면_hide_resting_을_적용하지_않는다():
    journal, _, active, resting, search, interactor = _resting_setup()
    view = await interactor.list_customers(_query(q=None, hide_resting=True, include_passed=True))
    assert [p.pet_id for p in view.items[0].pets] == [active.id, resting.id]
    assert search.requests[0][1].rest is None


async def test_직접_쉬게_둔_아이는_resting_이_참이다():
    journal, customers, pets, _, _ = family()
    kim = customers.seed()
    gone = pets.seed(kim.id, "별이", passed_away=True)
    ledger = FakeLedger(journal)   # 자동 전환은 꺼져 있다(NO_REST)
    search = FakeSearch(journal, SearchPage(customer_ids=[kim.id], next_cursor=None))
    view = await ListCustomersInteractor(customers, pets, search, ledger, FakeLibrary(), today).list_customers(
        _query(q=None, include_passed=True))
    assert [(p.pet_id, p.passed_away, p.resting) for p in view.items[0].pets] == [(gone.id, True, True)]


async def test_갓_등록한_아이는_방문이_없어도_쉬는_아이가_아니다():
    journal, customers, pets, _, _ = family()
    kim = customers.seed()
    newbie = pets.seed(kim.id, "새봄", created_at=SINCE + timedelta(days=1))
    ledger = FakeLedger(journal)
    ledger.rest = RestingFacts(since=SINCE, months=6, active_pet_ids=frozenset())
    search = FakeSearch(journal, SearchPage(customer_ids=[kim.id], next_cursor=None), pet_count=1)
    view = await ListCustomersInteractor(customers, pets, search, ledger, FakeLibrary(), today).list_customers(
        _query(q=None, hide_resting=True))
    assert [(p.pet_id, p.resting) for p in view.items[0].pets] == [(newbie.id, False)]


async def test_자동_전환이_꺼져_있으면_아무도_쉬지_않는다():
    journal, kim, active, resting, search, interactor = _resting_setup(rest=NO_REST)
    view = await interactor.list_customers(_query(q=None, hide_resting=True))
    assert [(p.pet_id, p.resting) for p in view.items[0].pets] == [(active.id, False), (resting.id, False)]
