from __future__ import annotations

from abc import ABC, abstractmethod

from visit.app.dtos.get_training_form_dto import FieldSettingView
from visit.app.dtos.update_training_fields_dto import UpdateTrainingFieldsCommand


class UpdateTrainingFieldsUseCase(ABC):
    @abstractmethod
    async def update_training_fields(self, command: UpdateTrainingFieldsCommand) -> tuple[FieldSettingView, ...]: ...
