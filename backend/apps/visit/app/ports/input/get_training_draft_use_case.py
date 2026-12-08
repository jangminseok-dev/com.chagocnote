from __future__ import annotations

from abc import ABC, abstractmethod

from visit.app.dtos.get_training_draft_dto import GetTrainingDraftQuery, TrainingDraftView


class GetTrainingDraftUseCase(ABC):
    @abstractmethod
    async def get_training_draft(self, query: GetTrainingDraftQuery) -> TrainingDraftView: ...
