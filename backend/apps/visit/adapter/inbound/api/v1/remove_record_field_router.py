from fastapi import APIRouter, Depends, Response

from core.shop_guard import require_permission
from hub.app.dtos.shop_context import ShopContext
from visit.adapter.inbound.api.path_params import RecordFieldId
from visit.app.dtos.remove_record_field_dto import RemoveRecordFieldCommand
from visit.app.ports.input.remove_record_field_use_case import RemoveRecordFieldUseCase
from visit.dependencies.remove_record_field_provider import get_remove_record_field_use_case

remove_record_field_router = APIRouter(prefix="/v1/shops", tags=["visits"])


@remove_record_field_router.delete("/{shop_id}/record-fields/{field_id}", status_code=204)
async def remove_record_field(
    field_id: RecordFieldId,
    ctx: ShopContext = Depends(require_permission("shop:update")),
    use_case: RemoveRecordFieldUseCase = Depends(get_remove_record_field_use_case),
) -> Response:
    await use_case.remove_record_field(RemoveRecordFieldCommand(ctx=ctx, field_id=field_id))
    return Response(status_code=204)
