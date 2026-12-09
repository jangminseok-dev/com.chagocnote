from __future__ import annotations

from dataclasses import dataclass
from datetime import datetime


@dataclass(frozen=True)
class RestingFacts:
    """저절로 쉬는 아이를 세는 데 쓰는 사실. visit 이 내주고 customer 가 센다."""

    since: datetime | None            # 기준일 0시(매장 시간대, aware). 자동 전환이 꺼져 있으면 None
    months: int | None                # 매장이 정한 개월 수. 꺼져 있으면 None
    active_pet_ids: frozenset[int]    # since 이후에 시작하는 방문(예약됨·미용 중·완료)이 있는 아이


NO_REST = RestingFacts(since=None, months=None, active_pet_ids=frozenset())
