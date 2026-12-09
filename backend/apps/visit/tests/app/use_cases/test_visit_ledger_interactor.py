from dataclasses import replace
from datetime import timedelta
from decimal import Decimal

from hub.app.dtos.resting import NO_REST, RestingFacts
from visit.domain.entities.training import FieldValue, Reaction, TrainingRecord

from visit.app.use_cases.visit_ledger_interactor import VisitLedgerInteractor
from visit.domain.value_objects.revisit_settings import RevisitSettings
from visit.tests.helpers.builders import ctx, kst, record
from visit.tests.helpers.fakes import FakePrograms, FakeRecords, FakeReportRepository, FakeRevisitSettingsRepository, FakeVisits

NOW = kst(9, 23, 15)


def _with_reports():
    visits = FakeVisits()
    records, reports = FakeRecords(visits), FakeReportRepository(visits)
    return visits, records, reports, VisitLedgerInteractor(
        visits, records, reports, now=lambda: NOW, history=visits, revisit_settings=FakeRevisitSettingsRepository(),
        programs=FakePrograms(records))


def _ledger():
    visits, _, _, ledger = _with_reports()
    return visits, ledger


def _with_records():
    visits, records, _, ledger = _with_reports()
    return visits, records, ledger


async def test_반려동물의_방문과_앞으로의_예약():
    visits, ledger = _ledger()
    visits.seed(pet_id=101, status="canceled", canceled_at=NOW, cancel_reason="shop_reason")
    visits.seed(pet_id=102, starts_at=kst(9, 20, 10))   # 정리 안 된 지난 예약도 앞으로의 예약이다
    visits.seed(pet_id=103, shop_id=2)
    assert (await ledger.pet_has_visits(ctx(), 101), await ledger.pet_has_upcoming(ctx(), 101)) == (True, False)
    assert (await ledger.pet_has_visits(ctx(), 102), await ledger.pet_has_upcoming(ctx(), 102)) == (True, True)
    assert await ledger.pet_has_visits(ctx(), 103) is False   # 다른 매장


async def test_고객의_앞으로의_예약과_노쇼():
    visits, ledger = _ledger()
    visits.seed(customer_id=1, status="no_show")
    visits.seed(customer_id=2, starts_at=kst(9, 23, 16), status="in_progress", started_at=kst(9, 23, 16))
    assert (await ledger.customer_has_upcoming(ctx(), 1), await ledger.no_show_count(ctx(), 1)) == (False, 1)
    assert await ledger.customer_has_upcoming(ctx(), 2) is True


async def test_다가오는_예약은_오늘부터_시작_순으로():
    visits, ledger = _ledger()
    visits.seed(customer_id=1, pet_id=101, starts_at=kst(9, 20, 10))       # 정리 안 된 지난 예약 — 보이지 않는다
    later = visits.seed(customer_id=1, pet_id=101, starts_at=kst(10, 2, 14))
    today = visits.seed(customer_id=1, pet_id=None, starts_at=kst(9, 23, 10))
    visits.seed(customer_id=1, pet_id=102, starts_at=kst(10, 9, 14))
    found = await ledger.upcoming_for_customer(ctx(), 1, limit=2)
    assert [(u.visit_id, u.pet_id) for u in found] == [(today.id, None), (later.id, 101)]


async def test_메모를_비운다():
    visits, ledger = _ledger()
    mine = visits.seed(customer_id=1, memo="010-1234-5678 로 연락")
    other = visits.seed(customer_id=2, memo="남의 메모")
    await ledger.clear_customer_memos(ctx(), 1)
    assert (visits.rows[mine.id].memo, visits.rows[other.id].memo) == (None, "남의 메모")


