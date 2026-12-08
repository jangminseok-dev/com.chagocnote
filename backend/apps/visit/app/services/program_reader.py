"""프로그램을 보여 줄 모양으로 조립한다 — 상세(처음과 지금·회차 목록)와 기록 응답의 프로그램 제목·회차.

회차와 처음 → 지금은 저장하지 않고 읽을 때마다 이어진 교육 부분으로 센다(그래서 기록을 지우거나 방문을 취소하면
남은 것으로 다시 매겨진다). 제목의 차례(`교육 N`)는 그 아이의 프로그램을 ID 순으로 센 것이다.
"""
from __future__ import annotations

from collections.abc import Sequence

from hub.app.dtos.shop_context import ShopContext
from visit.app.dtos.program_view_dto import ProgramView, ProgressView, ReactionLevelView, SessionView
from visit.app.ports.output.training_form_repository import TrainingFormRepository
from visit.app.ports.output.training_program_repository import TrainingProgramRepository
from visit.domain.entities.training import Session, TrainingProgram
from visit.domain.entities.visit_record import VisitRecord
from visit.domain.services.program_rules import note_head
from visit.domain.services.training_rules import first_and_now, program_title, session_numbers
from visit.domain.services.visit_schedule import local_date


def order_of(program_id: int, pet_programs: Sequence[TrainingProgram]) -> int:
    """그 아이의 프로그램(ID 순) 가운데 몇 번째인가 — 지운 프로그램은 빠진 채로 센다."""
    return [p.id for p in pet_programs].index(program_id) + 1


async def describe_program(
    ctx: ShopContext, program: TrainingProgram, order: int, sessions: Sequence[Session], form: TrainingFormRepository,
) -> ProgramView:
    numbers = session_numbers(sessions)
    progress = first_and_now(program.baseline, sessions)
    ids = {r.option_id for r in program.baseline} | {p.option_id for p in progress} | {
        a for s in sessions for a in s.training.activity_ids}
    options = await form.options_by_ids(ctx, sorted(ids))

    def by_position(option_id: int) -> tuple[int, int]:
        return options[option_id].position, option_id

    return ProgramView(
        id=program.id, pet_id=program.pet_id, title=program_title(program.name, order), name=program.name,
        goal=program.goal, background=program.background, started_on=program.started_on,
        ended_on=program.ended_on, end_note=program.end_note, active=program.active, version=program.version,
        baseline=tuple(
            ReactionLevelView(r.option_id, options[r.option_id].label, r.level)
            for r in sorted(program.baseline, key=lambda r: by_position(r.option_id))),
        progress=tuple(
            ProgressView(p.option_id, options[p.option_id].label, p.first, p.now)
            for p in sorted(progress, key=lambda p: by_position(p.option_id))),
        sessions=tuple(
            SessionView(
                visit_id=s.visit_id, session_no=numbers[s.visit_id], date=local_date(s.starts_at, ctx.timezone),
                activities=tuple(options[a].label for a in sorted(s.training.activity_ids, key=by_position)),
                tension=s.training.tension, stopped=s.training.stopped, note_head=note_head(s.training.note))
            for s in sorted(sessions, key=lambda s: numbers[s.visit_id], reverse=True)),
    )


async def session_info(
    ctx: ShopContext, record: VisitRecord, programs: TrainingProgramRepository,
) -> tuple[str | None, int | None]:
    """기록 응답에 실을 (프로그램 제목, 회차). 프로그램에 잇지 않았거나 회차로 세지 않는 방문이면 None."""
    training = record.training
    if training is None or training.program_id is None:
        return None, None
    program = await programs.get(ctx, training.program_id)
    order = 0 if program.name else order_of(program.id, await programs.list_for_pet(ctx, program.pet_id))
    numbers = session_numbers((await programs.sessions(ctx, [program.id]))[program.id])
    return program_title(program.name, order), numbers.get(record.visit_id)
