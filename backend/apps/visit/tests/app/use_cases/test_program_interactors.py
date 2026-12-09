"""⑰ 프로그램 — 만들기·읽기·고치기·지우기와 회차·처음과 지금(설계 9절)."""
from datetime import date

import pytest

from visit.app.dtos.create_program_dto import CreateProgramCommand
from visit.app.dtos.delete_program_dto import DeleteProgramCommand
from visit.app.dtos.get_program_dto import GetProgramQuery
from visit.app.dtos.list_pet_programs_dto import ListPetProgramsQuery
from visit.app.dtos.update_program_dto import UpdateProgramCommand
from visit.app.use_cases.create_program_interactor import CreateProgramInteractor
from visit.app.use_cases.delete_program_interactor import DeleteProgramInteractor
from visit.app.use_cases.get_program_interactor import GetProgramInteractor
from visit.app.use_cases.list_pet_programs_interactor import ListPetProgramsInteractor
from visit.app.use_cases.update_program_interactor import UpdateProgramInteractor
from visit.domain.entities.training import ACTIVITY, SITUATION, Reaction, TrainingOption, TrainingRecord
from visit.domain.entities.visit_record import VisitRecord
from visit.domain.errors import (
    ProgramNotFoundError,
    ProgramPetPassedAwayError,
    ProgramVersionConflictError,
    TrainingRefError,
    VisitInputError,
)
from visit.tests.helpers.builders import ctx, kst
from visit.tests.helpers.fakes import (
    FakeDirectory,
    FakeEvents,
    FakePrograms,
    FakeRecords,
    FakeTrainingForm,
    FakeVisits,
    Journal,
)

NOW = kst(12, 8, 10)
TODAY = date(2026, 12, 8)
BATH, TOWEL, DRYER = 8, 9, 10   # 상황 항목
MAT = 1                          # 한 것 항목


class _World:
    def __init__(self):
        self.journal = Journal()
        self.visits = FakeVisits(self.journal)
        self.directory = FakeDirectory(self.journal)
        self.directory.family(1, pets=(101,))
        self.directory.family(2, pets=(202,), shop_id=2)
        self.records = FakeRecords(self.visits, self.journal)
        self.programs = FakePrograms(self.records, self.journal)
        self.form = FakeTrainingForm(self.journal)
        self.events = FakeEvents(self.journal)
        self.form.options[MAT] = (1, TrainingOption(MAT, ACTIVITY, "mat", "매트", 0, False, False))
        for i, label in ((BATH, "목욕"), (TOWEL, "수건"), (DRYER, "드라이")):
            self.form.options[i] = (1, TrainingOption(i, SITUATION, None, label, i, False, False))
        self.form.options[99] = (2, TrainingOption(99, SITUATION, None, "남의 상황", 0, False, False))
        self.create = CreateProgramInteractor(self.programs, self.directory, self.form, self.events, lambda: NOW)
        self.get = GetProgramInteractor(self.programs, self.form)
        self.update = UpdateProgramInteractor(self.programs, self.directory, self.form, self.events, lambda: NOW)
        self.delete = DeleteProgramInteractor(self.programs, self.directory, self.events)
        self.listing = ListPetProgramsInteractor(self.programs, self.directory)
        self.day = 0

    def session(self, program_id=None, reactions=(), activities=(), status="completed", note=None, tension=None,
                stopped=False, day=None, pet_id=101):
        """그 아이의 방문 하나와 교육 부분이 있는 기록 하나. 날은 부르는 차례대로 늘어난다."""
        self.day += 1
        at = kst(11, day or self.day, 11)
        visit = self.visits.seed(pet_id=pet_id, starts_at=at, status=status, started_at=at)
        self.records.seed(VisitRecord(
            visit_id=visit.id, weight_kg=None, care_note=None, internal_note=None, payment_method=None,
            total_amount=None, items=(), media=(), version=1, created_by_member_id=7, updated_by_member_id=7,
            training=TrainingRecord(
                program_id=program_id, goal=None, activity_ids=tuple(activities),
                reactions=tuple(Reaction(o, lv) for o, lv in reactions), tension=tension, stopped=stopped,
                note=note, next_plan=None, homework=None)))
        return visit.id

    async def make(self, pet_id=101, name=None, goal=None, background=None, started_on=None, baseline=(),
                   attach_past=True, context=None):
        return await self.create.create_program(CreateProgramCommand(
            ctx=context or ctx(), pet_id=pet_id, name=name, goal=goal, background=background,
            started_on=started_on, baseline=tuple(baseline), attach_past=attach_past))

    async def edit(self, program_id, version, name=None, goal=None, background=None, started_on=TODAY, baseline=(),
                   ended=False, end_note=None, context=None):
        return await self.update.update_program(UpdateProgramCommand(
            ctx=context or ctx(), program_id=program_id, version=version, name=name, goal=goal,
            background=background, started_on=started_on, baseline=tuple(baseline), ended=ended,
            end_note=end_note))

    async def read(self, program_id, context=None):
        return await self.get.get_program(GetProgramQuery(ctx=context or ctx(), program_id=program_id))


