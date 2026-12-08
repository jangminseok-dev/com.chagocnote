from __future__ import annotations

from core.database import DbSession
from visit.app.ports.input.add_record_field_use_case import AddRecordFieldUseCase
from visit.app.use_cases.add_record_field_interactor import AddRecordFieldInteractor
from visit.dependencies.visit_wiring import build_training_form_repository


def get_add_record_field_use_case(db: DbSession) -> AddRecordFieldUseCase:
    return AddRecordFieldInteractor(build_training_form_repository(db))
