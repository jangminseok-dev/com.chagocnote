"""프로그램 경로의 아이 확인 — 이 매장의 아이가 아니면 PROGRAM_NOT_FOUND(404)다."""
from __future__ import annotations

from hub.app.dtos.family_brief import PetBrief
from hub.app.dtos.shop_context import ShopContext
from hub.app.ports.customer_directory_port import CustomerDirectoryPort
from visit.domain.errors import ProgramNotFoundError


async def pet_of(ctx: ShopContext, pet_id: int, directory: CustomerDirectoryPort) -> PetBrief:
    """그 아이의 요약. 허브 포트로 읽으므로 customer 스포크를 모른다."""
    brief = (await directory.briefs(ctx, [], [pet_id])).pets.get(pet_id)
    if brief is None:
        raise ProgramNotFoundError("반려동물을 찾을 수 없습니다.")
    return brief


async def customer_of_pet(ctx: ShopContext, pet_id: int, directory: CustomerDirectoryPort) -> int:
    """그 아이의 보호자(고객) ID."""
    return (await pet_of(ctx, pet_id, directory)).customer_id
