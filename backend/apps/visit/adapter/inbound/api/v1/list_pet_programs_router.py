from fastapi import APIRouter, Depends

from core.shop_guard import get_shop_context
from hub.app.dtos.shop_context import ShopContext
from visit.adapter.inbound.api.path_params import PetId
from visit.adapter.inbound.api.schemas.list_pet_programs_schema import ProgramListSchema
from visit.app.dtos.list_pet_programs_dto import ListPetProgramsQuery
from visit.app.ports.input.list_pet_programs_use_case import ListPetProgramsUseCase
from visit.dependencies.list_pet_programs_provider import get_list_pet_programs_use_case

list_pet_programs_router = APIRouter(prefix="/v1/shops", tags=["visits"])


@list_pet_programs_router.get("/{shop_id}/pets/{pet_id}/training-programs", response_model=ProgramListSchema)
async def list_pet_programs(
    pet_id: PetId,
    ctx: ShopContext = Depends(get_shop_context),
    use_case: ListPetProgramsUseCase = Depends(get_list_pet_programs_use_case),
) -> ProgramListSchema:
    return ProgramListSchema.of(await use_case.list_pet_programs(ListPetProgramsQuery(ctx=ctx, pet_id=pet_id)))
