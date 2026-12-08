from __future__ import annotations

from visit.app.dtos.add_training_option_dto import AddTrainingOptionCommand
from visit.app.ports.input.add_training_option_use_case import AddTrainingOptionUseCase
from visit.app.ports.output.training_form_repository import TrainingFormRepository
from visit.domain.entities.training import LISTS, TrainingOption
from visit.domain.errors import VisitInputError
from visit.domain.services.training_form import check_option


class AddTrainingOptionInteractor(AddTrainingOptionUseCase):
    def __init__(self, form: TrainingFormRepository) -> None:
        self._form = form

    async def add_training_option(self, command: AddTrainingOptionCommand) -> TrainingOption:
        if command.list not in LISTS:
            raise VisitInputError("목록이 올바르지 않습니다.")
        existing = sum(1 for o in await self._form.list_options(command.ctx) if o.list == command.list)
        check_option(command.label, existing)
        return await self._form.add_option(command.ctx, command.list, command.label)
