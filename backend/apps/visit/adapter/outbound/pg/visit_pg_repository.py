from __future__ import annotations

import base64
import binascii
import json
from collections.abc import Sequence
from contextlib import asynccontextmanager
from datetime import date, datetime, timedelta

from sqlalchemy import and_, any_, delete, func, insert, or_, select, tuple_, update
from sqlalchemy.exc import IntegrityError
from sqlalchemy.ext.asyncio import AsyncSession

from hub.app.dtos.shop_context import ShopContext
from visit.adapter.outbound.mappers.visit_mapper import to_visit
from visit.adapter.outbound.orm.visit_orm import VisitMenuOrm, VisitOrm
from visit.app.ports.output.visit_board_repository import VisitBoardRepository
from visit.app.ports.output.visit_feed_repository import FeedPage, VisitFeedRepository
from visit.app.ports.output.visit_history_repository import VisitHistoryRepository
from visit.app.ports.output.visit_ledger_repository import VisitLedgerRepository
from visit.app.ports.output.visit_write_repository import VisitWriteRepository
from visit.domain.entities.visit import ACTIVE_STATUSES, COMPLETED, IN_PROGRESS, NO_SHOW, RESERVED, Visit
from visit.domain.errors import VisitDuplicateError, VisitInputError, VisitNotFoundError
from visit.domain.services.visit_schedule import MAX_DURATION
from visit.domain.state.visit_state import StatusChange
from visit.domain.state.visit_status import COUNTED_STATUSES, STARTED_STATUSES
from visit.domain.value_objects.new_visit import NewVisit
from visit.domain.value_objects.revisit import RevisitCandidate

_DUPLICATE = {"uq_visits_pet_start_active", "uq_visits_customer_start_active"}


def _encode_feed_cursor(completed_at: datetime, visit_id: int) -> str:
    raw = json.dumps([completed_at.isoformat(), visit_id]).encode()
    return base64.urlsafe_b64encode(raw).decode().rstrip("=")


def _decode_feed_cursor(cursor: str) -> tuple[datetime, int]:
    try:
        completed_at, visit_id = json.loads(base64.urlsafe_b64decode(cursor + "=" * (-len(cursor) % 4)))
        moment = datetime.fromisoformat(completed_at)
        if moment.tzinfo is None or type(visit_id) is not int or not 1 <= visit_id <= 2**63 - 1:
            raise ValueError
        return moment, visit_id
    except (ValueError, TypeError, OverflowError, binascii.Error, UnicodeDecodeError):
        raise VisitInputError("목록 위치(cursor)가 올바르지 않습니다.") from None


def _upcoming(since: datetime):
    """앞으로의 예약 — since(오늘 0시) 이후의 예약됨, 그리고 날짜와 상관없이 미용 중(⑧ 그대로)."""
    return or_(VisitOrm.status == IN_PROGRESS, and_(VisitOrm.status == RESERVED, VisitOrm.starts_at >= since))


