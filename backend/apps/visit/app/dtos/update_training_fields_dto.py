from __future__ import annotations

from dataclasses import dataclass

from hub.app.dtos.shop_context import ShopContext
from visit.domain.entities.training import FieldSetting


@dataclass(frozen=True)
class UpdateTrainingFieldsCommand:
    """기본 칸 설정을 통째로 바꾼다(PUT) — 넘기지 않은 칸은 기본값으로 돌아간다."""

    ctx: ShopContext
    settings: tuple[FieldSetting, ...]
