from __future__ import annotations

from abc import ABC, abstractmethod

from visit.app.dtos.get_training_form_dto import GetTrainingFormQuery, TrainingFormView


class GetTrainingFormUseCase(ABC):
    @abstractmethod
    async def get_training_form(self, query: GetTrainingFormQuery) -> TrainingFormView: ...