async def test_이름_없이_만들면_교육_1_이고_다음은_교육_2():
    w = _World()
    first = await w.make()
    second = await w.make(name="입질 고치기")
    third = await w.make()
    assert (first.title, first.name, first.active, first.version) == ("교육 1", None, True, 1)
    assert (second.title, third.title) == ("입질 고치기", "교육 3")
    assert first.started_on == TODAY   # 매장 시간대의 오늘
    assert w.programs.rows[first.id].customer_id == 1   # 고객은 허브 포트로 알아낸다


async def test_시작한_날은_매장_시간대의_오늘이다():
    w = _World()
    w_now = kst(12, 8, 1)   # 한국 새벽 1시 = UTC 로는 전날
    w.create = CreateProgramInteractor(w.programs, w.directory, w.form, w.events, lambda: w_now)
    assert (await w.make()).started_on == date(2026, 12, 8)
    assert (await w.make(started_on=date(2026, 11, 1))).started_on == date(2026, 11, 1)


async def test_만들_때_지난_교육_기록을_잇는다():
    w = _World()
    old = w.session()
    other = w.session(program_id=w.programs.seed(pet_id=101).id)   # 이미 다른 프로그램에 이어진 것
    newer = w.session()
    w.session(pet_id=202)                                            # 다른 아이
    w.session(status="canceled")                                     # 시작하지 않은 방문
    view = await w.make()
    assert [(s.visit_id, s.session_no) for s in view.sessions] == [(newer, 2), (old, 1)]   # 최근 것부터
    assert w.records.rows[old].training.program_id == view.id
    assert w.records.rows[other].training.program_id != view.id
    assert w.events.changed == [("program", view.id)]   # 방문의 검색 글은 그대로라 방문 이벤트는 없다


async def test_attach_past_가_거짓이면_잇지_않는다():
    w = _World()
    visit_id = w.session()
    view = await w.make(attach_past=False)
    assert view.sessions == ()
    assert w.records.rows[visit_id].training.program_id is None


async def test_31번째는_VISIT_INPUT():
    w = _World()
    for _ in range(30):
        w.programs.seed(pet_id=101)
    with pytest.raises(VisitInputError) as error:
        await w.make()
    assert str(error.value) == "한 아이에 프로그램은 30개까지 만들 수 있습니다."
    assert len(w.programs.rows) == 30 and w.events.changed == []


async def test_다른_매장의_아이면_PROGRAM_NOT_FOUND():
    w = _World()
    with pytest.raises(ProgramNotFoundError):
        await w.make(pet_id=202)
    with pytest.raises(ProgramNotFoundError):
        await w.listing.list_pet_programs(ListPetProgramsQuery(ctx=ctx(), pet_id=202))
    with pytest.raises(ProgramNotFoundError):
        await w.make(pet_id=999)
    assert w.programs.rows == {} and w.events.changed == []


