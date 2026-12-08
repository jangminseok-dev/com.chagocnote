import pytest
from sqlalchemy import text
from sqlalchemy.exc import IntegrityError

from visit.adapter.outbound.pg.training_form_pg_repository import TrainingFormPgRepository
from visit.domain.entities.training import ACTIVITY, GROOMING, SITUATION, TRAINING, FieldSetting
from visit.domain.errors import RecordFieldNotFoundError, TrainingOptionNotFoundError
from visit.tests.helpers.builders import ctx, kst

pytestmark = pytest.mark.integration

A, B = ctx(shop_id=1), ctx(shop_id=2)
NOW = kst(12, 8, 10)


def _form(session) -> TrainingFormPgRepository:
    return TrainingFormPgRepository(session)


async def test_ensure_defaults_는_기본_항목_17개를_넣고_두_번_불러도_17개다(db_session):
    form = _form(db_session)
    await form.ensure_defaults(A)
    await form.ensure_defaults(A)
    options = await form.list_options(A)
    assert len(options) == 17 and all(o.code for o in options)
    assert [o.label for o in options if o.list == ACTIVITY][:2] == ["매트", "욕조"]
    assert [o.position for o in options if o.list == SITUATION] == list(range(10))
    assert await form.list_options(B) == []   # 다른 매장에는 생기지 않는다


async def test_ensure_defaults_는_이름을_바꾼_기본_항목을_되돌리지_않고_모자란_것만_채운다(db_session):
    form = _form(db_session)
    await form.ensure_defaults(A)
    [mat, *_] = await form.list_options(A)
    await form.update_option(A, mat.id, "깔개", 5, True)
    await form.ensure_defaults(A)
    after = (await form.options_by_ids(A, [mat.id]))[mat.id]
    assert (after.label, after.position, after.hidden, after.code) == ("깔개", 5, True, "mat")
    assert len(await form.list_options(A)) == 17


async def test_다른_매장의_항목과_칸은_보이지_않고_고치면_NOT_FOUND(db_session):
    form = _form(db_session)
    await form.ensure_defaults(B)
    theirs_option = (await form.list_options(B))[0]
    theirs_field = await form.add_field(B, TRAINING, "쉬는 시간", "number", "분", False)
    assert await form.options_by_ids(A, [theirs_option.id]) == {}
    assert await form.fields_by_ids(A, [theirs_field.id]) == {}
    with pytest.raises(TrainingOptionNotFoundError):
        await form.update_option(A, theirs_option.id, "침입", 0, False)
    with pytest.raises(TrainingOptionNotFoundError):
        await form.remove_option(A, theirs_option.id, NOW)
    with pytest.raises(RecordFieldNotFoundError):
        await form.update_field(A, theirs_field.id, "침입", None, False, 0)
    with pytest.raises(RecordFieldNotFoundError):
        await form.remove_field(A, theirs_field.id, NOW)
    assert (await form.options_by_ids(B, [theirs_option.id]))[theirs_option.id].label == theirs_option.label
    assert (await form.fields_by_ids(B, [theirs_field.id]))[theirs_field.id].label == "쉬는 시간"


async def test_지운_항목은_목록에_없고_ID_로는_읽힌다(db_session):
    form = _form(db_session)
    added = await form.add_option(A, ACTIVITY, "공 던지기")
    assert (added.code, added.removed, added.hidden) == (None, False, False)
    await form.remove_option(A, added.id, NOW)
    await form.remove_option(A, added.id, kst(12, 9))   # 다시 지워도 같다
    assert added.id not in [o.id for o in await form.list_options(A)]
    assert (await form.options_by_ids(A, [added.id]))[added.id].removed is True
    with pytest.raises(TrainingOptionNotFoundError):
        await form.update_option(A, added.id, "되살리기", 0, False)
    gone = (await db_session.execute(text("SELECT removed_at FROM training_options WHERE id = :i"),
                                     {"i": added.id})).scalar_one()
    assert gone == NOW   # 처음 지운 시각을 지킨다


async def test_새_항목은_그_목록의_맨_뒤고_순서만_고치면_다른_줄은_그대로다(db_session):
    form = _form(db_session)
    await form.ensure_defaults(A)
    added = await form.add_option(A, SITUATION, "배")
    assert added.position == 10
    first = (await form.list_options(A))[0]
    moved = await form.update_option(A, added.id, "배", 0, False)
    assert moved.position == 0
    situation = [o for o in await form.list_options(A) if o.list == SITUATION]
    assert [o.label for o in situation][:2] == ["목욕", "배"]   # 같은 값이면 ID 순
    assert (await form.options_by_ids(A, [first.id]))[first.id].position == first.position


