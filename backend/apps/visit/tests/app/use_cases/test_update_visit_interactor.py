from dataclasses import replace
import pytest

from hub.app.dtos.shop_profile import ShopProfile
from hub.app.dtos.visit_events import VisitPetChanged, VisitRescheduled
from hub.app.errors import FamilyPetNotFoundError
from visit.app.dtos.update_visit_dto import UpdateVisitCommand
from visit.app.use_cases.update_visit_interactor import UpdateVisitInteractor
from visit.domain.errors import (
    MenuNotAvailableError,
    VisitCrossesMidnightError,
    VisitDuplicateError,
    VisitInputError,
    VisitNotFoundError,
    VisitSeriesConflictError,
    VisitStateConflictError,
)
from visit.tests.helpers.builders import ctx, kst
from visit.tests.helpers.fakes import (
    FakeDirectory,
    FakeEvents,
    FakeMenus,
    FakeSchedule,
    FakeShopProfile,
    FakeVisits,
    Journal,
)

NOW = kst(9, 23, 15)


def _setup():
    journal = Journal()
    visits, menus, directory = FakeVisits(journal), FakeMenus(journal), FakeDirectory(journal)
    directory.family(1, pets=(101, 102, 103), passed=(103,))
    directory.family(2, pets=(201,))
    events = FakeEvents(journal)
    shops = FakeShopProfile({1: ShopProfile(shop_id=1, name="Hiss Haus", phone=None, address=None,
                                            timezone="Asia/Seoul", open=True)})
    interactor = UpdateVisitInteractor(visits, visits, menus, FakeSchedule(), directory, events=events,
                                       now=lambda: NOW, shops=shops)
    return journal, visits, menus, interactor, events


def _command(visit, **overrides):
    fields = dict(ctx=ctx(), visit_id=visit.id, starts_at=visit.starts_at, pet_id=visit.pet_id,
                  duration_minutes=visit.duration_minutes, menu_ids=visit.menu_ids, memo=visit.memo)
    fields.update(overrides)
    return UpdateVisitCommand(**fields)


async def test_예약은_시간과_아이와_메뉴를_바꾼다():
    journal, visits, menus, interactor, _ = _setup()
    bath = menus.seed("목욕")
    kong = visits.seed(customer_id=1, pet_id=101, starts_at=kst(10, 2, 14))
    result = await interactor.update_visit(_command(
        kong, starts_at=kst(10, 3, 11), pet_id=102, duration_minutes=60, menu_ids=(bath.id,), memo="발톱"))
    row = visits.rows[kong.id]
    assert (row.starts_at, row.pet_id, row.duration_minutes, row.menu_ids, row.memo) == (
        kst(10, 3, 11), 102, 60, (bath.id,), "발톱")
    assert result.warnings == []
    names = [entry[0] for entry in journal]
    assert names.index("lock_family") < names.index("lock_visits") < names.index("update_visit")
    assert ("lock_family", 1, (102,)) in journal   # 새로 고른 아이만 확인한다


async def test_다른_보호자의_아이로는_바꾸지_못한다():
    """V13 — 반려동물은 같은 보호자의 아이로만. 가족 확인이 거절한다."""
    journal, visits, _, interactor, _ = _setup()
    kong = visits.seed(customer_id=1, pet_id=101, starts_at=kst(10, 2, 14))
    with pytest.raises(FamilyPetNotFoundError):
        await interactor.update_visit(_command(kong, pet_id=201))
    assert "update_visit" not in [entry[0] for entry in journal]


async def test_완료한_방문은_메모와_메뉴만_고친다():
    _, visits, menus, interactor, _ = _setup()
    bath = menus.seed("목욕")
    done = visits.seed(customer_id=1, pet_id=103, starts_at=kst(9, 2, 14), status="completed",
                       started_at=kst(9, 2, 14), completed_at=kst(9, 2, 15))   # 그 뒤 무지개다리를 건넌 아이
    result = await interactor.update_visit(_command(done, menu_ids=(bath.id,), memo="귀 청소도 함"))
    assert (result.visit.memo, result.warnings) == ("귀 청소도 함", [])
    for moved in (dict(starts_at=kst(9, 2, 15)), dict(pet_id=101)):
        with pytest.raises(VisitStateConflictError):
            await interactor.update_visit(_command(done, **moved))


async def test_이미_붙은_메뉴는_보관됐어도_둘_수_있다():
    _, visits, menus, interactor, _ = _setup()
    old = menus.seed("옛 메뉴", archived=True)
    other_old = menus.seed("다른 옛 메뉴", archived=True)
    kong = visits.seed(customer_id=1, pet_id=101, starts_at=kst(10, 2, 14), menu_ids=(old.id,))
    await interactor.update_visit(_command(kong, memo="그대로"))
    with pytest.raises(MenuNotAvailableError):
        await interactor.update_visit(_command(kong, menu_ids=(old.id, other_old.id)))


