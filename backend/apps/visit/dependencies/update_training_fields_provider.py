from __future__ import annotations

from core.database import DbSession
from visit.app.ports.input.update_training_fields_use_case import UpdateTrainingFieldsUseCase
from visit.app.use_cases.update_training_fields_interactor import UpdateTrainingFieldsInteractor
from visit.dependencies.visit_wiring import build_training_form_repository


def get_update_training_fields_use_case(db: DbSession) -> UpdateTrainingFieldsUseCase:
    return UpdateTrainingFieldsInteractor(build_training_form_repository(db))
