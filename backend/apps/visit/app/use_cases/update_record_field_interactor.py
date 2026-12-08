from __future__ import annotations

from visit.app.dtos.update_record_field_dto import UpdateRecordFieldCommand
from visit.app.ports.input.update_record_field_use_case import UpdateRecordFieldUseCase
from visit.app.ports.output.training_form_repository import TrainingFormRepository
from visit.domain.entities.training import RecordField
from visit.domain.errors import RecordFieldNotFoundError
from visit.domain.services.training_form import check_field


class UpdateRecordFieldInteractor(UpdateRecordFieldUseCase):
    """이름·단위·알림장에 보이기·순서를 바꾼다. 종류와 부분은 만든 뒤 바꾸지 못한다."""

    def __init__(self, form: TrainingFormRepository) -> None:
        self._form = form

    async def update_record_field(self, command: UpdateRecordFieldCommand) -> RecordField:
        field = (await self._form.fields_by_ids(command.ctx, [command.field_id])).get(command.field_id)
        if field is None or field.removed:
            raise RecordFieldNotFoundError("칸을 찾을 수 없습니다.")
        check_field(field.section, field.kind, command.label, command.unit, existing=0)   # 개수 한도는 더할 때만 본다
        return await self._form.update_field(
            command.ctx, command.field_id, command.label, command.unit, command.report_visible, command.position
        )
