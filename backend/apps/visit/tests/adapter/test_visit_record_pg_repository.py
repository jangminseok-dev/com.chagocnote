from dataclasses import replace
from decimal import Decimal

import pytest
from sqlalchemy import text
from sqlalchemy.exc import IntegrityError

from visit.adapter.outbound.pg.menu_pg_repository import MenuPgRepository
from visit.adapter.outbound.pg.schedule_pg_repository import SchedulePgRepository
from visit.adapter.outbound.pg.training_form_pg_repository import TrainingFormPgRepository
from visit.adapter.outbound.pg.visit_record_pg_repository import VisitRecordPgRepository
from visit.domain.entities.training import ACTIVITY, SITUATION, TRAINING, FieldValue, Reaction, TrainingRecord
from visit.domain.entities.visit_record import RecordItem, RecordMedia, VisitRecord
from visit.tests.helpers.builders import ctx, kst
from visit.tests.helpers.rows import insert_visit

pytestmark = pytest.mark.integration

A, B = ctx(shop_id=1), ctx(shop_id=2)


def _record(visit_id, version=1, items=(), media=(), weight=None, member=11):
    return VisitRecord(visit_id=visit_id, weight_kg=weight, care_note="케어", internal_note=None,
                       payment_method="cash", total_amount=30_000, items=tuple(items), media=tuple(media),
                       version=version, created_by_member_id=member, updated_by_member_id=member)


async def _setup(session):
    await SchedulePgRepository(session).ensure(A)
    bath, trim, *_ = [m.id for m in await MenuPgRepository(session).list(A, include_archived=False)]
    visit_id = await insert_visit(session, kst(9, 23, 14), "in_progress")
    return VisitRecordPgRepository(session), visit_id, bath, trim


async def test_없으면_넣고_있으면_바꾸고_항목과_미디어는_통째로_바꾼다(db_session):
    repo, visit_id, bath, trim = await _setup(db_session)
    assert await repo.get(A, visit_id) is None
    first = await repo.save(A, _record(visit_id, items=[RecordItem(bath, 30_000)], weight=Decimal("3.2"),
                                       media=[RecordMedia(7, "photo", "after", 0), RecordMedia(8, "photo", "before", 0)]))
    assert (first.version, first.weight_kg, [m.media_id for m in first.media]) == (1, Decimal("3.2"), [8, 7])
    second = await repo.save(A, _record(visit_id, version=2, items=[RecordItem(trim, 50_000)],
                                        media=[RecordMedia(9, "video", "after", 0)], member=12))
    assert (second.version, second.items, second.media) == (2, (RecordItem(trim, 50_000),),
                                                            (RecordMedia(9, "video", "after", 0),))
    assert (second.created_by_member_id, second.updated_by_member_id) == (11, 12)


async def test_다른_매장의_방문의_기록은_없는_것이다(db_session):
    repo, visit_id, _, _ = await _setup(db_session)
    await repo.save(A, _record(visit_id))
    assert await repo.get(B, visit_id) is None


async def test_한_미디어는_한_기록에만_붙는다(db_session):
    repo, visit_id, _, _ = await _setup(db_session)
    other = await insert_visit(db_session, kst(9, 24, 14), "in_progress")
    await repo.save(A, _record(visit_id, media=[RecordMedia(7, "photo", "after", 0)]))
    with pytest.raises(IntegrityError):
        await repo.save(A, _record(other, media=[RecordMedia(7, "photo", "after", 0)]))


async def test_지우면_항목과_미디어_연결도_함께_지워진다(db_session):
    repo, visit_id, bath, _ = await _setup(db_session)
    await repo.save(A, _record(visit_id, items=[RecordItem(bath, 1)], media=[RecordMedia(7, "photo", "after", 0)]))
    await repo.delete(A, visit_id)
    assert await repo.get(A, visit_id) is None
    await repo.save(A, _record(visit_id, media=[RecordMedia(7, "photo", "after", 0)]))   # 연결이 남았으면 유일 위반


async def test_기록이_있는_방문마다_기록_전체를_한_번에_읽는다(db_session):
    repo, visit_id, bath, _ = await _setup(db_session)
    bare = await insert_visit(db_session, kst(9, 24, 14), "in_progress")
    none = await insert_visit(db_session, kst(9, 25, 14), "in_progress")
    await repo.save(A, _record(visit_id, items=[RecordItem(bath, 1)],
                               media=[RecordMedia(7, "photo", "after", 0), RecordMedia(8, "photo", "before", 0)]))
    await repo.save(A, _record(bare))
    found = await repo.list_many(A, [visit_id, bare, none])
    assert set(found) == {visit_id, bare}
    assert (found[visit_id].media, found[visit_id].items, found[bare].media) == (
        (RecordMedia(8, "photo", "before", 0), RecordMedia(7, "photo", "after", 0)), (RecordItem(bath, 1),), ())
    assert await repo.list_many(B, [visit_id]) == {}
    assert await repo.list_many(A, []) == {}