async def test_익명화는_방문_메모와_기록의_두_메모를_비우고_사진은_남긴다():
    visits, records, ledger = _with_records()
    mine = visits.seed(customer_id=1, memo="010-1234-5678 로 연락", status="completed", started_at=kst(9, 2, 10),
                       completed_at=kst(9, 2, 12))
    other = visits.seed(customer_id=2, status="completed", started_at=kst(9, 2, 10), completed_at=kst(9, 2, 12))
    records.seed(record(mine.id, media=((51, "photo", "after", 0),), care_note="보호자 이름", internal_note="번호"))
    records.seed(record(other.id, care_note="남의 기록"))
    await ledger.clear_customer_memos(ctx(), 1)
    kept = records.rows[mine.id]
    assert (visits.rows[mine.id].memo, kept.care_note, kept.internal_note, len(kept.media)) == (None, None, None, 1)
    assert records.rows[other.id].care_note == "남의 기록"


async def test_반려동물마다_사진이_붙은_가장_최근_완료_방문의_대표():
    visits, records, ledger = _with_records()
    done = dict(status="completed", started_at=kst(9, 1, 10), completed_at=kst(9, 1, 12))
    old = visits.seed(pet_id=101, starts_at=kst(9, 1, 10), **done)
    latest = visits.seed(pet_id=101, starts_at=kst(9, 10, 10), **done)
    newest_no_photo = visits.seed(pet_id=101, starts_at=kst(9, 20, 10), **done)
    working = visits.seed(pet_id=101, starts_at=kst(9, 23, 10), status="in_progress", started_at=kst(9, 23, 10))
    only_video = visits.seed(pet_id=102, starts_at=kst(9, 5, 10), **done)
    records.seed(record(old.id, media=((51, "photo", "after", 0),)))
    records.seed(record(latest.id, media=((52, "photo", "before", 0), (53, "photo", "after", 0))))
    records.seed(record(newest_no_photo.id, care_note="사진 없음"))
    records.seed(record(working.id, media=((54, "photo", "after", 0),)))
    records.seed(record(only_video.id, media=((61, "video", "after", 0),)))
    assert await ledger.latest_covers(ctx(), [101, 102, 103]) == {101: 53, 102: 61}


async def test_익명화는_그_보호자의_끊지_않은_링크를_모두_끊고_다른_보호자의_것은_그대로다():
    """R19 — 기간이 지났지만 끊지 않은 줄도 끊는다."""
    visits, _, reports, ledger = _with_reports()
    done = dict(status="completed", started_at=kst(9, 2, 10), completed_at=kst(9, 2, 12))
    live = visits.seed(customer_id=1, starts_at=kst(9, 2, 10), **done)
    expired = visits.seed(customer_id=1, starts_at=kst(9, 9, 10), **done)
    others = visits.seed(customer_id=2, **done)
    theirs = visits.seed(customer_id=1, shop_id=2, **done)   # 다른 매장의 같은 번호 고객
    sent_at = NOW - timedelta(days=8)
    for visit, shop_id, expires_at in ((live, 1, None), (expired, 1, NOW - timedelta(days=1)), (others, 1, None),
                                       (theirs, 2, None)):
        await reports.create(ctx(shop_id=shop_id), visit.id, bytes(16), expires_at, sent_at)
    await ledger.clear_customer_memos(ctx(), 1)
    assert {r.visit_id: r.revoked_at for r in reports.rows} == {
        live.id: NOW, expired.id: NOW, others.id: None, theirs.id: None}
    assert await reports.live_visit_ids(ctx(), [live.id, expired.id, others.id], NOW) == {others.id}


async def test_프로그램만_있는_아이도_pet_has_visits_가_참이다():
    visits, records, _, ledger = _with_reports()
    ledger._programs.seed(pet_id=105)
    ledger._programs.seed(pet_id=106, shop_id=2)
    assert await ledger.pet_has_visits(ctx(), 105) is True
    assert await ledger.pet_has_visits(ctx(), 106) is False   # 다른 매장의 프로그램
    assert await ledger.pet_has_upcoming(ctx(), 105) is False  # 예정 예약은 방문만 본다


