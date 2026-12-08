from __future__ import annotations

from visit.app.dtos.get_training_form_dto import FieldSettingView, field_views
from visit.app.dtos.update_training_fields_dto import UpdateTrainingFieldsCommand
from visit.app.ports.input.update_training_fields_use_case import UpdateTrainingFieldsUseCase
from visit.app.ports.output.training_form_repository import TrainingFormRepository
from visit.domain.services.training_form import check_field_settings


class UpdateTrainingFieldsInteractor(UpdateTrainingFieldsUseCase):
    """기본 칸의 이름·끄기·알림장에 보이기를 통째로 바꾼다. 이미 쓴 기록의 값은 그대로다."""

    def __init__(self, form: TrainingFormRepository) -> None:
        self._form = form

    async def update_training_fields(self, command: UpdateTrainingFieldsCommand) -> tuple[FieldSettingView, ...]:
        check_field_settings(command.settings)
        await self._form.replace_field_overrides(command.ctx, command.settings)
        return field_views(await self._form.field_overrides(command.ctx))
