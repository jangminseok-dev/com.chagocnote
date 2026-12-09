from __future__ import annotations

from abc import ABC, abstractmethod
from collections.abc import Sequence

from hub.app.dtos.pet_revisit import PetRevisitFact, PetRevisitView
from hub.app.dtos.resting import RestingFacts
from hub.app.dtos.shop_context import ShopContext
from hub.app.dtos.upcoming_visit import UpcomingVisit


class VisitLedgerPort(ABC):
    """구현: visit. 사용: customer (반려동물 삭제·무지개다리·고객 익명화의 규칙, 고객 상세, 반려동물 프로필 사진).

    '앞으로의 예약'은 예약됨·미용 중인 방문이다 — 날짜가 지났어도 정리하지 않았으면 여기에 든다.
    customer 는 고객 행을 잠근 **뒤에** 부른다(잠금 순서: 고객 행 → 방문 행). 방문을 쓰는 visit 유스케이스도
    같은 고객 행을 먼저 잠그므로, 확인과 쓰기 사이에 예약이 새로 생기지 않는다.
    """

    @abstractmethod
    async def pet_has_visits(self, ctx: ShopContext, pet_id: int) -> bool:
        """상태와 상관없이 방문이 하나라도 있는가(취소 포함). 교육 프로그램이 하나라도 있어도 참이다(⑰)."""

    @abstractmethod
    async def pet_has_upcoming(self, ctx: ShopContext, pet_id: int) -> bool: ...

    @abstractmethod
    async def customer_has_upcoming(self, ctx: ShopContext, customer_id: int) -> bool: ...

    @abstractmethod
    async def no_show_count(self, ctx: ShopContext, customer_id: int) -> int: ...

    @abstractmethod
    async def upcoming_for_customer(self, ctx: ShopContext, customer_id: int, limit: int) -> list[UpcomingVisit]:
        """오늘(매장 시간대) 이후에 시작하는 앞으로의 예약, 시작 순으로 limit 개."""

    @abstractmethod
    async def clear_customer_memos(self, ctx: ShopContext, customer_id: int) -> None:
        """그 고객 방문들의 메모와 미용 기록의 두 메모(케어·내부)와 교육 글(교육 부분의 글 넷·매장 글 칸의 값·프로그램의 이름·목표·시작할 때의 상태·끝낸 까닭)을 비우고, 그 방문들의 알림장 링크를 끊는다 —
        익명화 때 메모에 남은 개인정보를 지우고(V11, 설계 6.4) 보호자에게 보낸 페이지를 닫는다. 사진은 매장의
        미용 기록이라 남긴다. 부르는 쪽의 트랜잭션 안에서 한다."""

    @abstractmethod
    async def latest_covers(self, ctx: ShopContext, pet_ids: list[int]) -> dict[int, int]:
        """{반려동물 ID: 대표 사진의 media_id} — 사진·영상이 붙은 가장 최근 완료 방문의 대표(후 → 전 → 영상).
        그런 방문이 없는 아이는 빠진다. 반려동물 프로필 사진의 원본이다(설계 8절). 한 번에 묻는다(N+1 없음)."""

    @abstractmethod
    async def pet_revisit(self, ctx: ShopContext, pet_id: int, fact: PetRevisitFact) -> PetRevisitView:
        """그 아이의 미용 주기와 다음 올 때(⑬) — customer 가 가진 사실(직접 정한 주기·안내한 날)을 넘기면 visit 이
        매장의 값과 지난 완료 방문으로 계산하고 안내한 날을 목록과 같은 규칙으로 거른다. 반려동물 상세의 주기 줄의
        원본이다."""

    @abstractmethod
    async def resting(self, ctx: ShopContext, pet_ids: Sequence[int] | None = None) -> RestingFacts:
        """저절로 쉬는 아이를 세는 사실(⑱) — 매장의 기준일 0시와 개월 수, 그 뒤에 시작하는 방문(예약됨·미용 중·완료)이
        있는 아이. pet_ids 가 None 이면 매장 전체, 있으면 그 아이들 가운데서만. 오늘은 구현이 자기 시계로 센다.
        자동 전환이 꺼져 있으면 방문을 읽지 않고 NO_REST 를 준다. 질의는 아이 수와 상관없이 고정이다 — 설정 읽기 하나와 방문 질의 하나."""
