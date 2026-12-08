from __future__ import annotations

from dataclasses import dataclass

from hub.app.dtos.shop_context import ShopContext


@dataclass(frozen=True)
class AddRecordFieldCommand:
    ctx: ShopContext
    section: str
    kind: str
    label: str
    unit: str | None
    report_visible: bool
