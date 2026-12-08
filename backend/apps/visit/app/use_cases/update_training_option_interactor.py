from __future__ import annotations

from visit.app.dtos.update_training_option_dto import UpdateTrainingOptionCommand
from visit.app.ports.input.update_training_option_use_case import UpdateTrainingOptionUseCase
from visit.app.ports.output.training_form_repository import TrainingFormRepository
from visit.domain.entities.training import TrainingOption
from visit.domain.services.training_form import check_option


class UpdateTrainingOptionInteractor(UpdateTrainingOptionUseCase):
    """이름·순서·끄기를 바꾼다. 기본 항목도 이름을 바꿀 수 있다(같은 항목이다)."""

    def __init__(self, form: TrainingFormRepository) -> None:
        self._form = form

    async def update_training_option(self, command: UpdateTrainingOptionCommand) -> TrainingOption:
        check_option(command.label, existing=0)   # 개수 한도는 더할 때만 본다
        return await self._form.update_option(
            command.ctx, command.option_id, command.label, command.position, command.hidden
        )
