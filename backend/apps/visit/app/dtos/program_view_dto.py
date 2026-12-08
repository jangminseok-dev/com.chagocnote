from __future__ import annotations

from dataclasses import dataclass
from datetime import date


@dataclass(frozen=True)
class ProgramSummaryView:
    """목록의 한 줄 — 회차의 수와 마지막 회차의 날(매장 시간대)."""

    id: int
    title: str
    active: bool
    started_on: date
    ended_on: date | None
    session_count: int
    last_session_on: date | None


@dataclass(frozen=True)
class ProgramListView:
    programs: tuple[ProgramSummaryView, ...]
    unlinked_count: int   # 프로그램에 잇지 않은 교육 부분의 수


@dataclass(frozen=True)
class ReactionLevelView:
    option_id: int
    label: str
    level: int


@dataclass(frozen=True)
class ProgressView:
    """상황 하나의 처음과 지금. 값이 하나뿐이면 now 는 None 이다."""

    option_id: int
    label: str
    first: int
    now: int | None


@dataclass(frozen=True)
class SessionView:
    visit_id: int
    session_no: int
    date: date   # 매장 시간대
    activities: tuple[str, ...]
    tension: int | None
    stopped: bool
    note_head: str | None   # 교육 메모의 앞 80자 — 매장 안에서만 본다


@dataclass(frozen=True)
class ProgramView:
    id: int
    pet_id: int
    title: str
    name: str | None
    goal: str | None
    background: str | None
    started_on: date
    ended_on: date | None
    end_note: str | None
    active: bool
    version: int
    baseline: tuple[ReactionLevelView, ...]
    progress: tuple[ProgressView, ...]
    sessions: tuple[SessionView, ...]   # 최근 것부터