async def test_잠근_뒤에_아이가_없으면_PROGRAM_NOT_FOUND():
    """확인과 잠금 사이에 다른 기기가 방문 없는 아이를 지웠다 — 없는 아이의 프로그램을 만들지 않는다."""
    w = _World()
    lock = w.directory.lock_family

    async def lock_then_gone(context, customer_id, pet_ids):
        await lock(context, customer_id, pet_ids)
        del w.directory.families[1][1][101]

    w.directory.lock_family = lock_then_gone
    with pytest.raises(ProgramNotFoundError):
        await w.make()
    assert w.programs.rows == {} and w.events.changed == []


async def test_무지개다리_아이에게는_프로그램을_만들_수_없다():
    w = _World()
    w.directory.family(1, pets=(101, 102), passed=(102,))
    with pytest.raises(ProgramPetPassedAwayError) as caught:
        await w.make(pet_id=102)
    assert str(caught.value) == "쉬는 아이에게는 교육 프로그램을 만들 수 없습니다. 먼저 되돌려 주세요."
    assert w.programs.rows == {} and w.events.changed == []
    assert (await w.make(pet_id=101)).title == "교육 1"   # 같은 가족의 다른 아이는 된다


async def test_잠근_뒤에_무지개다리가_됐으면_만들지_않는다():
    """확인과 잠금 사이에 다른 기기가 무지개다리로 표시했다(그 표시도 고객 행을 잡는다)."""
    w = _World()
    lock = w.directory.lock_family

    async def lock_then_passed(context, customer_id, pet_ids):
        await lock(context, customer_id, pet_ids)
        w.directory.families[1][1][101] = True

    w.directory.lock_family = lock_then_passed
    with pytest.raises(ProgramPetPassedAwayError):
        await w.make()
    assert w.programs.rows == {} and w.events.changed == []


async def test_무지개다리_아이의_프로그램도_읽고_고치고_끝내고_지울_수_있다():
    """만든 뒤에 무지개다리를 건넌 아이 — 있던 프로그램을 정리할 길은 막지 않는다."""
    w = _World()
    made = await w.make()
    w.directory.families[1][1][101] = True
    assert (await w.read(made.id)).id == made.id
    ended = await w.edit(made.id, made.version, ended=True)
    assert ended.ended_on == TODAY
    await w.delete.delete_program(DeleteProgramCommand(ctx=ctx(), program_id=made.id))
    assert w.programs.rows == {}


async def test_다른_매장의_프로그램은_읽지도_고치지도_지우지도_못한다():
    w = _World()
    theirs = w.programs.seed(shop_id=2, customer_id=2, pet_id=202)
    with pytest.raises(ProgramNotFoundError):
        await w.read(theirs.id)
    with pytest.raises(ProgramNotFoundError):
        await w.edit(theirs.id, 1)
    with pytest.raises(ProgramNotFoundError):
        await w.delete.delete_program(DeleteProgramCommand(ctx=ctx(), program_id=theirs.id))
    assert theirs.id in w.programs.rows and w.events.changed == []


async def test_한도와_모양을_넘으면_VALIDATION_ERROR_이고_다른_매장의_상황이면_TRAINING_REF_INVALID():
    w = _World()
    too_many = [Reaction(BATH, 1)] * 21
    for bad in (dict(name="가" * 51), dict(goal="가" * 501), dict(background="가" * 2001), dict(baseline=too_many),
                dict(baseline=[Reaction(BATH, 6)]), dict(baseline=[Reaction(BATH, 1), Reaction(BATH, 2)])):
        with pytest.raises(VisitInputError):
            await w.make(**bad)
    for bad in ([Reaction(99, 1)], [Reaction(MAT, 1)], [Reaction(555, 1)]):   # 남의 상황·한 것 항목·없는 항목
        with pytest.raises(TrainingRefError):
            await w.make(baseline=bad)
    assert w.programs.rows == {}
    for i in range(100, 119):
        w.form.options[i] = (1, TrainingOption(i, SITUATION, None, "상황", i, False, False))
    ok = await w.make(name="가" * 50, goal="가" * 500, background="가" * 2000,
                      baseline=[Reaction(BATH, 0)] + [Reaction(i, 1) for i in range(100, 119)])   # 한도 그대로, 0 도 된다
    assert len(ok.baseline) == 20 and ok.baseline[0].level == 0


