from __future__ import annotations

from collections.abc import Sequence
from datetime import datetime

from sqlalchemy import delete, func, insert, select, text, update
from sqlalchemy.dialects.postgresql import insert as pg_insert
from sqlalchemy.ext.asyncio import AsyncSession

from hub.app.dtos.shop_context import ShopContext
from visit.adapter.outbound.mappers.training_mapper import to_field, to_option, to_setting
from visit.adapter.outbound.orm.training_orm import RecordFieldOrm, TrainingFieldOverrideOrm, TrainingOptionOrm
from visit.app.ports.output.training_form_repository import TrainingFormRepository
from visit.domain.entities.training import FieldSetting, RecordField, TrainingOption
from visit.domain.errors import RecordFieldNotFoundError, TrainingOptionNotFoundError
from visit.domain.services.training_form import DEFAULT_OPTIONS

_MAX_POSITION = 999   # 순서값의 상한 — 맨 뒤에 넣을 때 넘지 않는다


class TrainingFormPgRepository(TrainingFormRepository):
    def __init__(self, session: AsyncSession) -> None:
        self._session = session

    async def ensure_defaults(self, ctx: ShopContext) -> None:
        rows = [
            {"shop_id": ctx.shop_id, "list": list_, "code": code, "label": label, "position": position}
            for list_, items in DEFAULT_OPTIONS.items()
            for position, (code, label) in enumerate(items)
        ]
        await self._session.execute(
            pg_insert(TrainingOptionOrm).values(rows)
            .on_conflict_do_nothing(index_elements=["shop_id", "list", "code"], index_where=text("code IS NOT NULL"))
        )

    async def list_options(self, ctx: ShopContext) -> list[TrainingOption]:
        rows = (
            await self._session.execute(
                select(TrainingOptionOrm)
                .where(TrainingOptionOrm.shop_id == ctx.shop_id, TrainingOptionOrm.removed_at.is_(None))
                .order_by(TrainingOptionOrm.list, TrainingOptionOrm.position, TrainingOptionOrm.id)
                .execution_options(populate_existing=True)
            )
        ).scalars()
        return [to_option(row) for row in rows]

    async def options_by_ids(self, ctx: ShopContext, ids: Sequence[int]) -> dict[int, TrainingOption]:
        if not ids:
            return {}
        rows = (
            await self._session.execute(
                select(TrainingOptionOrm)
                .where(TrainingOptionOrm.shop_id == ctx.shop_id, TrainingOptionOrm.id.in_(ids))
                .execution_options(populate_existing=True)
            )
        ).scalars()
        return {row.id: to_option(row) for row in rows}

    async def add_option(self, ctx: ShopContext, list: str, label: str) -> TrainingOption:
        last = (
            select(func.least(func.coalesce(func.max(TrainingOptionOrm.position), -1) + 1, _MAX_POSITION))
            .where(TrainingOptionOrm.shop_id == ctx.shop_id, TrainingOptionOrm.list == list,
                   TrainingOptionOrm.removed_at.is_(None))
            .scalar_subquery()
        )
        option_id = (
            await self._session.execute(
                insert(TrainingOptionOrm)
                .values(shop_id=ctx.shop_id, list=list, code=None, label=label, position=last)
                .returning(TrainingOptionOrm.id)
            )
        ).scalar_one()
        return (await self.options_by_ids(ctx, [option_id]))[option_id]

    async def update_option(
        self, ctx: ShopContext, option_id: int, label: str, position: int, hidden: bool
    ) -> TrainingOption:
        updated = (
            await self._session.execute(
                update(TrainingOptionOrm)
                .where(TrainingOptionOrm.id == option_id, TrainingOptionOrm.shop_id == ctx.shop_id,
                       TrainingOptionOrm.removed_at.is_(None))
                .values(label=label, position=position, hidden=hidden)
                .returning(TrainingOptionOrm.id)
            )
        ).scalar_one_or_none()
        if updated is None:
            raise TrainingOptionNotFoundError("항목을 찾을 수 없습니다.")
        return (await self.options_by_ids(ctx, [option_id]))[option_id]

    async def remove_option(self, ctx: ShopContext, option_id: int, now: datetime) -> None:
        touched = (
            await self._session.execute(
                update(TrainingOptionOrm)
                .where(TrainingOptionOrm.id == option_id, TrainingOptionOrm.shop_id == ctx.shop_id)
                .values(removed_at=func.coalesce(TrainingOptionOrm.removed_at, now))
                .returning(TrainingOptionOrm.id)
            )
        ).scalar_one_or_none()
        if touched is None:
            raise TrainingOptionNotFoundError("항목을 찾을 수 없습니다.")

    async def field_overrides(self, ctx: ShopContext) -> list[FieldSetting]:
        rows = (
            await self._session.execute(
                select(TrainingFieldOverrideOrm)
                .where(TrainingFieldOverrideOrm.shop_id == ctx.shop_id)
                .order_by(TrainingFieldOverrideOrm.code)
                .execution_options(populate_existing=True)
            )
        ).scalars()
        return [to_setting(row) for row in rows]

    async def replace_field_overrides(self, ctx: ShopContext, settings: Sequence[FieldSetting]) -> None:
        await self._session.execute(
            delete(TrainingFieldOverrideOrm).where(TrainingFieldOverrideOrm.shop_id == ctx.shop_id)
        )
        if settings:
            await self._session.execute(
                insert(TrainingFieldOverrideOrm),
                [{"shop_id": ctx.shop_id, "code": s.code, "label": s.label, "hidden": s.hidden,
                  "report_visible": s.report_visible} for s in settings],
            )
        self._session.expire_all()   # 지우고 다시 넣은 행을 세션이 옛 값으로 들고 있지 않게

    async def list_fields(self, ctx: ShopContext) -> list[RecordField]:
        rows = (
            await self._session.execute(
                select(RecordFieldOrm)
                .where(RecordFieldOrm.shop_id == ctx.shop_id, RecordFieldOrm.removed_at.is_(None))
                .order_by(RecordFieldOrm.section, RecordFieldOrm.position, RecordFieldOrm.id)
                .execution_options(populate_existing=True)
            )
        ).scalars()
        return [to_field(row) for row in rows]

    async def fields_by_ids(self, ctx: ShopContext, ids: Sequence[int]) -> dict[int, RecordField]:
        if not ids:
            return {}
        rows = (
            await self._session.execute(
                select(RecordFieldOrm)
                .where(RecordFieldOrm.shop_id == ctx.shop_id, RecordFieldOrm.id.in_(ids))
                .execution_options(populate_existing=True)
            )
        ).scalars()
        return {row.id: to_field(row) for row in rows}

    async def add_field(
        self, ctx: ShopContext, section: str, label: str, kind: str, unit: str | None, report_visible: bool
    ) -> RecordField:
        last = (
            select(func.least(func.coalesce(func.max(RecordFieldOrm.position), -1) + 1, _MAX_POSITION))
            .where(RecordFieldOrm.shop_id == ctx.shop_id, RecordFieldOrm.section == section,
                   RecordFieldOrm.removed_at.is_(None))
            .scalar_subquery()
        )
        field_id = (
            await self._session.execute(
                insert(RecordFieldOrm)
                .values(shop_id=ctx.shop_id, section=section, label=label, kind=kind, unit=unit,
                        report_visible=report_visible, position=last)
                .returning(RecordFieldOrm.id)
            )
        ).scalar_one()
        return (await self.fields_by_ids(ctx, [field_id]))[field_id]

    async def update_field(
        self, ctx: ShopContext, field_id: int, label: str, unit: str | None, report_visible: bool, position: int
    ) -> RecordField:
        updated = (
            await self._session.execute(
                update(RecordFieldOrm)
                .where(RecordFieldOrm.id == field_id, RecordFieldOrm.shop_id == ctx.shop_id,
                       RecordFieldOrm.removed_at.is_(None))
                .values(label=label, unit=unit, report_visible=report_visible, position=position)
                .returning(RecordFieldOrm.id)
            )
        ).scalar_one_or_none()
        if updated is None:
            raise RecordFieldNotFoundError("칸을 찾을 수 없습니다.")
        return (await self.fields_by_ids(ctx, [field_id]))[field_id]

    async def remove_field(self, ctx: ShopContext, field_id: int, now: datetime) -> None:
        touched = (
            await self._session.execute(
                update(RecordFieldOrm)
                .where(RecordFieldOrm.id == field_id, RecordFieldOrm.shop_id == ctx.shop_id)
                .values(removed_at=func.coalesce(RecordFieldOrm.removed_at, now))
                .returning(RecordFieldOrm.id)
            )
        ).scalar_one_or_none()
        if touched is None:
            raise RecordFieldNotFoundError("칸을 찾을 수 없습니다.")
