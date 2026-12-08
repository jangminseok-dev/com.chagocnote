from __future__ import annotations

from visit.app.dtos.add_record_field_dto import AddRecordFieldCommand
from visit.app.ports.input.add_record_field_use_case import AddRecordFieldUseCase
from visit.app.ports.output.training_form_repository import TrainingFormRepository
from visit.domain.entities.training import RecordField
from visit.domain.services.training_form import check_field


class AddRecordFieldInteractor(AddRecordFieldUseCase):
    def __init__(self, form: TrainingFormRepository) -> None:
        self._form = form

    async def add_record_field(self, command: AddRecordFieldCommand) -> RecordField:
        existing = sum(1 for f in await self._form.list_fields(command.ctx) if f.section == command.section)
        check_field(command.section, command.kind, command.label, command.unit, existing)
        return await self._form.add_field(
            command.ctx, command.section, command.label, command.kind, command.unit, command.report_visible
        )