async def test_상세에_처음과_지금이_있다():
    w = _World()
    program = await w.make(baseline=[Reaction(BATH, 5), Reaction(TOWEL, 2)], attach_past=False)
    first = w.session(program.id, [(BATH, 4)], [MAT], note="가" * 100, tension=3, stopped=True)
    w.session(program.id, [(BATH, 3), (DRYER, 1)])
    view = await w.read(program.id)
    assert [(p.option_id, p.label, p.first, p.now) for p in view.progress] == [
        (BATH, "목욕", 5, 3), (TOWEL, "수건", 2, None), (DRYER, "드라이", 1, None)]
    assert [(b.option_id, b.label, b.level) for b in view.baseline] == [(BATH, "목욕", 5), (TOWEL, "수건", 2)]
    oldest = view.sessions[-1]
    assert (oldest.visit_id, oldest.session_no, oldest.date, oldest.activities, oldest.tension, oldest.stopped) == (
        first, 1, date(2026, 11, 1), ("매트",), 3, True)
    assert oldest.note_head == "가" * 80


async def test_기록을_지우면_회차가_다시_매겨진다():
    w = _World()
    program = await w.make(attach_past=False)
    one = w.session(program.id, [(BATH, 5)])
    two = w.session(program.id, [(BATH, 1)])
    three = w.session(program.id, [(BATH, 3)])
    before = await w.read(program.id)
    assert [(s.visit_id, s.session_no) for s in before.sessions] == [(three, 3), (two, 2), (one, 1)]
    del w.records.rows[two]   # 둘째의 기록을 지웠다
    after = await w.read(program.id)
    assert [(s.visit_id, s.session_no) for s in after.sessions] == [(three, 2), (one, 1)]
    assert [(p.first, p.now) for p in after.progress] == [(5, 3)]   # 처음 → 지금도 남은 회차로 다시 센다


async def test_취소한_방문의_교육_기록은_회차에_세지_않는다():
    w = _World()
    program = await w.make(attach_past=False)
    w.session(program.id, status="canceled")
    kept = w.session(program.id)
    assert [(s.visit_id, s.session_no) for s in (await w.read(program.id)).sessions] == [(kept, 1)]


async def test_끝내면_ended_on_이_오늘이고_다시_열면_비워진다():
    w = _World()
    program = await w.make(name="입질")
    ended = await w.edit(program.id, 1, name="입질", ended=True, end_note="졸업")
    assert (ended.active, ended.ended_on, ended.end_note, ended.version) == (False, TODAY, "졸업", 2)
    w.update = UpdateProgramInteractor(w.programs, w.directory, w.form, w.events, lambda: kst(12, 20, 10))
    again = await w.edit(program.id, 2, name="입질", ended=True, end_note="졸업 축하")
    assert (again.ended_on, again.end_note) == (TODAY, "졸업 축하")   # 이미 끝났으면 끝낸 날은 그대로
    reopened = await w.edit(program.id, 3, name="입질", ended=False, end_note="남는 글")
    assert (reopened.active, reopened.ended_on, reopened.end_note, reopened.version) == (True, None, None, 4)


async def test_고치면_처음_긴장_정도를_통째로_바꾸고_버전이_오른다():
    w = _World()
    program = await w.make(baseline=[Reaction(BATH, 5), Reaction(TOWEL, 2)])
    view = await w.edit(program.id, 1, name="새 이름", goal="목표", background="상태", started_on=date(2026, 10, 1),
                        baseline=[Reaction(DRYER, 4)])
    assert (view.title, view.goal, view.background, view.started_on, view.version) == (
        "새 이름", "목표", "상태", date(2026, 10, 1), 2)
    assert [(b.option_id, b.level) for b in view.baseline] == [(DRYER, 4)]
    with pytest.raises(VisitInputError):
        await w.edit(program.id, 2, name="가" * 51)
    with pytest.raises(VisitInputError):
        await w.edit(program.id, 2, end_note="가" * 201, ended=True)
    with pytest.raises(TrainingRefError):
        await w.edit(program.id, 2, baseline=[Reaction(99, 1)])


