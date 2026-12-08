from __future__ import annotations

from core.database import DbSession
from visit.app.ports.input.get_training_form_use_case import GetTrainingFormUseCase
from visit.app.use_cases.get_training_form_interactor import GetTrainingFormInteractor
from visit.dependencies.visit_wiring import build_training_form_repository


def get_get_training_form_use_case(db: DbSession) -> GetTrainingFormUseCase:
    return GetTrainingFormInteractor(build_training_form_repository(db))
