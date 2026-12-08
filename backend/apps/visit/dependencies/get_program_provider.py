from __future__ import annotations

from core.database import DbSession
from visit.app.ports.input.get_program_use_case import GetProgramUseCase
from visit.app.use_cases.get_program_interactor import GetProgramInteractor
from visit.dependencies.visit_wiring import build_training_form_repository, build_training_program_repository


def get_get_program_use_case(db: DbSession) -> GetProgramUseCase:
    return GetProgramInteractor(build_training_program_repository(db), build_training_form_repository(db))
