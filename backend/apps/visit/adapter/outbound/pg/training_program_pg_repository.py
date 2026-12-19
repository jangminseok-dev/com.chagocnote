from __future__ import annotations

from collections.abc import Sequence
from datetime import date, datetime

from sqlalchemy import delete, insert, select, update
from sqlalchemy.ext.asyncio import AsyncSession

from hub.app.dtos.shop_context import ShopContext
from visit.adapter.outbound.mappers.training_mapper import to_program
from visit.adapter.outbound.orm.training_orm import (
    TrainingProgramOrm,
    TrainingProgramReactionOrm,
    VisitTrainingRecordOrm,
)
from visit.adapter.outbound.orm.visit_orm import VisitOrm, VisitRecordOrm
from visit.adapter.outbound.pg.visit_record_pg_repository import VisitRecordPgRepository
from visit.app.ports.output.training_program_repository import TrainingProgramRepository
from visit.domain.entities.training import Reaction, Session, TrainingProgram
from visit.domain.errors import ProgramNotFoundError
from visit.domain.state.visit_status import STARTED_STATUSES


class TrainingProgramPgRepository(TrainingProgramRepository):
    """training_programs 와 그 처음 긴장 정도. 회차는 기록의 교육 부분(visit_training_records)을 방문과 이어 읽는다 —
    미용을 시작한 방문만 센다."""

    def __init__(self, session: AsyncSession) -> None:
        self._session = session

    async def _read(self, rows: Sequence[TrainingProgramOrm]) -> list[TrainingProgram]:
        baselines: dict[int, list[TrainingProgramReactionOrm]] = {row.id: [] for row in rows}
        if baselines:
            for reaction in (await self._session.execute(
                select(TrainingProgramReactionOrm).where(TrainingProgramReactionOrm.program_id.in_(baselines))
                .order_by(TrainingProgramReactionOrm.program_id, TrainingProgramReactionOrm.option_id)
                .execution_options(populate_existing=True)
            )).scalars():
                baselines[reaction.program_id].append(reaction)
        return [to_program(row, baselines[row.id]) for row in rows]

    async def _one(self, ctx: ShopContext, program_id: int, lock: bool) -> TrainingProgram:
        query = select(TrainingProgramOrm).where(
            TrainingProgramOrm.id == program_id, TrainingProgramOrm.shop_id == ctx.shop_id,
        ).execution_options(populate_existing=True)
        row = (await self._session.execute(query.with_for_update() if lock else query)).scalar_one_or_none()
        if row is None:
            raise ProgramNotFoundError("프로그램을 찾을 수 없습니다.")
        return (await self._read([row]))[0]

    async def get(self, ctx: ShopContext, program_id: int) -> TrainingProgram:
        return await self._one(ctx, program_id, lock=False)

    async def lock(self, ctx: ShopContext, program_id: int) -> TrainingProgram:
        return await self._one(ctx, program_id, lock=True)

    async def list_for_pet(self, ctx: ShopContext, pet_id: int) -> list[TrainingProgram]:
        rows = (await self._session.execute(
            select(TrainingProgramOrm)
            .where(TrainingProgramOrm.shop_id == ctx.shop_id, TrainingProgramOrm.pet_id == pet_id)
            .order_by(TrainingProgramOrm.id)
            .execution_options(populate_existing=True)
        )).scalars().all()
        return await self._read(rows)

    async def _write_baseline(self, program_id: int, baseline: Sequence[Reaction]) -> None:
        await self._session.execute(
            delete(TrainingProgramReactionOrm).where(TrainingProgramReactionOrm.program_id == program_id))
        if baseline:
            await self._session.execute(
                insert(TrainingProgramReactionOrm),
                [dict(program_id=program_id, option_id=r.option_id, level=r.level) for r in baseline])

    async def create(
        self, ctx: ShopContext, pet_id: int, customer_id: int, name: str | None, goal: str | None,
        background: str | None, started_on: date, baseline: Sequence[Reaction], member_id: int,
    ) -> TrainingProgram:
        program_id = (await self._session.execute(
            insert(TrainingProgramOrm).values(
                shop_id=ctx.shop_id, customer_id=customer_id, pet_id=pet_id, name=name, goal=goal,
                background=background, started_on=started_on, created_by_member_id=member_id,
            ).returning(TrainingProgramOrm.id)
        )).scalar_one()
        await self._write_baseline(program_id, baseline)
        return await self.get(ctx, program_id)

    async def save(self, ctx: ShopContext, program: TrainingProgram) -> TrainingProgram:
        updated = (await self._session.execute(
            update(TrainingProgramOrm)
            .where(TrainingProgramOrm.id == program.id, TrainingProgramOrm.shop_id == ctx.shop_id)
            .values(name=program.name, goal=program.goal, background=program.background,
                    started_on=program.started_on, ended_on=program.ended_on, end_note=program.end_note,
                    version=program.version)
            .returning(TrainingProgramOrm.id)
        )).scalar_one_or_none()
        if updated is None:
            raise ProgramNotFoundError("프로그램을 찾을 수 없습니다.")
        await self._write_baseline(program.id, program.baseline)
        return await self.get(ctx, program.id)

    async def delete(self, ctx: ShopContext, program_id: int) -> None:
        deleted = (await self._session.execute(
            delete(TrainingProgramOrm)
            .where(TrainingProgramOrm.id == program_id, TrainingProgramOrm.shop_id == ctx.shop_id)
            .returning(TrainingProgramOrm.id)
        )).scalar_one_or_none()
        if deleted is None:
            raise ProgramNotFoundError("프로그램을 찾을 수 없습니다.")
        self._session.expire_all()   # DB 가 풀어 준 이음(SET NULL)을 세션이 옛 값으로 들고 있지 않게

    async def _sessions_of(
        self, ctx: ShopContext, *where, newest_first: bool = False, limit: int | None = None,
    ) -> list[Session]:
        """미용을 시작한 이 매장의 방문 가운데 where 에 드는 교육 부분. 기본은 (starts_at, visit_id) 순이다."""
        order = (VisitOrm.starts_at.desc(), VisitOrm.id.desc()) if newest_first else (VisitOrm.starts_at, VisitOrm.id)
        heads = (await self._session.execute(
            select(VisitOrm.id, VisitOrm.starts_at)
            .join(VisitTrainingRecordOrm, VisitTrainingRecordOrm.visit_id == VisitOrm.id)
            .where(VisitOrm.shop_id == ctx.shop_id, VisitOrm.status.in_(list(STARTED_STATUSES)), *where)
            .order_by(*order).limit(limit)
        )).all()
        trainings = await VisitRecordPgRepository(self._session).read_trainings([h.id for h in heads])
        return [Session(visit_id=h.id, starts_at=h.starts_at, training=trainings[h.id]) for h in heads]

    async def sessions(self, ctx: ShopContext, program_ids: Sequence[int]) -> dict[int, list[Session]]:
        found: dict[int, list[Session]] = {i: [] for i in program_ids}
        if not program_ids:
            return found
        for session in await self._sessions_of(ctx, VisitTrainingRecordOrm.program_id.in_(program_ids)):
            found[session.training.program_id].append(session)
        return found

    async def unlinked_sessions(self, ctx: ShopContext, pet_id: int) -> list[Session]:
        return await self._sessions_of(ctx, VisitOrm.pet_id == pet_id, VisitTrainingRecordOrm.program_id.is_(None))

    async def attach(self, ctx: ShopContext, program_id: int, visit_ids: Sequence[int]) -> None:
        linked = (await self._session.execute(
            update(VisitTrainingRecordOrm)
            .where(VisitTrainingRecordOrm.visit_id.in_(
                select(VisitOrm.id).where(VisitOrm.shop_id == ctx.shop_id, VisitOrm.id.in_(visit_ids))))
            .values(program_id=program_id)
            .returning(VisitTrainingRecordOrm.visit_id)
        )).scalars().all()
        # 이음도 기록을 바꾼 것이다 — 이음 전에 읽은 화면의 저장이 이음을 조용히 풀지 않고 버전 충돌이 되게.
        if linked:
            await self._session.execute(
                update(VisitRecordOrm).where(VisitRecordOrm.visit_id.in_(linked))
                .values(version=VisitRecordOrm.version + 1)
            )
        self._session.expire_all()

    async def recent_sessions(self, ctx: ShopContext, pet_id: int, before: datetime, limit: int) -> list[Session]:
        return await self._sessions_of(
            ctx, VisitOrm.pet_id == pet_id, VisitOrm.starts_at < before, newest_first=True, limit=limit)

    async def clear_texts(self, ctx: ShopContext, customer_id: int) -> None:
        await self._session.execute(
            update(TrainingProgramOrm)
            .where(TrainingProgramOrm.shop_id == ctx.shop_id, TrainingProgramOrm.customer_id == customer_id)
            .values(name=None, goal=None, background=None, end_note=None)
        )

    async def pet_has_programs(self, ctx: ShopContext, pet_id: int) -> bool:
        stmt = select(TrainingProgramOrm.id).where(
            TrainingProgramOrm.shop_id == ctx.shop_id, TrainingProgramOrm.pet_id == pet_id)
        return (await self._session.execute(select(stmt.exists()))).scalar_one()