async def test_기본_칸_설정은_통째로_바뀐다(db_session):
    form = _form(db_session)
    assert await form.field_overrides(A) == []
    await form.replace_field_overrides(A, [FieldSetting("tension", "FAS", False, True),
                                           FieldSetting("goal", None, True, True)])
    await form.replace_field_overrides(B, [FieldSetting("note", None, True, False)])
    assert {s.code: s for s in await form.field_overrides(A)} == {
        "tension": FieldSetting("tension", "FAS", False, True), "goal": FieldSetting("goal", None, True, True)}
    await form.replace_field_overrides(A, [FieldSetting("homework", "숙제", False, False)])
    assert await form.field_overrides(A) == [FieldSetting("homework", "숙제", False, False)]
    assert [s.code for s in await form.field_overrides(B)] == ["note"]
    await form.replace_field_overrides(A, [])
    assert await form.field_overrides(A) == []


async def test_칸은_부분과_순서대로_읽힌다(db_session):
    form = _form(db_session)
    weight = await form.add_field(A, TRAINING, "쉬는 시간", "number", "분", True)
    coat = await form.add_field(A, GROOMING, "털 상태", "text", None, False)
    done = await form.add_field(A, TRAINING, "간식 먹음", "check", None, False)
    assert (weight.position, coat.position, done.position) == (0, 0, 1)
    assert [f.id for f in await form.list_fields(A)] == [coat.id, weight.id, done.id]   # grooming 이 training 앞
    await form.update_field(A, weight.id, "휴식", "초", False, 5)
    assert [f.id for f in await form.list_fields(A)] == [coat.id, done.id, weight.id]
    changed = (await form.fields_by_ids(A, [weight.id]))[weight.id]
    assert (changed.label, changed.unit, changed.report_visible, changed.kind, changed.section) == (
        "휴식", "초", False, "number", TRAINING)
    await form.remove_field(A, done.id, NOW)
    assert done.id not in [f.id for f in await form.list_fields(A)]
    assert (await form.fields_by_ids(A, [done.id]))[done.id].removed is True
    assert await form.list_fields(B) == []


async def test_빈_ID_목록은_빈_사전이다(db_session):
    form = _form(db_session)
    assert (await form.options_by_ids(A, []), await form.fields_by_ids(A, [])) == ({}, {})


async def _raw_option(session, shop_id, list_, code, label="항목"):
    await session.execute(
        text("INSERT INTO training_options (shop_id, list, code, label, position) "
             "VALUES (:s, :l, :c, :n, 0)"),
        {"s": shop_id, "l": list_, "c": code, "n": label},
    )


async def test_DB_는_같은_매장_목록_코드를_두_번_받지_않지만_코드_없는_항목은_이름이_같아도_된다(db_session):
    await _raw_option(db_session, 1, "activity", "mat")
    with pytest.raises(IntegrityError, match="uq_training_options_shop_list_code"):
        async with db_session.begin_nested():
            await _raw_option(db_session, 1, "activity", "mat")
    await _raw_option(db_session, 1, "situation", "mat")   # 다른 목록
    await _raw_option(db_session, 2, "activity", "mat")    # 다른 매장
    await _raw_option(db_session, 1, "activity", None, "공")
    await _raw_option(db_session, 1, "activity", None, "공")   # 코드가 없으면 같은 이름이 둘이어도 된다
    count = (await db_session.execute(
        text("SELECT count(*) FROM training_options WHERE shop_id = 1 AND code IS NULL"))).scalar_one()
    assert count == 2


async def test_DB_는_목록_부분_종류가_틀린_값을_받지_않는다(db_session):
    with pytest.raises(IntegrityError, match="ck_training_options_list"):
        async with db_session.begin_nested():
            await _raw_option(db_session, 1, "etc", None)
    insert = ("INSERT INTO record_fields (shop_id, section, label, kind, position) "
              "VALUES (1, :section, '칸', :kind, 0)")
    with pytest.raises(IntegrityError, match="ck_record_fields_section"):
        async with db_session.begin_nested():
            await db_session.execute(text(insert), {"section": "bath", "kind": "text"})
    with pytest.raises(IntegrityError, match="ck_record_fields_kind"):
        async with db_session.begin_nested():
            await db_session.execute(text(insert), {"section": "training", "kind": "photo"})
    await db_session.execute(text(insert), {"section": "training", "kind": "check"})   # 맞는 값은 들어간다
