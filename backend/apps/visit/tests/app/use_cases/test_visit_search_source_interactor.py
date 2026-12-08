from dataclasses import replace
from datetime import date

from hub.app.dtos.search_source import SourceDocument
from hub.app.ports.search_source_port import SearchSourcePort
from visit.domain.entities.training import FieldValue, TrainingRecord
from visit.app.use_cases.visit_search_source_interactor import VisitSearchSourceInteractor
from visit.tests.helpers.builders import ctx, kst, record
from visit.tests.helpers.fakes import FakePrograms, FakeRecords, FakeVisits


def _world():
    visits = FakeVisits()
    records = FakeRecords(visits)
    programs = FakePrograms(records)
    return visits, records, VisitSearchSourceInteractor(visits=visits, records=records, programs=programs)


def _training(**fields) -> TrainingRecord:
    return TrainingRecord(**{
        "program_id": None, "goal": None, "activity_ids": (), "reactions": (), "tension": None, "stopped": False,
        "note": None, "next_plan": None, "homework": None, **fields})


async def test_방문의_세_글이_문서가_된다():
    visits, records, source = _world()
    visit = visits.seed(memo="발톱 짧게", starts_at=kst(11, 3, 14))
    records.seed(record(visit.id, care_note="얌전했어요", internal_note="귀를 만지면 싫어함"))
    assert await source.documents(ctx(), "visit", visit.id) == [
        SourceDocument(kind="care_note", source_id=visit.id, customer_id=1, pet_id=101, visit_id=visit.id,
                       happened_on=date(2026, 11, 3), body="얌전했어요"),
        SourceDocument(kind="internal_note", source_id=visit.id, customer_id=1, pet_id=101, visit_id=visit.id,
                       happened_on=date(2026, 11, 3), body="귀를 만지면 싫어함"),
        SourceDocument(kind="visit_memo", source_id=visit.id, customer_id=1, pet_id=101, visit_id=visit.id,
                       happened_on=date(2026, 11, 3), body="발톱 짧게"),
    ]


async def test_기록이_없으면_예약_메모만이고_빈_글은_문서가_아니다():
    visits, records, source = _world()
    memo_only = visits.seed(memo="  가위컷 원함  ", pet_id=None)
    blank = visits.seed(memo="   ")
    records.seed(record(blank.id, care_note="", internal_note="\n \t"))
    [doc] = await source.documents(ctx(), "visit", memo_only.id)
    assert (doc.kind, doc.body, doc.pet_id) == ("visit_memo", "가위컷 원함", None)
    assert await source.documents(ctx(), "visit", blank.id) == []


async def test_취소한_방문의_글도_문서다():
    visits, _, source = _world()
    canceled = visits.seed(memo="다음 주로 미룸", status="canceled", canceled_at=kst(9, 22, 9),
                           cancel_reason="customer_request")
    assert [d.body for d in await source.documents(ctx(), "visit", canceled.id)] == ["다음 주로 미룸"]


async def test_날짜는_매장_시간대의_방문_날이다():
    """한국 시간 11월 4일 0시 30분은 UTC 로 11월 3일이다 — 매장의 날로 적는다."""
    visits, _, source = _world()
    late = visits.seed(memo="늦은 예약", starts_at=kst(11, 3, 23, 30))
    early = visits.seed(memo="이른 예약", starts_at=kst(11, 4, 0, 30))
    assert [(await source.documents(ctx(), "visit", v.id))[0].happened_on for v in (late, early)] == [
        date(2026, 11, 3), date(2026, 11, 4)]


async def test_없는_방문과_다른_매장의_방문과_다른_대상은_빈_목록이다():
    visits, _, source = _world()
    visit = visits.seed(memo="발톱 짧게")
    assert await source.documents(ctx(), "visit", 999) == []
    assert await source.documents(ctx(shop_id=2), "visit", visit.id) == []
    assert await source.documents(ctx(), "pet", visit.id) == []
    assert await source.documents(ctx(), "customer", visit.id) == []


def test_허브_포트의_구현이다():
    assert isinstance(_world()[2], SearchSourcePort)


async def test_교육_글은_training_note_하나로_나온다():
    visits, records, source = _world()
    visit = visits.seed(starts_at=kst(11, 3, 14))
    records.seed(record(visit.id, training=_training(
        goal="앉아 익히기", note="간식으로 유도", next_plan="기다려", homework="매일 5분")))
    assert await source.documents(ctx(), "visit", visit.id) == [
        SourceDocument(kind="training_note", source_id=visit.id, customer_id=1, pet_id=101, visit_id=visit.id,
                       happened_on=date(2026, 11, 3), body="앉아 익히기\n간식으로 유도\n기다려\n매일 5분"),
    ]


async def test_교육_글이_없으면_training_note_가_없다():
    visits, records, source = _world()
    visit = visits.seed()
    records.seed(record(visit.id, training=_training(tension=0, stopped=True, goal="  ")))
    assert await source.documents(ctx(), "visit", visit.id) == []


async def test_매장_글_칸의_값도_든다():
    visits, records, source = _world()
    visit = visits.seed()
    values = (FieldValue(field_id=7, text="입질 있음"), FieldValue(field_id=8, number=None, checked=True),
              FieldValue(field_id=9, text="  "))
    only_fields = records.seed(record(visit.id, field_values=values))
    assert [(d.kind, d.body) for d in await source.documents(ctx(), "visit", visit.id)] == [
        ("training_note", "입질 있음")]   # 교육 부분이 없어도 매장 글 칸만으로 하나 난다
    records.rows[visit.id] = replace(only_fields, training=_training(note="산책 뒤"))
    [doc] = await source.documents(ctx(), "visit", visit.id)
    assert doc.body == "산책 뒤\n입질 있음"


async def test_program_대상은_program_note_를_준다():
    _, _, source = _world()
    program = source._programs.seed(name="목욕 적응", goal="물 무서워하지 않기", background="샤워기 소리에 떪",
                                    end_note="졸업", pet_id=102, customer_id=3)
    assert await source.documents(ctx(), "program", program.id) == [
        SourceDocument(kind="program_note", source_id=program.id, customer_id=3, pet_id=102, visit_id=None,
                       happened_on=None, body="목욕 적응\n물 무서워하지 않기\n샤워기 소리에 떪\n졸업")]


async def test_글이_빈_프로그램은_빈_목록이다():
    _, _, source = _world()
    program = source._programs.seed()
    assert await source.documents(ctx(), "program", program.id) == []


async def test_다른_매장의_프로그램은_빈_목록():
    _, _, source = _world()
    program = source._programs.seed(goal="목표")
    assert await source.documents(ctx(shop_id=2), "program", program.id) == []
    assert await source.documents(ctx(), "program", 999) == []
    assert await source.documents(ctx(), "visit", program.id) == []   # 방문 대상에 프로그램 글이 섞이지 않는다
