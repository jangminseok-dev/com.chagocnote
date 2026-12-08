from fastapi import APIRouter, Depends

from core.shop_guard import require_permission
from hub.app.dtos.shop_context import ShopContext
from visit.adapter.inbound.api.path_params import ProgramId
from visit.adapter.inbound.api.schemas.program_input import to_baseline
from visit.adapter.inbound.api.schemas.program_schema import ProgramSchema
from visit.adapter.inbound.api.schemas.update_program_schema import UpdateProgramRequestSchema
from visit.app.dtos.update_program_dto import UpdateProgramCommand
from visit.app.ports.input.update_program_use_case import UpdateProgramUseCase
from visit.dependencies.update_program_provider import get_update_program_use_case

update_program_router = APIRouter(prefix="/v1/shops", tags=["visits"])


@update_program_router.put("/{shop_id}/training-programs/{program_id}", response_model=ProgramSchema)
async def update_program(
    program_id: ProgramId,
    body: UpdateProgramRequestSchema,
    ctx: ShopContext = Depends(require_permission("record:write")),
    use_case: UpdateProgramUseCase = Depends(get_update_program_use_case),
) -> ProgramSchema:
    view = await use_case.update_program(UpdateProgramCommand(
        ctx=ctx, program_id=program_id, version=body.version, name=body.name, goal=body.goal,
        background=body.background, started_on=body.started_on, baseline=to_baseline(body.baseline),
        ended=body.ended, end_note=body.end_note))
    return ProgramSchema.of(view)
