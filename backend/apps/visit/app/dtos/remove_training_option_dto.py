from __future__ import annotations

from dataclasses import dataclass

from hub.app.dtos.shop_context import ShopContext


@dataclass(frozen=True)
class RemoveTrainingOptionCommand:
    ctx: ShopContext
    option_id: int
