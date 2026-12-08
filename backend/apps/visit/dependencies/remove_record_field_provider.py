from __future__ import annotations

from core.database import DbSession
from visit.app.ports.input.remove_record_field_use_case import RemoveRecordFieldUseCase
from visit.app.use_cases.remove_record_field_interactor import RemoveRecordFieldInteractor
from visit.dependencies.visit_wiring import build_training_form_repository
from visit.domain.services.visit_schedule import utc_now


def get_remove_record_field_use_case(db: DbSession) -> RemoveRecordFieldUseCase:
    return RemoveRecordFieldInteractor(build_training_form_repository(db), now=utc_now)
