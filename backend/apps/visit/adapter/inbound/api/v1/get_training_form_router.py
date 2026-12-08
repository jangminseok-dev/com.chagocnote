from fastapi import APIRouter, Depends

from core.shop_guard import get_shop_context
from hub.app.dtos.shop_context import ShopContext
from visit.adapter.inbound.api.schemas.get_training_form_schema import TrainingFormSchema
from visit.app.dtos.get_training_form_dto import GetTrainingFormQuery
from visit.app.ports.input.get_training_form_use_case import GetTrainingFormUseCase
from visit.dependencies.get_training_form_provider import get_get_training_form_use_case

get_training_form_router = APIRouter(prefix="/v1/shops", tags=["visits"])


@get_training_form_router.get("/{shop_id}/training-form", response_model=TrainingFormSchema)
async def get_training_form(
    ctx: ShopContext = Depends(get_shop_context),
    use_case: GetTrainingFormUseCase = Depends(get_get_training_form_use_case),
) -> TrainingFormSchema:
    return TrainingFormSchema.of(await use_case.get_training_form(GetTrainingFormQuery(ctx=ctx)))
