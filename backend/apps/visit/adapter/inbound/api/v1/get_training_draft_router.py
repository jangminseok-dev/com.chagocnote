from fastapi import APIRouter, Depends

from core.shop_guard import get_shop_context
from hub.app.dtos.shop_context import ShopContext
from visit.adapter.inbound.api.path_params import VisitId
from visit.adapter.inbound.api.schemas.get_training_draft_schema import TrainingDraftSchema
from visit.app.dtos.get_training_draft_dto import GetTrainingDraftQuery
from visit.app.ports.input.get_training_draft_use_case import GetTrainingDraftUseCase
from visit.dependencies.get_training_draft_provider import get_get_training_draft_use_case

get_training_draft_router = APIRouter(prefix="/v1/shops", tags=["visits"])


@get_training_draft_router.get("/{shop_id}/visits/{visit_id}/training-draft", response_model=TrainingDraftSchema)
async def get_training_draft(
    visit_id: VisitId,
    ctx: ShopContext = Depends(get_shop_context),
    use_case: GetTrainingDraftUseCase = Depends(get_get_training_draft_use_case),
) -> TrainingDraftSchema:
    return TrainingDraftSchema.of(await use_case.get_training_draft(GetTrainingDraftQuery(ctx=ctx, visit_id=visit_id)))
