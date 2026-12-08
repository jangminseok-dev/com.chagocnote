from __future__ import annotations

from core.database import DbSession
from visit.app.ports.input.get_training_draft_use_case import GetTrainingDraftUseCase
from visit.app.use_cases.get_training_draft_interactor import GetTrainingDraftInteractor
from visit.dependencies.visit_wiring import build_training_program_repository, build_visit_repository


def get_get_training_draft_use_case(db: DbSession) -> GetTrainingDraftUseCase:
    return GetTrainingDraftInteractor(build_visit_repository(db), build_training_program_repository(db))