class VisitPgRepository(
    VisitWriteRepository, VisitHistoryRepository, VisitLedgerRepository, VisitBoardRepository, VisitFeedRepository,
):
    """visits 표 하나를 여섯 포트로 내놓는다 — 유스케이스는 자기가 쓰는 포트만 받는다(ISP)."""

    def __init__(self, session: AsyncSession) -> None:
        self._session = session

    async def create_many(self, ctx: ShopContext, visits: list[NewVisit]) -> list[Visit]:
        async with self._duplicate_guard():
            ids = []
            for new in visits:
                visit_id = (
                    await self._session.execute(
                        insert(VisitOrm)
                        .values(
                            shop_id=ctx.shop_id, customer_id=new.customer_id, pet_id=new.pet_id,
                            starts_at=new.starts_at, duration_minutes=new.duration_minutes,
                            status=new.status, started_at=new.started_at, memo=new.memo,
                            created_by_member_id=new.created_by_member_id, series_id=new.series_id,
                            status_changed_by_member_id=(
                                new.created_by_member_id if new.started_at is not None else None
                            ),
                        )
                        .returning(VisitOrm.id)
                    )
                ).scalar_one()
                if new.menu_ids:
                    await self._session.execute(
                        insert(VisitMenuOrm), [dict(visit_id=visit_id, menu_id=m) for m in new.menu_ids]
                    )
                ids.append(visit_id)
        return await self._read(ctx, select(VisitOrm).where(VisitOrm.id.in_(ids)))

    async def get(self, ctx: ShopContext, visit_id: int) -> Visit:
        found = await self._read(ctx, select(VisitOrm).where(VisitOrm.id == visit_id))
        if not found:
            raise VisitNotFoundError("방문을 찾을 수 없습니다.")
        return found[0]

    async def get_many(self, ctx: ShopContext, visit_ids: list[int]) -> list[Visit]:
        return await self._read(ctx, select(VisitOrm).where(VisitOrm.id.in_(visit_ids)))

    async def lock(self, ctx: ShopContext, visit_ids: list[int]) -> list[Visit]:
        # ID 오름차순으로 잠근다 — 가족 묶음을 서로 다른 순서로 잠그는 두 요청이 교착에 빠지지 않는다.
        await self._session.execute(
            select(VisitOrm.id)
            .where(VisitOrm.id.in_(visit_ids), VisitOrm.shop_id == ctx.shop_id)
            .order_by(VisitOrm.id)
            .with_for_update()
        )
        return await self.get_many(ctx, visit_ids)

    async def update_details(
        self, ctx: ShopContext, visit_id: int, starts_at: datetime, pet_id: int | None,
        duration_minutes: int, menu_ids: tuple[int, ...], memo: str | None,
    ) -> Visit:
        async with self._duplicate_guard():
            await self._session.execute(
                update(VisitOrm)
                .where(VisitOrm.id == visit_id, VisitOrm.shop_id == ctx.shop_id)
                .values(starts_at=starts_at, pet_id=pet_id, duration_minutes=duration_minutes, memo=memo)
            )
        await self._session.execute(
            delete(VisitMenuOrm).where(
                VisitMenuOrm.visit_id.in_(
                    select(VisitOrm.id).where(VisitOrm.id == visit_id, VisitOrm.shop_id == ctx.shop_id)
                )
            )
        )
        if menu_ids:
            await self._session.execute(
                insert(VisitMenuOrm), [dict(visit_id=visit_id, menu_id=m) for m in menu_ids]
            )
        return await self.get(ctx, visit_id)

    async def reschedule(self, ctx: ShopContext, visit_ids: list[int], starts_at: datetime) -> list[Visit]:
        async with self._duplicate_guard():
            await self._session.execute(
                update(VisitOrm)
                .where(VisitOrm.id.in_(visit_ids), VisitOrm.shop_id == ctx.shop_id)
                .values(starts_at=starts_at)
            )
        return await self.get_many(ctx, visit_ids)

    async def move_each(self, ctx: ShopContext, moves: Sequence[tuple[int, datetime]]) -> list[Visit]:
        async with self._duplicate_guard():
            for visit_id, starts_at in moves:
                await self._session.execute(
                    update(VisitOrm)
                    .where(VisitOrm.id == visit_id, VisitOrm.shop_id == ctx.shop_id)
                    .values(starts_at=starts_at)
                )
        return await self.get_many(ctx, [visit_id for visit_id, _ in moves])

    async def list_series(self, ctx: ShopContext, series_id: int) -> list[Visit]:
        return await self._read(ctx, select(VisitOrm).where(VisitOrm.series_id == series_id))

    async def active_at(self, ctx: ShopContext, customer_id: int, starts: Sequence[datetime]) -> list[Visit]:
        if not starts:
            return []
        return await self._read(
            ctx,
            select(VisitOrm).where(VisitOrm.customer_id == customer_id, VisitOrm.status.in_(ACTIVE_STATUSES),
                                   VisitOrm.starts_at.in_(list(starts))),
        )

    async def set_report_skipped(self, ctx: ShopContext, visit_id: int, at: datetime | None) -> None:
        await self._session.execute(
            update(VisitOrm).where(VisitOrm.id == visit_id, VisitOrm.shop_id == ctx.shop_id)
            .values(report_skipped_at=at)
        )

    async def apply_changes(
        self, ctx: ShopContext, changes: list[tuple[int, StatusChange]], member_id: int
    ) -> list[Visit]:
        async with self._duplicate_guard():
            for visit_id, change in changes:
                await self._session.execute(
                    update(VisitOrm)
                    .where(VisitOrm.id == visit_id, VisitOrm.shop_id == ctx.shop_id)
                    .values(status=change.status, started_at=change.started_at,
                            completed_at=change.completed_at, canceled_at=change.canceled_at,
                            cancel_reason=change.cancel_reason, status_changed_by_member_id=member_id)
                )
        return await self.get_many(ctx, [visit_id for visit_id, _ in changes])

    async def latest_completed_start(self, ctx: ShopContext, customer_id: int) -> datetime | None:
        return (
            await self._session.execute(
                select(func.max(VisitOrm.starts_at)).where(
                    VisitOrm.shop_id == ctx.shop_id, VisitOrm.customer_id == customer_id,
                    VisitOrm.status == COMPLETED,
                )
            )
        ).scalar_one()

    async def latest_completed_start_excluding(
        self, ctx: ShopContext, customer_id: int, pet_id: int | None, exclude_visit_id: int
    ) -> datetime | None:
        whose = VisitOrm.pet_id == pet_id if pet_id is not None else VisitOrm.pet_id.is_(None)
        return (
            await self._session.execute(
                select(func.max(VisitOrm.starts_at)).where(
                    VisitOrm.shop_id == ctx.shop_id, VisitOrm.customer_id == customer_id, whose,
                    VisitOrm.status == COMPLETED, VisitOrm.id != exclude_visit_id,
                )
            )
        ).scalar_one()

    async def list_group(self, ctx: ShopContext, customer_id: int, starts_at: datetime) -> list[Visit]:
        return await self._read(
            ctx, select(VisitOrm).where(VisitOrm.customer_id == customer_id, VisitOrm.starts_at == starts_at)
        )

    async def last_completed_before(
        self, ctx: ShopContext, customer_id: int, pet_id: int | None, before: datetime
    ) -> Visit | None:
        whose = VisitOrm.pet_id == pet_id if pet_id is not None else VisitOrm.pet_id.is_(None)
        found = await self._read(
            ctx,
            select(VisitOrm)
            .where(VisitOrm.customer_id == customer_id, whose, VisitOrm.status == COMPLETED,
                   VisitOrm.starts_at < before)
            .order_by(VisitOrm.starts_at.desc())
            .limit(1),
        )
        return found[0] if found else None

    async def last_completed_of_pet(self, ctx: ShopContext, pet_id: int) -> Visit | None:
        found = await self._read(
            ctx,
            select(VisitOrm)
            .where(VisitOrm.pet_id == pet_id, VisitOrm.status == COMPLETED)
            .order_by(VisitOrm.starts_at.desc())
            .limit(1),
        )
        return found[0] if found else None

    async def latest_started_of_pet(self, ctx: ShopContext, pet_id: int) -> int | None:
        return (
            await self._session.execute(
                select(VisitOrm.id)
                .where(VisitOrm.shop_id == ctx.shop_id, VisitOrm.pet_id == pet_id,
                       VisitOrm.status.in_(STARTED_STATUSES))
                .order_by(VisitOrm.starts_at.desc(), VisitOrm.id.desc())
                .limit(1)
            )
        ).scalar_one_or_none()

    async def completed_days(self, ctx: ShopContext, pet_ids: list[int], per_pet: int) -> dict[int, list[date]]:
        if not pet_ids:
            return {}
        ranked = (
            select(
                VisitOrm.pet_id.label("pet_id"),
                func.date(func.timezone(ctx.timezone, VisitOrm.starts_at)).label("day"),
                func.row_number().over(partition_by=VisitOrm.pet_id, order_by=VisitOrm.starts_at.desc()).label("n"),
            )
            .where(VisitOrm.shop_id == ctx.shop_id, VisitOrm.pet_id.in_(pet_ids), VisitOrm.status == COMPLETED)
            .subquery()
        )
        rows = await self._session.execute(
            select(ranked.c.pet_id, ranked.c.day).where(ranked.c.n <= per_pet).order_by(ranked.c.pet_id, ranked.c.n)
        )
        days: dict[int, list[date]] = {}
        for pet_id, day in rows:
            days.setdefault(pet_id, []).append(day)
        return days

    async def pets_with_upcoming(self, ctx: ShopContext, pet_ids: list[int], since: datetime) -> set[int]:
        if not pet_ids:
            return set()
        rows = await self._session.execute(
            select(VisitOrm.pet_id).distinct().where(
                VisitOrm.shop_id == ctx.shop_id, VisitOrm.pet_id.in_(pet_ids), _upcoming(since),
            )
        )
        return set(rows.scalars())

    async def next_active_after(
        self, ctx: ShopContext, customer_id: int, pet_ids: Sequence[int], after: datetime,
    ) -> datetime | None:
        who = VisitOrm.pet_id.in_(list(pet_ids)) if pet_ids else VisitOrm.pet_id.is_(None)
        return (
            await self._session.execute(
                select(func.min(VisitOrm.starts_at)).where(
                    VisitOrm.shop_id == ctx.shop_id, VisitOrm.customer_id == customer_id, who,
                    VisitOrm.status.in_(ACTIVE_STATUSES), VisitOrm.starts_at > after,
                )
            )
        ).scalar_one()

    async def revisit_candidates(self, ctx: ShopContext, earliest: date, since: datetime) -> list[RevisitCandidate]:
        day = func.date(func.timezone(ctx.timezone, VisitOrm.starts_at))
        latest = (
            select(VisitOrm.pet_id, VisitOrm.id.label("visit_id"), day.label("day"))
            .distinct(VisitOrm.pet_id)
            .where(VisitOrm.shop_id == ctx.shop_id, VisitOrm.pet_id.is_not(None), VisitOrm.status == COMPLETED)
            .order_by(VisitOrm.pet_id, VisitOrm.starts_at.desc(), VisitOrm.id.desc())
            .subquery()
        )
        upcoming = select(VisitOrm.id).where(
            VisitOrm.shop_id == ctx.shop_id, VisitOrm.pet_id == latest.c.pet_id, _upcoming(since))
        rows = await self._session.execute(
            select(latest.c.pet_id, latest.c.visit_id, latest.c.day)
            .where(latest.c.day >= earliest, ~upcoming.exists())
            .order_by(latest.c.day, latest.c.pet_id)
        )
        return [RevisitCandidate(pet_id=p, last_visit_id=v, last_day=d) for p, v, d in rows]

    async def pets_active_since(self, ctx: ShopContext, since: datetime, pet_ids: Sequence[int] | None) -> set[int]:
        stmt = select(VisitOrm.pet_id).distinct().where(
            VisitOrm.shop_id == ctx.shop_id, VisitOrm.pet_id.is_not(None),
            VisitOrm.status.in_(COUNTED_STATUSES), VisitOrm.starts_at >= since,
        )
        if pet_ids is not None:
            if not pet_ids:
                return set()
            stmt = stmt.where(VisitOrm.pet_id == any_(list(pet_ids)))
        return set((await self._session.execute(stmt)).scalars())

    async def pet_has_visits(self, ctx: ShopContext, pet_id: int, active_only: bool) -> bool:
        stmt = select(VisitOrm.id).where(VisitOrm.shop_id == ctx.shop_id, VisitOrm.pet_id == pet_id)
        if active_only:
            stmt = stmt.where(VisitOrm.status.in_(ACTIVE_STATUSES))
        return (await self._session.execute(select(stmt.exists()))).scalar_one()

    async def customer_has_active(self, ctx: ShopContext, customer_id: int) -> bool:
        stmt = select(VisitOrm.id).where(
            VisitOrm.shop_id == ctx.shop_id, VisitOrm.customer_id == customer_id,
            VisitOrm.status.in_(ACTIVE_STATUSES),
        )
        return (await self._session.execute(select(stmt.exists()))).scalar_one()

    async def list_active_from(
        self, ctx: ShopContext, customer_id: int, since: datetime, limit: int
    ) -> list[Visit]:
        return await self._read(
            ctx,
            select(VisitOrm)
            .where(VisitOrm.customer_id == customer_id, VisitOrm.status.in_(ACTIVE_STATUSES),
                   VisitOrm.starts_at >= since)
            .order_by(VisitOrm.starts_at, VisitOrm.id)
            .limit(limit),
        )

    async def clear_memos(self, ctx: ShopContext, customer_id: int) -> None:
        await self._session.execute(
            update(VisitOrm)
            .where(VisitOrm.shop_id == ctx.shop_id, VisitOrm.customer_id == customer_id)
            .values(memo=None)
        )

    async def count_no_show(self, ctx: ShopContext, customer_id: int) -> int:
        return (
            await self._session.execute(
                select(func.count()).where(
                    VisitOrm.shop_id == ctx.shop_id, VisitOrm.customer_id == customer_id,
                    VisitOrm.status == NO_SHOW,
                )
            )
        ).scalar_one()

    async def list_between(self, ctx: ShopContext, start: datetime, end: datetime) -> list[Visit]:
        return await self._read(
            ctx, select(VisitOrm).where(VisitOrm.starts_at >= start, VisitOrm.starts_at < end)
        )

    async def unresolved_before(self, ctx: ShopContext, before: datetime) -> tuple[int, datetime | None]:
        count, oldest = (
            await self._session.execute(
                select(func.count(), func.min(VisitOrm.starts_at)).where(
                    VisitOrm.shop_id == ctx.shop_id, VisitOrm.status == RESERVED,
                    VisitOrm.starts_at < before,
                )
            )
        ).one()
        return count, oldest

    async def list_occupied(self, ctx: ShopContext, start: datetime, end: datetime) -> list[Visit]:
        # 소요는 최대 600분이라 그만큼 앞에서 시작한 방문까지 가져와 끝 시각으로 거른다.
        rows = await self._read(
            ctx,
            select(VisitOrm).where(
                VisitOrm.status.in_(ACTIVE_STATUSES),
                VisitOrm.starts_at >= start - timedelta(minutes=MAX_DURATION),
                VisitOrm.starts_at < end,
            ),
        )
        return [v for v in rows if v.ends_at > start]

    async def list_completed(
        self, ctx: ShopContext, cursor: str | None, limit: int, pet_id: int | None
    ) -> FeedPage:
        stmt = select(VisitOrm.id, VisitOrm.completed_at).where(
            VisitOrm.shop_id == ctx.shop_id, VisitOrm.status == COMPLETED
        )
        if pet_id is not None:
            stmt = stmt.where(VisitOrm.pet_id == pet_id)
        if cursor is not None:
            stmt = stmt.where(tuple_(VisitOrm.completed_at, VisitOrm.id) < tuple_(*_decode_feed_cursor(cursor)))
        rows = (
            await self._session.execute(
                stmt.order_by(VisitOrm.completed_at.desc(), VisitOrm.id.desc()).limit(limit + 1)
            )
        ).all()
        page = rows[:limit]
        found = {v.id: v for v in await self.get_many(ctx, [visit_id for visit_id, _ in page])}
        next_cursor = _encode_feed_cursor(page[-1][1], page[-1][0]) if len(rows) > limit else None
        return FeedPage(visits=[found[visit_id] for visit_id, _ in page], next_cursor=next_cursor)

    async def _read(self, ctx: ShopContext, stmt) -> list[Visit]:
        rows = (
            await self._session.execute(
                stmt.where(VisitOrm.shop_id == ctx.shop_id)
                .order_by(VisitOrm.starts_at, VisitOrm.id)
                .execution_options(populate_existing=True)
            )
        ).scalars().all()
        menus: dict[int, list[int]] = {}
        if rows:
            pairs = await self._session.execute(
                select(VisitMenuOrm.visit_id, VisitMenuOrm.menu_id)
                .where(VisitMenuOrm.visit_id.in_([r.id for r in rows]))
                .order_by(VisitMenuOrm.visit_id, VisitMenuOrm.menu_id)
            )
            for visit_id, menu_id in pairs:
                menus.setdefault(visit_id, []).append(menu_id)
        return [to_visit(row, menus.get(row.id, [])) for row in rows]

    @asynccontextmanager
    async def _duplicate_guard(self):
        """중복 예약 유일 색인 위반을 VISIT_DUPLICATE 로 바꾼다. 세이브포인트라 트랜잭션은 계속 쓸 수 있다.

        같은 예약을 동시에 넣는 두 요청 중 늦은 쪽은 앞선 쪽이 커밋할 때까지 색인에서 기다렸다가 여기서 걸린다.
        """
        try:
            async with self._session.begin_nested():
                yield
        except IntegrityError as exc:
            if getattr(exc.orig.__cause__, "constraint_name", None) in _DUPLICATE:
                raise VisitDuplicateError("같은 시각에 이미 저장된 예약이 있습니다.") from exc
            raise
