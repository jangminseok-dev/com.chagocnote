from __future__ import annotations

from dataclasses import dataclass

from hub.app.dtos.shop_context import ShopContext


@dataclass(frozen=True)
class CreateMenuCommand:
    ctx: ShopContext
    name: str
    default_duration_minutes: int | None
    price: int | None
    is_training: bool = False
