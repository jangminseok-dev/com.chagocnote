from __future__ import annotations

from fastapi import Depends

from core.database import DbSession
from hub.app.ports.customer_directory_port import CustomerDirectoryPort
from hub.app.ports.domain_event_port import DomainEventPort
from visit.app.ports.input.delete_program_use_case import DeleteProgramUseCase
from visit.app.use_cases.delete_program_interactor import DeleteProgramInteractor
from visit.dependencies.hub_ports import get_customer_directory, get_domain_events
from visit.dependencies.visit_wiring import build_training_program_repository


def get_delete_program_use_case(
    db: DbSession,
    directory: CustomerDirectoryPort = Depends(get_customer_directory),
    events: DomainEventPort = Depends(get_domain_events),
) -> DeleteProgramUseCase:
    return DeleteProgramInteractor(build_training_program_repository(db), directory, events)
