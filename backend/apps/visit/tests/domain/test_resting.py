from datetime import date

from visit.domain.services.resting import revisit_earliest, rest_cutoff
from visit.domain.value_objects.revisit_settings import RevisitSettings


def test_기준일은_달력의_달로_뺀다():
    s = RevisitSettings(rest_after_months=6)
    assert rest_cutoff(date(2026, 12, 9), s) == date(2026, 6, 9)
    assert rest_cutoff(date(2026, 8, 31), s) == date(2026, 2, 28)          # 없는 날짜는 그 달의 말일
    assert rest_cutoff(date(2026, 3, 31), RevisitSettings(rest_after_months=1)) == date(2026, 2, 28)
    assert rest_cutoff(date(2026, 3, 9), RevisitSettings(rest_after_months=12)) == date(2025, 3, 9)


def test_자동_전환을_끄면_기준일이_없고_다시_올_때는_한_해다():
    off = RevisitSettings(auto_rest=False)
    assert rest_cutoff(date(2026, 12, 9), off) is None
    assert revisit_earliest(date(2026, 12, 9), off) == date(2025, 12, 9)
    assert revisit_earliest(date(2026, 12, 9), RevisitSettings()) == date(2026, 6, 9)
