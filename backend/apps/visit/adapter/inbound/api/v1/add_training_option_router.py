from fastapi import APIRouter, Depends

from core.shop_guard import require_permission
from hub.app.dtos.shop_context import ShopContext
from visit.adapter.inbound.api.schemas.add_training_option_schema import AddTrainingOptionRequestSchema
from visit.adapter.inbound.api.schemas.get_training_form_schema import TrainingOptionSchema
from visit.app.dtos.add_training_option_dto import AddTrainingOptionCommand
from visit.app.ports.input.add_training_option_use_case import AddTrainingOptionUseCase
from visit.dependencies.add_training_option_provider import get_add_training_option_use_case

add_training_option_router = APIRouter(prefix="/v1/shops", tags=["visits"])


@add_training_option_router.post("/{shop_id}/training-options", response_model=TrainingOptionSchema, status_code=201)
async def add_training_option(
    body: AddTrainingOptionRequestSchema,
    ctx: ShopContext = Depends(require_permission("record:write")),   # 직원도 현장에서 항목을 더한다
    use_case: AddTrainingOptionUseCase = Depends(get_add_training_option_use_case),
) -> TrainingOptionSchema:
    option = await use_case.add_training_option(AddTrainingOptionCommand(ctx=ctx, list=body.list, label=body.label))
    return TrainingOptionSchema.of(option)
