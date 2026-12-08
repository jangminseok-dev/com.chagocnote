from __future__ import annotations

from dataclasses import dataclass

from hub.app.dtos.shop_context import ShopContext


@dataclass(frozen=True)
class UpdateRecordFieldCommand:
    """종류와 부분은 바꾸지 못한다 — 칸이 없다."""

    ctx: ShopContext
    field_id: int
    label: str
    unit: str | None
    report_visible: bool
    position: int
