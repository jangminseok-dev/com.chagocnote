from __future__ import annotations

from abc import ABC, abstractmethod

from visit.app.dtos.remove_training_option_dto import RemoveTrainingOptionCommand


class RemoveTrainingOptionUseCase(ABC):
    @abstractmethod
    async def remove_training_option(self, command: RemoveTrainingOptionCommand) -> None: ...
