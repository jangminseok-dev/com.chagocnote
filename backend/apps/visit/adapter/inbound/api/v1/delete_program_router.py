from fastapi import APIRouter, Depends, Response

from core.shop_guard import require_permission
from hub.app.dtos.shop_context import ShopContext
from visit.adapter.inbound.api.path_params import ProgramId
from visit.app.dtos.delete_program_dto import DeleteProgramCommand
from visit.app.ports.input.delete_program_use_case import DeleteProgramUseCase
from visit.dependencies.delete_program_provider import get_delete_program_use_case

delete_program_router = APIRouter(prefix="/v1/shops", tags=["visits"])


# 프로그램 지우기는 record:delete(사장)다 — 이어진 기록은 남고 이음만 풀린다.
@delete_program_router.delete("/{shop_id}/training-programs/{program_id}", status_code=204)
async def delete_program(
    program_id: ProgramId,
    ctx: ShopContext = Depends(require_permission("record:delete")),
    use_case: DeleteProgramUseCase = Depends(get_delete_program_use_case),
) -> Response:
    await use_case.delete_program(DeleteProgramCommand(ctx=ctx, program_id=program_id))
    return Response(status_code=204)
