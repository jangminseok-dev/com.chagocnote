from dataclasses import replace
from datetime import date

import pytest
from sqlalchemy import text
from sqlalchemy.exc import IntegrityError

from visit.adapter.outbound.pg.training_form_pg_repository import TrainingFormPgRepository
from visit.adapter.outbound.pg.training_program_pg_repository import TrainingProgramPgRepository
from visit.adapter.outbound.pg.visit_record_pg_repository import VisitRecordPgRepository
from visit.domain.entities.training import SITUATION, Reaction, TrainingRecord
from visit.domain.entities.visit_record import VisitRecord
from visit.domain.errors import ProgramNotFoundError
from visit.tests.helpers.builders import ctx, kst
from visit.tests.helpers.rows import insert_visit

pytestmark = pytest.mark.integration

A, B = ctx(shop_id=1), ctx(shop_id=2)


async def _situations(session) -> list[int]:
    form = TrainingFormPgRepository(session)
    await form.ensure_defaults(A)
    return [o.id for o in await form.list_options(A) if o.list == SITUATION]


async def _program(repo, pet_id=101, name=None, baseline=(), shop=A):
    return await repo.create(shop, pet_id, 1, name, "목표", "상태", date(2026, 11, 1), baseline, 11)


async def _session(session, repo_records, starts_at, program_id=None, status="completed", pet_id=101, reactions=(),
                   shop_id=1, with_training=True):
    """방문 하나와 그 기록. 기록이 있는 방문의 id 를 돌려준다."""
    visit_id = await insert_visit(session, starts_at, status, shop_id=shop_id, pet_id=pet_id)
    training = TrainingRecord(program_id=program_id, goal=None, activity_ids=(), reactions=tuple(reactions),
                              tension=None, stopped=False, note="메모", next_plan=None, homework=None) \
        if with_training else None
    await repo_records.save(ctx(shop_id=shop_id), VisitRecord(
        visit_id=visit_id, weight_kg=None, care_note=None, internal_note=None, payment_method=None,
        total_amount=None, items=(), media=(), version=1, created_by_member_id=11, updated_by_member_id=11,
        training=training))
    return visit_id


async def test_프로그램과_처음_긴장_정도를_만들고_읽는다(db_session):
    repo = TrainingProgramPgRepository(db_session)
    bath, towel, *_ = await _situations(db_session)
    made = await _program(repo, name="입질 고치기", baseline=[Reaction(bath, 5), Reaction(towel, 0)])
    assert (made.shop_id, made.customer_id, made.pet_id, made.name, made.goal, made.background, made.version) == (
        1, 1, 101, "입질 고치기", "목표", "상태", 1)
    assert (made.started_on, made.ended_on, made.end_note, made.active) == (date(2026, 11, 1), None, None, True)
    assert sorted((r.option_id, r.level) for r in made.baseline) == [(bath, 5), (towel, 0)]   # 0 은 0 이다
    assert await repo.get(A, made.id) == made
    assert await repo.lock(A, made.id) == made

    saved = await repo.save(A, replace(made, name=None, ended_on=date(2026, 12, 1), end_note="졸업", version=2,
                                       baseline=(Reaction(towel, 3),)))
    assert (saved.name, saved.ended_on, saved.end_note, saved.version, saved.active) == (
        None, date(2026, 12, 1), "졸업", 2, False)
    assert saved.baseline == (Reaction(towel, 3),)   # 처음 긴장 정도는 통째로 바뀐다
    second = await _program(repo)
    assert [p.id for p in await repo.list_for_pet(A, 101)] == [made.id, second.id]   # ID 순
    assert await repo.list_for_pet(A, 102) == []


async def test_다른_매장의_프로그램은_PROGRAM_NOT_FOUND(db_session):
    repo = TrainingProgramPgRepository(db_session)
    theirs = await _program(repo, shop=B)
    for call in (repo.get(A, theirs.id), repo.lock(A, theirs.id), repo.delete(A, theirs.id),
                 repo.save(A, theirs), repo.get(A, 999_999)):
        with pytest.raises(ProgramNotFoundError):
            await call
    assert await repo.list_for_pet(A, 101) == []
    assert await repo.get(B, theirs.id) == theirs
    assert (await repo.sessions(A, [theirs.id]))[theirs.id] == []


async def test_회차는_시작_시각_순으로_읽힌다(db_session):
    repo, records = TrainingProgramPgRepository(db_session), VisitRecordPgRepository(db_session)
    program = await _program(repo)
    late = await _session(db_session, records, kst(11, 20, 11), program.id)
    early = await _session(db_session, records, kst(11, 5, 11), program.id)
    same_a = await _session(db_session, records, kst(11, 12, 11), program.id, pet_id=101)
    same_b = await _session(db_session, records, kst(11, 12, 11), program.id, pet_id=102)
    await _session(db_session, records, kst(11, 6, 11), program.id, status="canceled")   # 시작하지 않은 방문
    await _session(db_session, records, kst(11, 7, 11), program.id, shop_id=2)            # 다른 매장
    await _session(db_session, records, kst(11, 8, 11), None)                             # 이어지지 않음
    await _session(db_session, records, kst(11, 9, 11), program.id, with_training=False)  # 교육 부분이 없는 기록
    found = (await repo.sessions(A, [program.id]))[program.id]
    assert [s.visit_id for s in found] == [early, same_a, same_b, late]
    assert found[0].starts_at == kst(11, 5, 11) and found[0].training.note == "메모"


