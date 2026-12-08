from __future__ import annotations

from abc import ABC, abstractmethod

from visit.app.dtos.update_training_option_dto import UpdateTrainingOptionCommand
from visit.domain.entities.training import TrainingOption


class UpdateTrainingOptionUseCase(ABC):
    @abstractmethod
    async def update_training_option(self, command: UpdateTrainingOptionCommand) -> TrainingOption: ...
