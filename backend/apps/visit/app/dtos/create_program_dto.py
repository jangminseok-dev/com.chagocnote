from __future__ import annotations

from dataclasses import dataclass
from datetime import date

from hub.app.dtos.shop_context import ShopContext
from visit.domain.entities.training import Reaction


@dataclass(frozen=True)
class CreateProgramCommand:
    ctx: ShopContext
    pet_id: int
    name: str | None
    goal: str | None
    background: str | None
    started_on: date | None   # None 이면 매장 시간대의 오늘
    baseline: tuple[Reaction, ...]
    attach_past: bool         # 잇지 않은 지난 교육 부분을 모두 잇는다
