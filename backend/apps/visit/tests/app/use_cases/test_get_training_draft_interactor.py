"""⑰ 교육 부분을 여는 화면이 미리 채울 것 — 진행 중 프로그램·지난 회차의 다음에 할 것과 고른 항목."""
from datetime import date

from visit.app.dtos.get_training_draft_dto import GetTrainingDraftQuery
from visit.app.use_cases.get_training_draft_interactor import GetTrainingDraftInteractor
from visit.domain.entities.training import Reaction, TrainingRecord
from visit.domain.entities.visit_record import VisitRecord
from visit.tests.helpers.builders import ctx, kst
from visit.tests.helpers.fakes import FakePrograms, FakeRecords, FakeVisits


class _World:
    def __init__(self):
        self.visits = FakeVisits()
        self.records = FakeRecords(self.visits)
        self.programs = FakePrograms(self.records)
        self.interactor = GetTrainingDraftInteractor(self.visits, self.programs)

    def past(self, day, program_id=None, next_plan=None, activities=(), reactions=(), pet_id=101):
        at = kst(11, day, 11)
        visit = self.visits.seed(pet_id=pet_id, starts_at=at, status="completed", started_at=at)
        self.records.seed(VisitRecord(
            visit_id=visit.id, weight_kg=None, care_note=None, internal_note=None, payment_method=None,
            total_amount=None, items=(), media=(), version=1, created_by_member_id=7, updated_by_member_id=7,
            training=TrainingRecord(program_id, None, tuple(activities), tuple(Reaction(o, lv) for o, lv in reactions),
                                    None, False, "비밀 메모", next_plan, None)))
        return visit

    def today(self, day=20, pet_id=101):
        return self.visits.seed(pet_id=pet_id, starts_at=kst(11, day, 11), status="in_progress",
                                started_at=kst(11, day, 11))

    async def draft(self, visit):
        return await self.interactor.get_training_draft(GetTrainingDraftQuery(ctx=ctx(), visit_id=visit.id))


async def test_진행_중이_하나면_그것을_고르고_지난_다음에_할_것이_목표가_된다():
    w = _World()
    program = w.programs.seed(pet_id=101)
    w.programs.seed(pet_id=101, ended_on=date(2026, 10, 1))   # 끝낸 것은 고르지 않는다
    w.past(3, program.id, next_plan="수건 대 보기")
    w.past(5, program.id, next_plan="드라이 소리 듣기")
    w.past(6, None, next_plan="이어지지 않은 기록의 계획")
    draft = await w.draft(w.today())
    assert (draft.program_id, draft.goal) == (program.id, "드라이 소리 듣기")
    assert [(p.id, p.title, p.next_session_no) for p in draft.programs] == [(program.id, "교육 1", 3)]


async def test_진행_중이_둘이면_고르지_않고_목표는_그_아이의_지난_회차에서_온다():
    w = _World()
    a, b = w.programs.seed(pet_id=101), w.programs.seed(pet_id=101, name="입질")
    w.past(3, a.id, next_plan="가")
    w.past(5, b.id, next_plan="나")
    draft = await w.draft(w.today())
    assert (draft.program_id, draft.goal) == (None, "나")
    assert [(p.id, p.title, p.next_session_no) for p in draft.programs] == [(a.id, "교육 1", 2), (b.id, "입질", 2)]


async def test_진행_중인_것이_없으면_빈_목록이고_목표는_지난_회차에서_온다():
    w = _World()
    w.past(3, None, next_plan="이어지지 않은 계획")
    draft = await w.draft(w.today())
    assert (draft.programs, draft.program_id, draft.goal) == ((), None, "이어지지 않은 계획")


async def test_지난_회차에_고른_항목을_준다():
    w = _World()
    program = w.programs.seed(pet_id=101)
    w.past(3, program.id, activities=[1], reactions=[(8, 4)])
    w.past(5, program.id, activities=[2, 3], reactions=[(9, 1), (10, 2)])
    draft = await w.draft(w.today())
    assert (draft.activity_ids, draft.situation_ids) == ((2, 3), (9, 10))


async def test_아이_없는_방문은_빈_초안():
    w = _World()
    w.programs.seed(pet_id=101)
    draft = await w.draft(w.visits.seed(pet_id=None, starts_at=kst(11, 20, 11), status="in_progress",
                                        started_at=kst(11, 20, 11)))
    assert (draft.programs, draft.program_id, draft.goal, draft.activity_ids, draft.situation_ids) == (
        (), None, None, (), ())


async def test_이_방문보다_뒤의_회차는_보지_않는다():
    w = _World()
    program = w.programs.seed(pet_id=101)
    w.past(3, program.id, next_plan="앞선 계획", activities=[1])
    visit = w.today(day=10)
    w.past(15, program.id, next_plan="뒤의 계획", activities=[2])   # 옛 방문의 기록을 나중에 적는 경우
    draft = await w.draft(visit)
    assert (draft.goal, draft.activity_ids) == ("앞선 계획", (1,))
    assert draft.programs[0].next_session_no == 2   # 이 방문은 둘째 회차가 된다 — 뒤의 회차는 셋째가 된다


async def test_지난_회차가_없으면_목표도_항목도_비어_있다():
    w = _World()
    program = w.programs.seed(pet_id=101)
    draft = await w.draft(w.today())
    assert (draft.program_id, draft.goal, draft.activity_ids, draft.situation_ids) == (program.id, None, (), ())
    assert draft.programs[0].next_session_no == 1
