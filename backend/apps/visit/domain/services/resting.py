"""⑱ 쉬는 아이의 기준일 — 저장하지 않고 읽을 때 센다. 순수 함수만 둔다."""
from __future__ import annotations

import calendar
from datetime import date, timedelta

from visit.domain.value_objects.revisit_settings import RevisitSettings

REVISIT_WITHIN_DAYS = 365   # 자동 전환을 끈 매장에서 '다시 올 때'가 보는 가장 먼 날수


def rest_cutoff(today: date, settings: RevisitSettings) -> date | None:
    """오늘에서 달력의 달로 N개월을 뺀 날. 그 날짜가 없으면 그 달의 말일. 자동 전환이 꺼져 있으면 None."""
    if not settings.auto_rest:
        return None
    index = today.year * 12 + (today.month - 1) - settings.rest_after_months
    year, month = divmod(index, 12)
    month += 1
    return date(year, month, min(today.day, calendar.monthrange(year, month)[1]))


def revisit_earliest(today: date, settings: RevisitSettings) -> date:
    """다시 올 때 후보가 거슬러 볼 가장 이른 날 — 기준일이 있으면 그것, 없으면 한 해 전."""
    return rest_cutoff(today, settings) or today - timedelta(days=REVISIT_WITHIN_DAYS)