async def test_시각_규칙과_중복():
    _, visits, _, interactor, _ = _setup()
    kong = visits.seed(customer_id=1, pet_id=101, starts_at=kst(10, 2, 14))
    visits.seed(customer_id=1, pet_id=101, starts_at=kst(10, 9, 14))
    with pytest.raises(VisitCrossesMidnightError):
        await interactor.update_visit(_command(kong, starts_at=kst(10, 2, 23), duration_minutes=120))
    with pytest.raises(VisitDuplicateError):
        await interactor.update_visit(_command(kong, starts_at=kst(10, 9, 14)))


async def test_다른_매장의_방문은_VISIT_NOT_FOUND_다():
    _, visits, _, interactor, _ = _setup()
    theirs = visits.seed(shop_id=2)
    with pytest.raises(VisitNotFoundError):
        await interactor.update_visit(_command(theirs))


async def test_경고를_함께_돌려준다():
    _, visits, _, interactor, _ = _setup()
    visits.seed(customer_id=2, pet_id=201, starts_at=kst(10, 2, 11))
    kong = visits.seed(customer_id=1, pet_id=101, starts_at=kst(10, 2, 14))
    result = await interactor.update_visit(_command(kong, starts_at=kst(10, 2, 11)))
    assert result.warnings == ["overlap"]


async def test_시각을_바꾸면_전후_시각을_실은_VisitRescheduled_를_쓴_뒤에_발행한다():
    journal, visits, _, interactor, events = _setup()
    kong = visits.seed(customer_id=1, pet_id=101, starts_at=kst(10, 2, 14))
    await interactor.update_visit(_command(kong, starts_at=kst(10, 3, 11)))
    [event] = events.published
    assert isinstance(event, VisitRescheduled)
    assert (event.ctx, event.visit_id, event.customer_id, event.pet_id, event.previous_starts_at, event.starts_at,
            event.occurred_at, event.family_pet_ids) == (ctx(), kong.id, 1, 101, kst(10, 2, 14), kst(10, 3, 11), NOW,
                                                         (101,))
    names = [entry[0] for entry in journal]
    assert names.index("update_visit") < names.index("publish")


async def test_메모만_바꾸면_발행하지_않는다():
    _, visits, _, interactor, events = _setup()
    kong = visits.seed(customer_id=1, pet_id=101, starts_at=kst(10, 2, 14))
    await interactor.update_visit(_command(kong, memo="발톱"))
    assert events.published == []


async def test_아이만_바꾸면_새_아이를_실은_VisitPetChanged_를_쓴_뒤에_발행한다():
    """미룬 것 295 — 기다리던 안내가 옛 아이 이름으로 나가지 않게. 보호자에게 따로 알리지는 않는다(notification 이 정한다)."""
    journal, visits, _, interactor, events = _setup()
    kong = visits.seed(customer_id=1, pet_id=101, starts_at=kst(10, 2, 14))
    await interactor.update_visit(_command(kong, pet_id=102, memo="발톱"))
    [event] = events.published
    assert isinstance(event, VisitPetChanged)
    assert (event.ctx, event.visit_id, event.customer_id, event.pet_id, event.starts_at, event.occurred_at,
            event.family_pet_ids) == (ctx(), kong.id, 1, 102, kst(10, 2, 14), NOW, (102,))
    names = [entry[0] for entry in journal]
    assert names.index("update_visit") < names.index("publish")


async def test_시각과_아이를_함께_바꾸면_새_아이를_실은_VisitRescheduled_하나다():
    _, visits, _, interactor, events = _setup()
    kong = visits.seed(customer_id=1, pet_id=101, starts_at=kst(10, 2, 14))
    await interactor.update_visit(_command(kong, starts_at=kst(10, 3, 11), pet_id=102))
    [event] = events.published
    assert isinstance(event, VisitRescheduled) and event.pet_id == 102


async def test_수정이_실패하면_발행하지_않는다():
    _, visits, _, interactor, events = _setup()
    kong = visits.seed(customer_id=1, pet_id=101, starts_at=kst(10, 2, 14))
    visits.seed(customer_id=1, pet_id=101, starts_at=kst(10, 9, 14))
    with pytest.raises(VisitDuplicateError):
        await interactor.update_visit(_command(kong, starts_at=kst(10, 9, 14)))
    assert events.published == []


async def test_고치면_시각이_그대로여도_다시_색인하라고_알린다():
    _, visits, _, interactor, events = _setup()
    visit = visits.seed()
    await interactor.update_visit(_command(visit, memo="드라이를 무서워해요"))
    assert events.changed == [("visit", visit.id)]
    assert events.published == []      # 보호자에게 알릴 일은 아니다


# --- ⑭ 이후 전부 ------------------------------------------------------------------------------------------------------

WEEKLY = (kst(10, 2, 14), kst(10, 9, 14), kst(10, 16, 14))


def _weekly(visits, pets=(101,)):
    return {(at, pet): visits.seed(customer_id=1, pet_id=pet, starts_at=at, series_id=7, duration_minutes=90)
            for at in WEEKLY for pet in pets}


