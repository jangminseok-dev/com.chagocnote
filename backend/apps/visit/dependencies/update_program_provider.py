from __future__ import annotations

from fastapi import Depends

from core.database import DbSession
from hub.app.ports.customer_directory_port import CustomerDirectoryPort
from hub.app.ports.domain_event_port import DomainEventPort
from visit.app.ports.input.update_program_use_case import UpdateProgramUseCase
from visit.app.use_cases.update_program_interactor import UpdateProgramInteractor
from visit.dependencies.hub_ports import get_customer_directory, get_domain_events
from visit.dependencies.visit_wiring import build_training_form_repository, build_training_program_repository
from visit.domain.services.visit_schedule import utc_now


def get_update_program_use_case(
    db: DbSession,
    directory: CustomerDirectoryPort = Depends(get_customer_directory),
    events: DomainEventPort = Depends(get_domain_events),
) -> UpdateProgramUseCase:
    return UpdateProgramInteractor(
        build_training_program_repository(db), directory, build_training_form_repository(db), events, utc_now)
