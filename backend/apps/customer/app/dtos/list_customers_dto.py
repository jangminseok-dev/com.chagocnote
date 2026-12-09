from __future__ import annotations

from dataclasses import dataclass

from customer.app.dtos.customer_search_dto import SortKey
from hub.app.dtos.shop_context import ShopContext


@dataclass(frozen=True)
class ListCustomersQuery:
    ctx: ShopContext
    q: str | None
    sort: SortKey
    include_passed: bool
    cursor: str | None
    hide_resting: bool = False   # 쉬는 아이를 카드와 수에서 뺀다(검색어·include_passed 가 있으면 무시)


@dataclass(frozen=True)
class PetSummaryView:
    pet_id: int
    name: str
    species: str
    breed: str
    age_label: str
    has_conditions: bool
    passed_away: bool
    resting: bool       # 직접 쉬게 뒀거나 오래 오지 않은 아이
    photo: str | None   # 프로필 사진 썸네일 URL


@dataclass(frozen=True)
class FamilyCardView:
    """가족 카드 — 보호자 이름과 가린 번호, 그 아래 반려동물 줄."""

    customer_id: int
    name: str
    phone_masked: str
    pets: list[PetSummaryView]
    caution: bool = False   # 살아 있는 주의 표시가 있다(③-B). 사유는 상세에서만 준다


@dataclass(frozen=True)
class CustomerListView:
    items: list[FamilyCardView]
    next_cursor: str | None
    pet_count: int
