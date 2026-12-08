"""⑰ 교육 기록의 값들 — 기록의 교육 부분, 매장이 더하는 칸, 프로그램. 저장하는 방법은 모른다."""
from __future__ import annotations

from dataclasses import dataclass
from datetime import date, datetime
from decimal import Decimal

ACTIVITY = "activity"     # 한 것
SITUATION = "situation"   # 상황
LISTS = (ACTIVITY, SITUATION)

GROOMING = "grooming"     # 칸이 놓이는 부분 — 미용
TRAINING = "training"     # 교육
SECTIONS = (GROOMING, TRAINING)

FIELD_KINDS = ("text", "number", "check")


@dataclass(frozen=True)
class TrainingOption:
    """한 것·상황 목록의 항목 하나. 기본 항목은 code 가 있고 이름을 바꿔도 같은 항목이다."""

    id: int
    list: str
    code: str | None
    label: str
    position: int
    hidden: bool
    removed: bool


@dataclass(frozen=True)
class Reaction:
    """상황 하나의 긴장 정도(0~5)."""

    option_id: int
    level: int


@dataclass(frozen=True)
class TrainingRecord:
    """기록의 교육 부분. 있으면 열려 있는 것이고 회차로 센다 — 칸이 다 비어도 그렇다."""

    program_id: int | None
    goal: str | None
    activity_ids: tuple[int, ...]
    reactions: tuple[Reaction, ...]
    tension: int | None   # 그날 전체. 0 과 None 은 다르다
    stopped: bool
    note: str | None        # 매장 안에서만
    next_plan: str | None   # 매장 안에서만
    homework: str | None


@dataclass(frozen=True)
class RecordField:
    """매장이 더한 칸. 종류는 만든 뒤 바꾸지 못한다."""

    id: int
    section: str
    label: str
    kind: str
    unit: str | None
    report_visible: bool
    position: int
    removed: bool


@dataclass(frozen=True)
class FieldValue:
    """매장 칸의 값. 종류에 맞는 칸 하나만 채운다."""

    field_id: int
    text: str | None = None
    number: Decimal | None = None
    checked: bool | None = None


@dataclass(frozen=True)
class FieldSetting:
    """기본 칸 하나의 매장 설정. label 이 None 이면 기본 이름이다."""

    code: str
    label: str | None
    hidden: bool
    report_visible: bool


@dataclass(frozen=True)
class TrainingProgram:
    """아이 하나의 교육 프로그램. 끝낸 것은 ended_on 이 있다."""

    id: int
    shop_id: int
    customer_id: int
    pet_id: int
    name: str | None
    goal: str | None
    background: str | None
    started_on: date
    ended_on: date | None
    end_note: str | None
    baseline: tuple[Reaction, ...]   # 시작할 때의 상황별 긴장 정도 — 공개하지 않는다
    version: int

    @property
    def active(self) -> bool:
        return self.ended_on is None


@dataclass(frozen=True)
class Session:
    """프로그램에 이어진 교육 부분 하나 — 회차를 세고 처음과 지금을 보는 재료."""

    visit_id: int
    starts_at: datetime
    training: TrainingRecord


@dataclass(frozen=True)
class Progress:
    """상황 하나의 처음과 지금. 값이 하나뿐이면 now 는 None 이다."""

    option_id: int
    first: int
    now: int | None