async def test_사진이_붙은_가장_최근_완료_방문을_아이마다_한_번에(db_session):
    repo, _, _, _ = await _setup(db_session)
    old = await insert_visit(db_session, kst(9, 1, 14), "completed")
    latest = await insert_visit(db_session, kst(9, 10, 14), "completed")
    no_photo = await insert_visit(db_session, kst(9, 20, 14), "completed")
    working = await insert_visit(db_session, kst(9, 22, 14), "in_progress")
    theirs = await insert_visit(db_session, kst(9, 21, 14), "completed", shop_id=2)
    other_pet = await insert_visit(db_session, kst(9, 5, 14), "completed", pet_id=102)
    for visit_id, media_id in ((old, 1), (latest, 2), (working, 3), (theirs, 4), (other_pet, 5)):
        await repo.save(A, _record(visit_id, media=[RecordMedia(media_id, "photo", "after", 0)]))
    await repo.save(A, _record(no_photo))
    assert await repo.latest_with_media(A, [101, 102, 103]) == {101: latest, 102: other_pet}
    assert await repo.latest_with_media(A, []) == {}


async def test_익명화는_그_보호자의_기록_메모만_비운다(db_session):
    repo, visit_id, _, _ = await _setup(db_session)
    other = await insert_visit(db_session, kst(9, 24, 14), "in_progress", customer_id=2)
    await repo.save(A, _record(visit_id, media=[RecordMedia(7, "photo", "after", 0)]))
    await repo.save(A, _record(other))
    await repo.clear_notes(A, 1)
    cleared, kept = await repo.get(A, visit_id), await repo.get(A, other)
    assert (cleared.care_note, cleared.internal_note, len(cleared.media), kept.care_note) == (None, None, 1, "케어")


async def test_뺀_표시가_저장되고_읽힌다(db_session):
    repo, visit_id, _, _ = await _setup(db_session)
    media = (RecordMedia(8, "photo", "before", 0, hidden=True), RecordMedia(7, "photo", "after", 0))
    saved = await repo.save(A, _record(visit_id, media=media))
    assert saved.media == media
    assert (await repo.get(A, visit_id)).media == media
    assert (await repo.list_many(A, [visit_id]))[visit_id].media == media


async def test_통째로_바꿔도_넘긴_뺀_표시가_그대로다(db_session):
    repo, visit_id, _, _ = await _setup(db_session)
    await repo.save(A, _record(visit_id, media=[RecordMedia(7, "photo", "after", 0, hidden=True),
                                                RecordMedia(8, "photo", "after", 1)]))
    media = (RecordMedia(8, "photo", "after", 0, hidden=True), RecordMedia(7, "photo", "after", 1),
             RecordMedia(9, "video", "after", 2))
    assert (await repo.save(A, _record(visit_id, version=2, media=media))).media == media


async def test_뺀_표시를_다시_매겨도_버전은_오르지_않는다(db_session):
    repo, visit_id, _, _ = await _setup(db_session)
    other = await insert_visit(db_session, kst(9, 24, 14), "in_progress")
    await repo.save(A, _record(visit_id, version=3, media=[
        RecordMedia(6, "photo", "before", 0, hidden=True), RecordMedia(7, "photo", "after", 0),
        RecordMedia(8, "video", "after", 1)]))
    await repo.save(A, _record(other, media=[RecordMedia(9, "photo", "after", 0)]))
    await repo.set_hidden(A, visit_id, (7, 8, 9))
    found = await repo.get(A, visit_id)
    assert ([(m.media_id, m.hidden) for m in found.media], found.version) == ([(6, False), (7, True), (8, True)], 3)
    assert (await repo.get(A, other)).media == (RecordMedia(9, "photo", "after", 0),)   # 다른 기록은 그대로다


async def test_빈_목록으로_매기면_전부_되살린다(db_session):
    repo, visit_id, _, _ = await _setup(db_session)
    await repo.save(A, _record(visit_id, media=[RecordMedia(7, "photo", "after", 0, hidden=True),
                                                RecordMedia(8, "photo", "after", 1, hidden=True)]))
    await repo.set_hidden(A, visit_id, ())
    assert [m.hidden for m in (await repo.get(A, visit_id)).media] == [False, False]


# ── ⑰ 교육 부분과 매장 칸의 값

def _training(activity_ids=(), reactions=(), tension=None, stopped=False, **fields):
    return TrainingRecord(
        program_id=None, goal=fields.get("goal"), activity_ids=tuple(activity_ids), reactions=tuple(reactions),
        tension=tension, stopped=stopped, note=fields.get("note"), next_plan=fields.get("next_plan"),
        homework=fields.get("homework"))


async def _form(session):
    """기본 항목과 교육 칸 둘(글·체크)·수 칸 하나를 이 매장에 만든다."""
    form = TrainingFormPgRepository(session)
    await form.ensure_defaults(A)
    options = await form.list_options(A)
    activities = [o.id for o in options if o.list == ACTIVITY]
    situations = [o.id for o in options if o.list == SITUATION]
    text_field = await form.add_field(A, TRAINING, "특이사항", "text", None, False)
    number_field = await form.add_field(A, TRAINING, "쉬는 시간", "number", "분", False)
    check_field = await form.add_field(A, TRAINING, "간식 거부", "check", None, False)
    return activities, situations, text_field.id, number_field.id, check_field.id


