from fastapi import APIRouter, Depends

from core.shop_guard import require_permission
from hub.app.dtos.shop_context import ShopContext
from visit.adapter.inbound.api.schemas.add_record_field_schema import AddRecordFieldRequestSchema
from visit.adapter.inbound.api.schemas.get_training_form_schema import RecordFieldSchema
from visit.app.dtos.add_record_field_dto import AddRecordFieldCommand
from visit.app.ports.input.add_record_field_use_case import AddRecordFieldUseCase
from visit.dependencies.add_record_field_provider import get_add_record_field_use_case

add_record_field_router = APIRouter(prefix="/v1/shops", tags=["visits"])


@add_record_field_router.post("/{shop_id}/record-fields", response_model=RecordFieldSchema, status_code=201)
async def add_record_field(
    body: AddRecordFieldRequestSchema,
    ctx: ShopContext = Depends(require_permission("shop:update")),
    use_case: AddRecordFieldUseCase = Depends(get_add_record_field_use_case),
) -> RecordFieldSchema:
    field = await use_case.add_record_field(
        AddRecordFieldCommand(ctx=ctx, section=body.section, kind=body.kind, label=body.label, unit=body.unit,
                              report_visible=body.report_visible)
    )
    return RecordFieldSchema.of(field)
