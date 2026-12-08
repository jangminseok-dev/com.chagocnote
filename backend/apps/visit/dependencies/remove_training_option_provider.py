from __future__ import annotations

from core.database import DbSession
from visit.app.ports.input.remove_training_option_use_case import RemoveTrainingOptionUseCase
from visit.app.use_cases.remove_training_option_interactor import RemoveTrainingOptionInteractor
from visit.dependencies.visit_wiring import build_training_form_repository
from visit.domain.services.visit_schedule import utc_now


def get_remove_training_option_use_case(db: DbSession) -> RemoveTrainingOptionUseCase:
    return RemoveTrainingOptionInteractor(build_training_form_repository(db), now=utc_now)