async def test_버전이_다르면_PROGRAM_VERSION_CONFLICT():
    w = _World()
    program = await w.make()
    await w.edit(program.id, 1, goal="먼저 고친 기기")
    with pytest.raises(ProgramVersionConflictError):
        await w.edit(program.id, 1, goal="늦은 기기")
    assert w.programs.rows[program.id].goal == "먼저 고친 기기"
    assert w.events.changed == [("program", program.id)] * 2   # 거절은 알리지 않는다 (만들기 + 고치기)


async def test_쓰기마다_program_검색_이벤트를_낸다():
    w = _World()
    program = await w.make()
    await w.edit(program.id, 1, goal="목표")
    await w.delete.delete_program(DeleteProgramCommand(ctx=ctx(), program_id=program.id))
    assert w.events.changed == [("program", program.id)] * 3


async def test_잠금_순서는_고객_행_다음_프로그램_행이다():
    w = _World()
    program = await w.make()
    assert [e[0] for e in w.journal if e[0].startswith("lock")] == ["lock_family"]   # 만들기는 고객 행만
    w.journal.clear()
    await w.edit(program.id, 1, goal="목표")
    await w.delete.delete_program(DeleteProgramCommand(ctx=ctx(), program_id=program.id))
    locks = [e for e in w.journal if e[0].startswith("lock")]
    assert [e[0] for e in locks] == ["lock_family", "lock_program", "lock_family", "lock_program"]
    assert locks[0][1] == 1   # 프로그램에 적힌 고객


async def test_지우면_이어진_기록은_남고_이음만_풀린다():
    w = _World()
    program = await w.make(attach_past=False)
    visit_id = w.session(program.id)
    await w.delete.delete_program(DeleteProgramCommand(ctx=ctx(), program_id=program.id))
    assert program.id not in w.programs.rows
    assert w.records.rows[visit_id].training.program_id is None
    with pytest.raises(ProgramNotFoundError):
        await w.read(program.id)


async def test_목록은_진행_중이_앞이고_최근에_만든_것부터이며_날짜는_매장_시간대다():
    w = _World()
    a = w.programs.seed(pet_id=101)
    b = w.programs.seed(pet_id=101, ended_on=date(2026, 11, 20))
    c = w.programs.seed(pet_id=101, name="입질")
    w.programs.seed(pet_id=202, shop_id=2)
    w.session(a.id, day=3)
    late = w.visits.seed(pet_id=101, starts_at=kst(11, 9, 0, 30), status="completed", started_at=kst(11, 9, 0, 30))
    w.records.seed(VisitRecord(visit_id=late.id, weight_kg=None, care_note=None, internal_note=None,
                               payment_method=None, total_amount=None, items=(), media=(), version=1,
                               created_by_member_id=7, updated_by_member_id=7,
                               training=TrainingRecord(a.id, None, (), (), None, False, None, None, None)))
    w.session(None)   # 잇지 않은 교육 부분
    view = await w.listing.list_pet_programs(ListPetProgramsQuery(ctx=ctx(), pet_id=101))
    assert [(p.id, p.title, p.active) for p in view.programs] == [(c.id, "입질", True), (a.id, "교육 1", True),
                                                                    (b.id, "교육 2", False)]
    by_id = {p.id: p for p in view.programs}
    assert (by_id[a.id].session_count, by_id[a.id].last_session_on) == (2, date(2026, 11, 9))   # UTC 로는 8일
    assert (by_id[c.id].session_count, by_id[c.id].last_session_on) == (0, None)
    assert by_id[b.id].ended_on == date(2026, 11, 20)
    assert view.unlinked_count == 1
