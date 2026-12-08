from fastapi import APIRouter, Depends

from core.shop_guard import require_permission
from hub.app.dtos.shop_context import ShopContext
from visit.adapter.inbound.api.path_params import TrainingOptionId
from visit.adapter.inbound.api.schemas.get_training_form_schema import TrainingOptionSchema
from visit.adapter.inbound.api.schemas.update_training_option_schema import UpdateTrainingOptionRequestSchema
from visit.app.dtos.update_training_option_dto import UpdateTrainingOptionCommand
from visit.app.ports.input.update_training_option_use_case import UpdateTrainingOptionUseCase
from visit.dependencies.update_training_option_provider import get_update_training_option_use_case

update_training_option_router = APIRouter(prefix="/v1/shops", tags=["visits"])


@update_training_option_router.put("/{shop_id}/training-options/{option_id}", response_model=TrainingOptionSchema)
async def update_training_option(
    option_id: TrainingOptionId,
    body: UpdateTrainingOptionRequestSchema,
    ctx: ShopContext = Depends(require_permission("shop:update")),
    use_case: UpdateTrainingOptionUseCase = Depends(get_update_training_option_use_case),
) -> TrainingOptionSchema:
    option = await use_case.update_training_option(
        UpdateTrainingOptionCommand(ctx=ctx, option_id=option_id, label=body.label, position=body.position,
                                    hidden=body.hidden)
    )
    return TrainingOptionSchema.of(option)
