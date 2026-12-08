from fastapi import APIRouter, Depends

from core.shop_guard import require_permission
from hub.app.dtos.shop_context import ShopContext
from visit.adapter.inbound.api.path_params import PetId
from visit.adapter.inbound.api.schemas.create_program_schema import CreateProgramRequestSchema
from visit.adapter.inbound.api.schemas.program_input import to_baseline
from visit.adapter.inbound.api.schemas.program_schema import ProgramSchema
from visit.app.dtos.create_program_dto import CreateProgramCommand
from visit.app.ports.input.create_program_use_case import CreateProgramUseCase
from visit.dependencies.create_program_provider import get_create_program_use_case

create_program_router = APIRouter(prefix="/v1/shops", tags=["visits"])


@create_program_router.post("/{shop_id}/pets/{pet_id}/training-programs", response_model=ProgramSchema, status_code=201)
async def create_program(
    pet_id: PetId,
    body: CreateProgramRequestSchema,
    ctx: ShopContext = Depends(require_permission("record:write")),
    use_case: CreateProgramUseCase = Depends(get_create_program_use_case),
) -> ProgramSchema:
    view = await use_case.create_program(CreateProgramCommand(
        ctx=ctx, pet_id=pet_id, name=body.name, goal=body.goal, background=body.background,
        started_on=body.started_on, baseline=to_baseline(body.baseline), attach_past=body.attach_past))
    return ProgramSchema.of(view)
