from __future__ import annotations

from collections.abc import Callable
from datetime import date

from customer.app.dtos.customer_view_dto import PetOverviewView
from customer.app.dtos.get_pet_dto import GetPetQuery
from customer.app.ports.input.get_pet_use_case import GetPetUseCase
from customer.app.ports.output.customer_repository import CustomerRepository
from customer.app.ports.output.pet_repository import PetRepository
from customer.app.services.detail_reader import read_pet_detail
from customer.app.services.pet_photos import pet_photos
from hub.app.dtos.pet_revisit import PetRevisitFact
from hub.app.ports.media_library_port import MediaLibraryPort
from hub.app.ports.visit_ledger_port import VisitLedgerPort


class GetPetInteractor(GetPetUseCase):
    def __init__(
        self, customers: CustomerRepository, pets: PetRepository, ledger: VisitLedgerPort,
        library: MediaLibraryPort, today: Callable[[], date],
    ) -> None:
        self._customers = customers
        self._pets = pets
        self._ledger = ledger
        self._library = library
        self._today = today

    async def get_pet(self, query: GetPetQuery) -> PetOverviewView:
        # 쉬는 아이는 그 아이와 형제만 visit 에 묻는다 — 누가 형제인지 알려면 먼저 읽어야 한다(없는 아이면 여기서 404).
        pet = await self._pets.get(query.ctx, query.pet_id)
        family = await self._pets.list_for_customers(query.ctx, [pet.customer_id])
        rest = await self._ledger.resting(query.ctx, [pet.id, *(p.id for p in family if p.id != pet.id)])
        detail = await read_pet_detail(query.ctx, query.pet_id, self._customers, self._pets, self._today(), rest)
        photos = await pet_photos(query.ctx, [query.pet_id], self._ledger, self._library)
        # 주기는 visit 이 계산한다(⑬) — 직접 정한 값만 넘긴다. customer 는 계산 규칙을 모른다.
        revisit = await self._ledger.pet_revisit(query.ctx, query.pet_id, PetRevisitFact(
            grooming_cycle_weeks=detail.pet.grooming_cycle_weeks, revisit_nudged_on=detail.pet.revisit_nudged_on))
        return PetOverviewView(detail=detail, photo=photos.get(query.pet_id), revisit=revisit,
                                rest_after_months=rest.months)
