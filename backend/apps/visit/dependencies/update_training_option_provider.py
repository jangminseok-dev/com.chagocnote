from __future__ import annotations

from core.database import DbSession
from visit.app.ports.input.update_training_option_use_case import UpdateTrainingOptionUseCase
from visit.app.use_cases.update_training_option_interactor import UpdateTrainingOptionInteractor
from visit.dependencies.visit_wiring import build_training_form_repository


def get_update_training_option_use_case(db: DbSession) -> UpdateTrainingOptionUseCase:
    return UpdateTrainingOptionInteractor(build_training_form_repository(db))
