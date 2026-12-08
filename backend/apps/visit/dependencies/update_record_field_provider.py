from __future__ import annotations

from core.database import DbSession
from visit.app.ports.input.update_record_field_use_case import UpdateRecordFieldUseCase
from visit.app.use_cases.update_record_field_interactor import UpdateRecordFieldInteractor
from visit.dependencies.visit_wiring import build_training_form_repository


def get_update_record_field_use_case(db: DbSession) -> UpdateRecordFieldUseCase:
    return UpdateRecordFieldInteractor(build_training_form_repository(db))
