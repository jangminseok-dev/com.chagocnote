from __future__ import annotations

from dataclasses import dataclass
from datetime import date

from hub.app.dtos.shop_context import ShopContext
from visit.domain.entities.training import Reaction


@dataclass(frozen=True)
class UpdateProgramCommand:
    ctx: ShopContext
    program_id: int
    version: int
    name: str | None
    goal: str | None
    background: str | None
    started_on: date
    baseline: tuple[Reaction, ...]
    ended: bool
    end_note: str | None
