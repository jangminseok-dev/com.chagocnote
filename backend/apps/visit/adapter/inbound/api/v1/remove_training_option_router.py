from fastapi import APIRouter, Depends, Response

from core.shop_guard import require_permission
from hub.app.dtos.shop_context import ShopContext
from visit.adapter.inbound.api.path_params import TrainingOptionId
from visit.app.dtos.remove_training_option_dto import RemoveTrainingOptionCommand
from visit.app.ports.input.remove_training_option_use_case import RemoveTrainingOptionUseCase
from visit.dependencies.remove_training_option_provider import get_remove_training_option_use_case

remove_training_option_router = APIRouter(prefix="/v1/shops", tags=["visits"])


@remove_training_option_router.delete("/{shop_id}/training-options/{option_id}", status_code=204)
async def remove_training_option(
    option_id: TrainingOptionId,
    ctx: ShopContext = Depends(require_permission("shop:update")),
    use_case: RemoveTrainingOptionUseCase = Depends(get_remove_training_option_use_case),
) -> Response:
    await use_case.remove_training_option(RemoveTrainingOptionCommand(ctx=ctx, option_id=option_id))
    return Response(status_code=204)