async def test_익명화는_교육_글과_프로그램_글을_비우고_수는_남긴다():
    visits, records, _, ledger = _with_reports()
    mine = visits.seed(customer_id=1, status="completed", started_at=kst(9, 2, 10), completed_at=kst(9, 2, 12))
    other = visits.seed(customer_id=2, status="completed", started_at=kst(9, 2, 10), completed_at=kst(9, 2, 12))
    training = TrainingRecord(
        program_id=None, goal="앉아", activity_ids=(3,), reactions=(Reaction(5, 4),), tension=2, stopped=True,
        note="보호자 이름", next_plan="기다려", homework="매일")
    values = (FieldValue(7, text="전화번호"), FieldValue(8, number=Decimal("3.5")), FieldValue(9, checked=False))
    records.seed(record(mine.id, training=training, field_values=values))
    records.seed(record(other.id, training=training, field_values=values))
    mine_program = ledger._programs.seed(customer_id=1, name="이름", goal="g", background="b", end_note="e",
                                         baseline=(Reaction(5, 5),))
    other_program = ledger._programs.seed(customer_id=2, name="남의 이름", goal="남의 목표")

    await ledger.clear_customer_memos(ctx(), 1)

    kept = records.rows[mine.id]
    assert (kept.training.goal, kept.training.note, kept.training.next_plan, kept.training.homework) == (
        None, None, None, None)
    assert (kept.training.tension, kept.training.stopped, kept.training.activity_ids, kept.training.reactions) == (
        2, True, (3,), (Reaction(5, 4),))
    assert kept.field_values == (FieldValue(7, text=None), FieldValue(8, number=Decimal("3.5")),
                                 FieldValue(9, checked=False))
    program = ledger._programs.rows[mine_program.id]
    assert (program.name, program.goal, program.background, program.end_note) == (None, None, None, None)
    assert program.baseline == (Reaction(5, 5),) and program.started_on == mine_program.started_on
    assert records.rows[other.id].training.note == "보호자 이름"            # 남의 것은 그대로
    assert records.rows[other.id].field_values[0].text == "전화번호"
    assert ledger._programs.rows[other_program.id].goal == "남의 목표"


class _SpyHistory:
    """pets_active_since 가 받은 인자를 적고 정해 둔 아이를 준다."""

    def __init__(self, found):
        self.found, self.calls = found, []

    async def pets_active_since(self, ctx, since, pet_ids):
        self.calls.append((since, pet_ids))
        return self.found


def _resting_ledger(found=frozenset({101}), settings=None):
    visits = FakeVisits()
    spy = _SpyHistory(set(found))
    repo = FakeRevisitSettingsRepository()
    if settings is not None:
        repo.rows[1] = settings
    ledger = VisitLedgerInteractor(
        visits, FakeRecords(visits), FakeReportRepository(visits), now=lambda: NOW, history=spy,
        revisit_settings=repo, programs=FakePrograms(FakeRecords(visits)))
    return spy, ledger


async def test_resting_은_기준일_0시와_그_뒤에_방문이_있는_아이를_준다():
    spy, ledger = _resting_ledger()
    facts = await ledger.resting(ctx())      # 오늘 2026-09-23(KST), 기본 6개월 → 2026-03-23 0시
    assert facts == RestingFacts(since=kst(3, 23, 0), months=6, active_pet_ids=frozenset({101}))
    assert spy.calls == [(kst(3, 23, 0), None)]


async def test_개월_수는_매장이_정한_대로_센다():
    spy, ledger = _resting_ledger(settings=RevisitSettings(rest_after_months=3))
    facts = await ledger.resting(ctx())
    assert (facts.since, facts.months) == (kst(6, 23, 0), 3)


async def test_자동_전환이_꺼져_있으면_NO_REST_이고_방문을_읽지_않는다():
    spy, ledger = _resting_ledger(settings=RevisitSettings(auto_rest=False))
    assert await ledger.resting(ctx()) is NO_REST
    assert spy.calls == []


async def test_pet_ids_를_주면_그대로_넘긴다():
    spy, ledger = _resting_ledger()
    await ledger.resting(ctx(), [101, 102])
    assert spy.calls == [(kst(3, 23, 0), [101, 102])]
