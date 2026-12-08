from fastapi import APIRouter, Depends

from core.shop_guard import get_shop_context
from hub.app.dtos.shop_context import ShopContext
from visit.adapter.inbound.api.path_params import ProgramId
from visit.adapter.inbound.api.schemas.program_schema import ProgramSchema
from visit.app.dtos.get_program_dto import GetProgramQuery
from visit.app.ports.input.get_program_use_case import GetProgramUseCase
from visit.dependencies.get_program_provider import get_get_program_use_case

get_program_router = APIRouter(prefix="/v1/shops", tags=["visits"])


@get_program_router.get("/{shop_id}/training-programs/{program_id}", response_model=ProgramSchema)
async def get_program(
    program_id: ProgramId,
    ctx: ShopContext = Depends(get_shop_context),
    use_case: GetProgramUseCase = Depends(get_get_program_use_case),
) -> ProgramSchema:
    return ProgramSchema.of(await use_case.get_program(GetProgramQuery(ctx=ctx, program_id=program_id)))
