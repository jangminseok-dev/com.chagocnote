from __future__ import annotations

from dataclasses import dataclass, field
from decimal import Decimal


@dataclass(frozen=True)
class RecordItemView:
    menu_id: int
    name: str
    amount: int


@dataclass(frozen=True)
class RecordMediaView:
    """붙은 사진·영상 하나와 그 읽기 URL. 영상은 display_url 이 없고 thumb_url 이 포스터다."""

    media_id: int
    kind: str
    phase: str
    sort_order: int
    original_url: str
    display_url: str | None
    thumb_url: str
    width: int
    height: int
    duration_seconds: int | None


@dataclass(frozen=True)
class OptionView:
    """고른 한 것 하나. 끄거나 지운 항목도 이름과 함께 나온다."""

    id: int
    label: str


@dataclass(frozen=True)
class ReactionView:
    option_id: int
    label: str
    level: int


@dataclass(frozen=True)
class TrainingView:
    """기록의 교육 부분(⑰). program_title·session_no 는 프로그램을 이을 때(Task 5) 채운다."""

    program_id: int | None
    program_title: str | None
    session_no: int | None
    goal: str | None
    activities: list[OptionView]
    reactions: list[ReactionView]
    tension: int | None
    stopped: bool
    note: str | None
    next_plan: str | None
    homework: str | None


@dataclass(frozen=True)
class FieldValueView:
    """매장 칸의 값. 지운 칸도 이름과 함께 나온다."""

    field_id: int
    section: str
    label: str
    kind: str
    unit: str | None
    text: str | None
    number: Decimal | None
    checked: bool | None


@dataclass(frozen=True)
class RecordView:
    """방문 상세의 '오늘의 케어'와 기록 화면이 쓰는 기록 전체. version 은 다음 PUT 에 그대로 돌려보낸다."""

    visit_id: int
    weight_kg: Decimal | None
    care_note: str | None
    internal_note: str | None
    payment_method: str | None
    total_amount: int | None
    items: list[RecordItemView]
    media: list[RecordMediaView]   # 전 → 후, 각각 순서대로
    version: int
    training: TrainingView | None = None
    field_values: list[FieldValueView] = field(default_factory=list)