async def test_회차에는_고른_상황의_긴장_정도가_실린다(db_session):
    repo, records = TrainingProgramPgRepository(db_session), VisitRecordPgRepository(db_session)
    bath, towel, *_ = await _situations(db_session)
    program = await _program(repo)
    await _session(db_session, records, kst(11, 5, 11), program.id, reactions=[Reaction(bath, 0), Reaction(towel, 4)])
    [only] = (await repo.sessions(A, [program.id]))[program.id]
    assert only.training.reactions == (Reaction(bath, 0), Reaction(towel, 4))


async def test_프로그램을_지우면_기록은_남고_이음만_풀린다(db_session):
    repo, records = TrainingProgramPgRepository(db_session), VisitRecordPgRepository(db_session)
    program = await _program(repo, baseline=[Reaction((await _situations(db_session))[0], 2)])
    visit_id = await _session(db_session, records, kst(11, 5, 11), program.id)
    await repo.delete(A, program.id)
    kept = await records.get(A, visit_id)
    assert kept is not None and kept.training is not None and kept.training.program_id is None
    assert kept.training.note == "메모"
    with pytest.raises(ProgramNotFoundError):
        await repo.get(A, program.id)
    assert (await db_session.execute(text("SELECT count(*) FROM training_program_reactions"))).scalar_one() == 0


async def test_잇지_않은_교육_부분만_잇는다(db_session):
    repo, records = TrainingProgramPgRepository(db_session), VisitRecordPgRepository(db_session)
    program, other = await _program(repo), await _program(repo)
    free_a = await _session(db_session, records, kst(11, 5, 11))
    free_b = await _session(db_session, records, kst(11, 3, 11))
    taken = await _session(db_session, records, kst(11, 4, 11), other.id)
    await _session(db_session, records, kst(11, 6, 11), pet_id=102)                      # 다른 아이
    await _session(db_session, records, kst(11, 7, 11), status="canceled")                # 시작하지 않은 방문
    await _session(db_session, records, kst(11, 8, 11), with_training=False)              # 교육 부분 없음
    await _session(db_session, records, kst(11, 9, 11), shop_id=2)                        # 다른 매장
    free = await repo.unlinked_sessions(A, 101)
    assert [s.visit_id for s in free] == [free_b, free_a]
    await repo.attach(A, program.id, [s.visit_id for s in free])
    assert await repo.unlinked_sessions(A, 101) == []
    assert [s.visit_id for s in (await repo.sessions(A, [program.id]))[program.id]] == [free_b, free_a]
    assert [s.visit_id for s in (await repo.sessions(A, [other.id]))[other.id]] == [taken]


async def test_이으면_이은_기록의_버전만_오른다(db_session):
    """미룬 것 529 — 이음 전에 읽은 버전으로 저장하면 버전 충돌이 되게."""
    repo, records = TrainingProgramPgRepository(db_session), VisitRecordPgRepository(db_session)
    program = await _program(repo)
    linked = await _session(db_session, records, kst(11, 3, 11))
    untouched = await _session(db_session, records, kst(11, 4, 11))
    other_shop = await _session(db_session, records, kst(11, 5, 11), shop_id=2)
    await repo.attach(A, program.id, [linked, other_shop])
    assert (await records.get(A, linked)).version == 2
    assert (await records.get(A, untouched)).version == 1
    assert (await records.get(B, other_shop)).version == 1   # 다른 매장의 방문은 잇지도 올리지도 않는다
    assert (await records.get(B, other_shop)).training.program_id is None


async def test_최근_회차는_늦은_것부터_앞선_것만_한도까지_읽힌다(db_session):
    repo, records = TrainingProgramPgRepository(db_session), VisitRecordPgRepository(db_session)
    program = await _program(repo)
    ids = [await _session(db_session, records, kst(11, day, 11), program.id if day % 2 else None)
           for day in (2, 3, 4, 5)]
    await _session(db_session, records, kst(11, 3, 12), pet_id=102)
    recent = await repo.recent_sessions(A, 101, kst(11, 5, 11), 2)
    assert [s.visit_id for s in recent] == [ids[2], ids[1]]   # 5일은 기준 시각과 같아 빠진다
    assert [s.visit_id for s in await repo.recent_sessions(A, 101, kst(11, 30, 0), 10)] == ids[::-1]
    assert await repo.recent_sessions(B, 101, kst(11, 30, 0), 10) == []


async def test_처음_긴장_정도는_0에서_5까지만_들어간다(db_session):
    repo = TrainingProgramPgRepository(db_session)
    program = await _program(repo)
    option_id = (await _situations(db_session))[0]
    with pytest.raises(IntegrityError, match="ck_training_program_reactions_level"):
        await db_session.execute(text(
            "INSERT INTO training_program_reactions (program_id, option_id, level) VALUES (:p, :o, 6)"),
            {"p": program.id, "o": option_id})
