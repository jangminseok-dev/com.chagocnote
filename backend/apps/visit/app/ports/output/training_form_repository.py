from __future__ import annotations

from abc import ABC, abstractmethod
from collections.abc import Sequence
from datetime import datetime

from hub.app.dtos.shop_context import ShopContext
from visit.domain.entities.training import FieldSetting, RecordField, TrainingOption


class TrainingFormRepository(ABC):
    """⑰ 기록 양식 — 한 것·상황 목록, 기본 칸의 매장 설정, 매장이 더한 칸. 항목·칸은 지울 때 행을 남긴다(지난 기록이 가리킨다)."""

    @abstractmethod
    async def ensure_defaults(self, ctx: ShopContext) -> None:
        """기본 항목 가운데 이 매장에 없는 것만 넣는다(코드로 가린다). 두 번 불러도 같다."""

    @abstractmethod
    async def list_options(self, ctx: ShopContext) -> list[TrainingOption]:
        """지운 것을 뺀 두 목록의 항목. (list, position, id) 순."""

    @abstractmethod
    async def options_by_ids(self, ctx: ShopContext, ids: Sequence[int]) -> dict[int, TrainingOption]:
        """지운 것도 `removed=True` 로 돌려준다. 다른 매장의 것은 없다."""

    @abstractmethod
    async def add_option(self, ctx: ShopContext, list: str, label: str) -> TrainingOption:
        """그 목록의 맨 뒤에 매장이 더한 항목(code 없음)을 넣는다."""

    @abstractmethod
    async def update_option(
        self, ctx: ShopContext, option_id: int, label: str, position: int, hidden: bool
    ) -> TrainingOption:
        """그 한 줄만 바꾼다. 없거나 지웠거나 다른 매장이면 TrainingOptionNotFoundError."""

    @abstractmethod
    async def remove_option(self, ctx: ShopContext, option_id: int, now: datetime) -> None:
        """removed_at 을 채운다(이미 지웠으면 처음 시각을 지킨다). 없거나 다른 매장이면 TrainingOptionNotFoundError."""

    @abstractmethod
    async def field_overrides(self, ctx: ShopContext) -> list[FieldSetting]:
        """매장이 바꾼 기본 칸만."""

    @abstractmethod
    async def replace_field_overrides(self, ctx: ShopContext, settings: Sequence[FieldSetting]) -> None:
        """통째로 바꾼다 — 넘기지 않은 칸은 기본값으로 돌아간다."""

    @abstractmethod
    async def list_fields(self, ctx: ShopContext) -> list[RecordField]:
        """지운 것을 뺀 매장 칸. (section, position, id) 순."""

    @abstractmethod
    async def fields_by_ids(self, ctx: ShopContext, ids: Sequence[int]) -> dict[int, RecordField]:
        """지운 것도 `removed=True` 로 돌려준다. 다른 매장의 것은 없다."""

    @abstractmethod
    async def add_field(
        self, ctx: ShopContext, section: str, label: str, kind: str, unit: str | None, report_visible: bool
    ) -> RecordField:
        """그 부분의 맨 뒤에 넣는다."""

    @abstractmethod
    async def update_field(
        self, ctx: ShopContext, field_id: int, label: str, unit: str | None, report_visible: bool, position: int
    ) -> RecordField:
        """종류·부분은 바꾸지 못한다. 없거나 지웠거나 다른 매장이면 RecordFieldNotFoundError."""

    @abstractmethod
    async def remove_field(self, ctx: ShopContext, field_id: int, now: datetime) -> None:
        """removed_at 을 채운다. 없거나 다른 매장이면 RecordFieldNotFoundError."""
