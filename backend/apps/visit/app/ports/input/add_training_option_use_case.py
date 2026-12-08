from __future__ import annotations

from abc import ABC, abstractmethod

from visit.app.dtos.add_training_option_dto import AddTrainingOptionCommand
from visit.domain.entities.training import TrainingOption


class AddTrainingOptionUseCase(ABC):
    @abstractmethod
    async def add_training_option(self, command: AddTrainingOptionCommand) -> TrainingOption: ...
