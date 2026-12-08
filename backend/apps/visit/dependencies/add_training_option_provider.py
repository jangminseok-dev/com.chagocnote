from __future__ import annotations

from core.database import DbSession
from visit.app.ports.input.add_training_option_use_case import AddTrainingOptionUseCase
from visit.app.use_cases.add_training_option_interactor import AddTrainingOptionInteractor
from visit.dependencies.visit_wiring import build_training_form_repository


def get_add_training_option_use_case(db: DbSession) -> AddTrainingOptionUseCase:
    return AddTrainingOptionInteractor(build_training_form_repository(db))
