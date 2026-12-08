"""프로그램의 처음 긴장 정도에 실은 상황 항목을 확인한다 — 이 매장의 상황 항목이어야 한다(끈 것·지운 것도 받는다)."""
from __future__ import annotations

from collections.abc import Sequence

from hub.app.dtos.shop_context import ShopContext
from visit.app.ports.output.training_form_repository import TrainingFormRepository
from visit.domain.entities.training import SITUATION, Reaction
from visit.domain.errors import TrainingRefError


async def check_baseline_refs(ctx: ShopContext, baseline: Sequence[Reaction], form: TrainingFormRepository) -> None:
    options = await form.options_by_ids(ctx, [r.option_id for r in baseline])
    if any(r.option_id not in options or options[r.option_id].list != SITUATION for r in baseline):
        raise TrainingRefError("고른 프로그램·항목·칸을 찾을 수 없습니다. 다시 불러와 주세요.")
