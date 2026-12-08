from fastapi import APIRouter, Depends

from core.shop_guard import require_permission
from hub.app.dtos.shop_context import ShopContext
from visit.adapter.inbound.api.path_params import RecordFieldId
from visit.adapter.inbound.api.schemas.get_training_form_schema import RecordFieldSchema
from visit.adapter.inbound.api.schemas.update_record_field_schema import UpdateRecordFieldRequestSchema
from visit.app.dtos.update_record_field_dto import UpdateRecordFieldCommand
from visit.app.ports.input.update_record_field_use_case import UpdateRecordFieldUseCase
from visit.dependencies.update_record_field_provider import get_update_record_field_use_case

update_record_field_router = APIRouter(prefix="/v1/shops", tags=["visits"])


@update_record_field_router.put("/{shop_id}/record-fields/{field_id}", response_model=RecordFieldSchema)
async def update_record_field(
    field_id: RecordFieldId,
    body: UpdateRecordFieldRequestSchema,
    ctx: ShopContext = Depends(require_permission("shop:update")),
    use_case: UpdateRecordFieldUseCase = Depends(get_update_record_field_use_case),
) -> RecordFieldSchema:
    field = await use_case.update_record_field(
        UpdateRecordFieldCommand(ctx=ctx, field_id=field_id, label=body.label, unit=body.unit,
                                 report_visible=body.report_visible, position=body.position)
    )
    return RecordFieldSchema.of(field)
