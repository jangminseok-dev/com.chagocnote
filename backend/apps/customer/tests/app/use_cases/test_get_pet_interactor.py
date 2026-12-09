from datetime import datetime, timedelta, timezone

import pytest

from customer.app.dtos.get_pet_dto import GetPetQuery
from customer.app.use_cases.get_pet_interactor import GetPetInteractor
from customer.domain.errors import PetNotFoundError
from customer.tests.helpers.fakes import FakeLedger, FakeLibrary, family, today
from customer.tests.helpers.profiles import ctx
from hub.app.dtos.resting import RestingFacts


async def test_반려동물과_보호자_요약과_같은_보호자의_다른_아이를_돌려준다():
    journal, customers, pets, _, _ = family()
    customer = customers.seed()
    kong = pets.seed(customer.id, "콩이")
    pets.seed(customer.id, "별이", passed_away=True)
    view = await GetPetInteractor(customers, pets, FakeLedger(journal), FakeLibrary(), today).get_pet(
        GetPetQuery(ctx=ctx(), pet_id=kong.id))
    assert (view.detail.pet.name, view.photo) == ("콩이", None)
    assert (view.detail.owner.name, view.detail.owner.phone_masked) == ("김민지", "010-12··-5678")
    assert [(s.name, s.passed_away) for s in view.detail.siblings] == [("별이", True)]


async def test_다른_매장의_반려동물은_404_다():
    journal, customers, pets, _, _ = family()
    pet = pets.seed(customers.seed(shop_id=2).id)
    with pytest.raises(PetNotFoundError):
        await GetPetInteractor(customers, pets, FakeLedger(journal), FakeLibrary(), today).get_pet(
            GetPetQuery(ctx=ctx(shop_id=1), pet_id=pet.id))


async def test_가장_최근_완료_기록의_대표_사진이_프로필_사진이다():
    journal, customers, pets, _, _ = family()
    kong = pets.seed(customers.seed().id, "콩이")
    ledger, library = FakeLedger(journal), FakeLibrary()
    ledger.covers, library.ready = {kong.id: 51}, {51}
    view = await GetPetInteractor(customers, pets, ledger, library, today).get_pet(GetPetQuery(ctx=ctx(), pet_id=kong.id))
    assert view.photo == "t/51"


# ---- 쉬는 아이 ----

LONG_AGO = datetime(2025, 1, 1, tzinfo=timezone.utc)
SINCE = datetime(2026, 3, 22, tzinfo=timezone(timedelta(hours=9)))


async def test_저절로_쉬는_아이의_상세는_resting_이고_직접_쉬게_둔_표시는_없다():
    journal, customers, pets, _, _ = family()
    customer = customers.seed()
    kong = pets.seed(customer.id, "콩이", created_at=LONG_AGO)
    bori = pets.seed(customer.id, "보리", created_at=LONG_AGO)
    ledger = FakeLedger(journal)
    ledger.rest = RestingFacts(since=SINCE, months=6, active_pet_ids=frozenset({bori.id}))
    view = await GetPetInteractor(customers, pets, ledger, FakeLibrary(), today).get_pet(
        GetPetQuery(ctx=ctx(), pet_id=kong.id))
    assert (view.detail.resting, view.detail.pet.passed_away_at, view.rest_after_months) == (True, None, 6)
    assert [(s.pet_id, s.resting) for s in view.detail.siblings] == [(bori.id, False)]
    # 포트에는 그 아이와 형제의 ID 만, 한 번 넘긴다
    assert [e for e in journal if e[0] == "resting"] == [("resting", (kong.id, bori.id))]


async def test_자동_전환이_꺼져_있으면_rest_after_months_가_없고_쉬지_않는다():
    journal, customers, pets, _, _ = family()
    kong = pets.seed(customers.seed().id, "콩이", created_at=LONG_AGO)
    view = await GetPetInteractor(customers, pets, FakeLedger(journal), FakeLibrary(), today).get_pet(
        GetPetQuery(ctx=ctx(), pet_id=kong.id))
    assert (view.detail.resting, view.rest_after_months) == (False, None)


async def test_직접_쉬게_둔_아이는_resting_이고_형제의_resting_도_맞다():
    journal, customers, pets, _, _ = family()
    customer = customers.seed()
    gone = pets.seed(customer.id, "별이", passed_away=True)
    pets.seed(customer.id, "콩이")
    view = await GetPetInteractor(customers, pets, FakeLedger(journal), FakeLibrary(), today).get_pet(
        GetPetQuery(ctx=ctx(), pet_id=gone.id))
    assert (view.detail.resting, view.detail.pet.passed_away_at is not None) == (True, True)
    assert [s.resting for s in view.detail.siblings] == [False]


async def test_갓_등록한_아이는_방문이_없어도_쉬지_않는다():
    journal, customers, pets, _, _ = family()
    newbie = pets.seed(customers.seed().id, "새봄", created_at=SINCE + timedelta(days=1))
    ledger = FakeLedger(journal)
    ledger.rest = RestingFacts(since=SINCE, months=6, active_pet_ids=frozenset())
    view = await GetPetInteractor(customers, pets, ledger, FakeLibrary(), today).get_pet(
        GetPetQuery(ctx=ctx(), pet_id=newbie.id))
    assert view.detail.resting is False
