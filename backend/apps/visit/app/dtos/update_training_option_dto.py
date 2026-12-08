from __future__ import annotations

from dataclasses import dataclass

from hub.app.dtos.shop_context import ShopContext


@dataclass(frozen=True)
class UpdateTrainingOptionCommand:
    ctx: ShopContext
    option_id: int
    label: str
    position: int
    hidden: bool