async def test_이후_전부_고치기는_메뉴_소요_메모를_같게_한다():
    _, visits, menus, interactor, events = _setup()
    bath = menus.seed("목욕")
    rows = _weekly(visits)
    second = rows[(WEEKLY[1], 101)]
    result = await interactor.update_visit(_command(second, duration_minutes=120, menu_ids=(bath.id,),
                                                    memo="발톱 짧게", scope="following"))
    later = [visits.rows[rows[(at, 101)].id] for at in WEEKLY]
    assert [(v.duration_minutes, v.menu_ids, v.memo) for v in later] == [
        (90, (), None), (120, (bath.id,), "발톱 짧게"), (120, (bath.id,), "발톱 짧게")]
    assert result.visit.visit_id == second.id
    assert [e for e in events.published if isinstance(e, VisitRescheduled)] == []   # 시각이 그대로면 알림 없음
    assert result.notice == []
    assert sorted(ref for _, ref in events.changed) == sorted(rows[(at, 101)].id for at in WEEKLY[1:])


async def test_시각을_바꾸면_같은_차이만큼_밀고_안내는_한_통():
    _, visits, _, interactor, events = _setup()
    rows = _weekly(visits)
    second = rows[(WEEKLY[1], 101)]
    result = await interactor.update_visit(_command(second, starts_at=kst(10, 9, 16), scope="following"))
    assert [visits.rows[rows[(at, 101)].id].starts_at for at in WEEKLY] == [
        kst(10, 2, 14), kst(10, 9, 16), kst(10, 16, 16)]
    moved = [e for e in events.published if isinstance(e, VisitRescheduled)]
    assert sorted((e.previous_starts_at, e.quiet) for e in moved) == [(WEEKLY[1], False), (WEEKLY[2], True)]
    assert [p.kind for p in result.notice] == ["series_change"]


async def test_시각과_메뉴를_함께_바꾸면_한_번에_둘_다_바뀐다():
    _, visits, menus, interactor, events = _setup()
    bath = menus.seed("목욕")
    rows = _weekly(visits)
    second = rows[(WEEKLY[1], 101)]
    result = await interactor.update_visit(_command(second, starts_at=kst(10, 9, 16), menu_ids=(bath.id,),
                                                    scope="following"))
    later = [visits.rows[rows[(at, 101)].id] for at in WEEKLY]
    assert [(v.starts_at, v.menu_ids) for v in later] == [
        (kst(10, 2, 14), ()), (kst(10, 9, 16), (bath.id,)), (kst(10, 16, 16), (bath.id,))]
    assert len([e for e in events.published if isinstance(e, VisitRescheduled)]) == 2
    assert [p.kind for p in result.notice] == ["series_change"]


async def test_이후_전부_고치기도_걸린_회차는_409():
    _, visits, _, interactor, _ = _setup()
    rows = _weekly(visits)
    visits.seed(customer_id=1, pet_id=101, starts_at=kst(10, 16, 16))
    with pytest.raises(VisitSeriesConflictError):
        await interactor.update_visit(_command(rows[(WEEKLY[1], 101)], starts_at=kst(10, 9, 16), scope="following"))
    assert visits.rows[rows[(WEEKLY[1], 101)].id].starts_at == WEEKLY[1]


async def test_이후_전부에서_아이를_바꾸면_VISIT_INPUT():
    _, visits, _, interactor, _ = _setup()
    rows = _weekly(visits)
    with pytest.raises(VisitInputError):
        await interactor.update_visit(_command(rows[(WEEKLY[1], 101)], pet_id=102, scope="following"))


async def test_고치기의_scope_없는_예전_요청은_이_예약만():
    _, visits, _, interactor, _ = _setup()
    rows = _weekly(visits)
    result = await interactor.update_visit(_command(rows[(WEEKLY[1], 101)], memo="이번만"))
    assert [visits.rows[rows[(at, 101)].id].memo for at in WEEKLY] == [None, "이번만", None]
    assert result.notice == []


async def test_이후_전부_고치기의_알림도_옮기는_차례대로_낸다():
    _, visits, _, interactor, events = _setup()
    rows = _weekly(visits)
    await interactor.update_visit(_command(rows[(WEEKLY[0], 101)], starts_at=WEEKLY[1], scope="following"))
    assert [e.previous_starts_at for e in events.published if isinstance(e, VisitRescheduled)] == list(reversed(WEEKLY))


async def test_이후_전부_고치기의_소요로_자정을_넘는_뒤_회차는_걸린_회차():
    _, visits, _, interactor, _ = _setup()
    rows = _weekly(visits)
    late = rows[(WEEKLY[2], 101)]
    visits.rows[late.id] = replace(late, starts_at=kst(10, 16, 22))
    with pytest.raises(VisitSeriesConflictError) as caught:
        await interactor.update_visit(_command(rows[(WEEKLY[1], 101)], duration_minutes=150, scope="following"))
    assert [(c["visit_id"], c["reason"]) for c in caught.value.details["conflicts"]] == [(late.id, "crosses_midnight")]
    assert visits.rows[rows[(WEEKLY[1], 101)].id].duration_minutes == 90
