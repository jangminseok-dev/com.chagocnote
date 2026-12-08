from __future__ import annotations

from dataclasses import dataclass

from hub.app.dtos.shop_context import ShopContext


@dataclass(frozen=True)
class GetProgramQuery:
    ctx: ShopContext
    program_id: int
