from __future__ import annotations

from fastapi import Depends

from core.database import DbSession
from hub.app.ports.customer_directory_port import CustomerDirectoryPort
from visit.app.ports.input.list_pet_programs_use_case import ListPetProgramsUseCase
from visit.app.use_cases.list_pet_programs_interactor import ListPetProgramsInteractor
from visit.dependencies.hub_ports import get_customer_directory
from visit.dependencies.visit_wiring import build_training_program_repository


def get_list_pet_programs_use_case(
    db: DbSession, directory: CustomerDirectoryPort = Depends(get_customer_directory),
) -> ListPetProgramsUseCase:
    return ListPetProgramsInteractor(build_training_program_repository(db), directory)
