from __future__ import annotations

from dataclasses import dataclass

from hub.app.dtos.shop_context import ShopContext


@dataclass(frozen=True)
class GetTrainingDraftQuery:
    ctx: ShopContext
    visit_id: int


@dataclass(frozen=True)
class DraftProgramView:
    id: int
    title: str
    next_session_no: int   # 이 방문이 그 프로그램에 이어지면 몇 회차가 되는가


@dataclass(frozen=True)
class TrainingDraftView:
    """교육 부분을 열 때 미리 채울 것. 아이 없는 방문이면 전부 비어 있다."""

    programs: tuple[DraftProgramView, ...]   # 진행 중인 것만
    program_id: int | None                   # 진행 중이 하나일 때 그것
    goal: str | None                         # 지난 회차의 다음에 할 것
    activity_ids: tuple[int, ...]            # 지난 회차에 고른 것
    situation_ids: tuple[int, ...]
