from __future__ import annotations

from abc import ABC, abstractmethod
from collections.abc import Sequence
from datetime import date, datetime

from hub.app.dtos.shop_context import ShopContext
from visit.domain.entities.training import Reaction, Session, TrainingProgram


class TrainingProgramRepository(ABC):
    """⑰ 아이별 교육 프로그램과 그 회차. 회차는 저장하지 않는다 — 프로그램에 이어진 교육 부분을 읽어 센다.

    모든 메서드가 ShopContext 의 매장으로 거른다. 잠금 순서는 고객 행 → 방문 행 → 프로그램 행이다.
    """

    @abstractmethod
    async def get(self, ctx: ShopContext, program_id: int) -> TrainingProgram:
        """없거나 다른 매장이면 ProgramNotFoundError."""

    @abstractmethod
    async def lock(self, ctx: ShopContext, program_id: int) -> TrainingProgram:
        """FOR UPDATE 로 잠그고 다시 읽는다. 없거나 다른 매장이면 ProgramNotFoundError."""

    @abstractmethod
    async def list_for_pet(self, ctx: ShopContext, pet_id: int) -> list[TrainingProgram]:
        """그 아이의 프로그램 전부 — ID 순(`교육 N` 의 차례가 이 순서다)."""

    @abstractmethod
    async def create(
        self, ctx: ShopContext, pet_id: int, customer_id: int, name: str | None, goal: str | None,
        background: str | None, started_on: date, baseline: Sequence[Reaction], member_id: int,
    ) -> TrainingProgram: ...

    @abstractmethod
    async def save(self, ctx: ShopContext, program: TrainingProgram) -> TrainingProgram:
        """이름·목표·시작할 때의 상태·날짜·끝낸 까닭·버전을 쓰고 처음 긴장 정도는 통째로 바꾼다.
        없거나 다른 매장이면 ProgramNotFoundError."""

    @abstractmethod
    async def delete(self, ctx: ShopContext, program_id: int) -> None:
        """이어진 기록은 남고 이음만 풀린다(FK SET NULL). 없거나 다른 매장이면 ProgramNotFoundError."""

    @abstractmethod
    async def sessions(self, ctx: ShopContext, program_ids: Sequence[int]) -> dict[int, list[Session]]:
        """프로그램마다 이어진 회차 — 미용을 시작한 방문의 교육 부분, (starts_at, visit_id) 순."""

    @abstractmethod
    async def unlinked_sessions(self, ctx: ShopContext, pet_id: int) -> list[Session]:
        """그 아이의, 프로그램에 잇지 않은 교육 부분. (starts_at, visit_id) 순."""

    @abstractmethod
    async def attach(self, ctx: ShopContext, program_id: int, visit_ids: Sequence[int]) -> None:
        """그 방문들의 교육 부분을 프로그램에 잇고 이은 기록의 버전을 올린다."""

    @abstractmethod
    async def recent_sessions(self, ctx: ShopContext, pet_id: int, before: datetime, limit: int) -> list[Session]:
        """그 아이의 교육 부분 가운데 before 보다 앞선 것 — 프로그램에 이었든 아니든, 늦은 것부터."""

    @abstractmethod
    async def clear_texts(self, ctx: ShopContext, customer_id: int) -> None:
        """그 고객 프로그램의 이름·목표·시작할 때의 상태·끝낸 까닭을 NULL 로 한다(익명화). 날짜·처음 긴장 정도는 남긴다."""

    @abstractmethod
    async def pet_has_programs(self, ctx: ShopContext, pet_id: int) -> bool:
        """그 아이의 프로그램이 하나라도 있는가 — 있으면 아이를 지울 수 없다."""
