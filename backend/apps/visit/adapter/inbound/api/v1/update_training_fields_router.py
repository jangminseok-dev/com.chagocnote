from fastapi import APIRouter, Depends

from core.shop_guard import require_permission
from hub.app.dtos.shop_context import ShopContext
from visit.adapter.inbound.api.schemas.get_training_form_schema import TrainingFieldsSchema
from visit.adapter.inbound.api.schemas.update_training_fields_schema import UpdateTrainingFieldsRequestSchema
from visit.app.dtos.update_training_fields_dto import UpdateTrainingFieldsCommand
from visit.app.ports.input.update_training_fields_use_case import UpdateTrainingFieldsUseCase
from visit.dependencies.update_training_fields_provider import get_update_training_fields_use_case

update_training_fields_router = APIRouter(prefix="/v1/shops", tags=["visits"])


@update_training_fields_router.put("/{shop_id}/training-form/fields", response_model=TrainingFieldsSchema)
async def update_training_fields(
    body: UpdateTrainingFieldsRequestSchema,
    ctx: ShopContext = Depends(require_permission("shop:update")),
    use_case: UpdateTrainingFieldsUseCase = Depends(get_update_training_fields_use_case),
) -> TrainingFieldsSchema:
    views = await use_case.update_training_fields(UpdateTrainingFieldsCommand(ctx=ctx, settings=body.to_settings()))
    return TrainingFieldsSchema.of(views)