async def test_교육_부분과_칸_값을_저장하고_읽는다(db_session):
    repo, visit_id, _, _ = await _setup(db_session)
    activities, situations, text_id, number_id, check_id = await _form(db_session)
    training = _training(
        [activities[1], activities[0]], [Reaction(situations[1], 4), Reaction(situations[0], 2)], tension=3,
        stopped=True, goal="앉아", note="메모", next_plan="다음", homework="집에서")
    values = (FieldValue(text_id, text="짖음"), FieldValue(number_id, number=Decimal("7.5")),
              FieldValue(check_id, checked=True))
    saved = await repo.save(A, replace(_record(visit_id), training=training, field_values=values))
    expected_training = replace(
        training, activity_ids=(activities[0], activities[1]),
        reactions=(Reaction(situations[0], 2), Reaction(situations[1], 4)))   # 항목 ID 순
    assert saved.training == expected_training
    assert saved.field_values == values
    assert (await repo.get(A, visit_id)).training == expected_training
    assert (await repo.list_many(A, [visit_id]))[visit_id].field_values == values


async def test_training_이_None_이면_교육_부분_줄이_지워진다(db_session):
    repo, visit_id, _, _ = await _setup(db_session)
    activities, situations, *_ = await _form(db_session)
    await repo.save(A, replace(_record(visit_id), training=_training([activities[0]], [Reaction(situations[0], 1)])))
    again = await repo.save(A, replace(_record(visit_id, version=2), training=None))
    assert again.training is None
    for table in ("visit_training_records", "visit_training_activities", "visit_training_reactions"):
        count = (await db_session.execute(text(f"SELECT count(*) FROM {table} WHERE visit_id = :v"),
                                          {"v": visit_id})).scalar_one()
        assert count == 0, table


async def test_기록을_지우면_교육_부분과_칸_값도_지워진다(db_session):
    repo, visit_id, _, _ = await _setup(db_session)
    activities, situations, text_id, *_ = await _form(db_session)
    await repo.save(A, replace(
        _record(visit_id), training=_training([activities[0]], [Reaction(situations[0], 1)]),
        field_values=(FieldValue(text_id, text="짖음"),)))
    await repo.delete(A, visit_id)
    for table in ("visit_training_records", "visit_training_activities", "visit_training_reactions",
                  "visit_record_field_values"):
        count = (await db_session.execute(text(f"SELECT count(*) FROM {table} WHERE visit_id = :v"),
                                          {"v": visit_id})).scalar_one()
        assert count == 0, table


async def test_긴장_0과_체크_false_는_None_이_아니다(db_session):
    repo, visit_id, _, _ = await _setup(db_session)
    _, situations, _, _, check_id = await _form(db_session)
    await repo.save(A, replace(
        _record(visit_id), training=_training(reactions=[Reaction(situations[0], 0)], tension=0),
        field_values=(FieldValue(check_id, checked=False),)))
    read = await repo.get(A, visit_id)
    assert read.training.tension == 0 and read.training.reactions == (Reaction(situations[0], 0),)
    assert read.field_values == (FieldValue(check_id, checked=False),)
    await repo.save(A, replace(_record(visit_id, version=2), training=_training(tension=None)))
    assert (await repo.get(A, visit_id)).training.tension is None


async def test_교육_부분을_여러_방문에서_한_번에_읽는다(db_session):
    repo, first, _, _ = await _setup(db_session)
    second = await insert_visit(db_session, kst(9, 24, 14), "in_progress")
    activities, _, text_id, *_ = await _form(db_session)
    await repo.save(A, replace(_record(first), training=_training([activities[0]])))
    await repo.save(A, replace(_record(second), field_values=(FieldValue(text_id, text="a"),)))
    found = await repo.list_many(A, [first, second])
    assert found[first].training.activity_ids == (activities[0],) and found[first].field_values == ()
    assert found[second].training is None and found[second].field_values == (FieldValue(text_id, text="a"),)


async def test_긴장_정도는_0에서_5_밖이면_DB_제약이_막는다(db_session):
    repo, visit_id, _, _ = await _setup(db_session)
    _, situations, *_ = await _form(db_session)
    await repo.save(A, _record(visit_id))
    with pytest.raises(IntegrityError, match="ck_visit_training_records_tension"):
        async with db_session.begin_nested():
            await db_session.execute(
                text("INSERT INTO visit_training_records (visit_id, tension, stopped) VALUES (:v, 6, false)"),
                {"v": visit_id})
    await db_session.execute(
        text("INSERT INTO visit_training_records (visit_id, tension, stopped) VALUES (:v, 5, false)"),
        {"v": visit_id})
    with pytest.raises(IntegrityError, match="ck_visit_training_reactions_level"):
        async with db_session.begin_nested():
            await db_session.execute(
                text("INSERT INTO visit_training_reactions (visit_id, option_id, level) VALUES (:v, :o, 6)"),
                {"v": visit_id, "o": situations[0]})
