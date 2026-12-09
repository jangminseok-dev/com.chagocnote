from __future__ import annotations

from dataclasses import dataclass, field
from datetime import date, datetime
from decimal import Decimal


@dataclass(frozen=True)
class PetCondition:
    """반려동물이 가진 질병 한 항목. label 은 정해진 종류의 이름이다(기타면 '기타')."""

    type_code: str
    label: str
    custom_label: str | None
    note: str | None
    # 지병 행의 ID — 검색 문서의 원본 ID 로 쓴다(⑨). 같은 지병인지 견줄 때는 보지 않는다(수정하면 행이 새로 생긴다).
    condition_id: int = field(default=0, compare=False)


@dataclass(frozen=True)
class Pet:
    id: int
    customer_id: int
    name: str
    species: str
    breed: str
    sex: str
    neutered: bool
    birth_date: date | None
    birth_year: int | None
    weight_kg: Decimal
    no_known_conditions: bool
    memo: str | None
    passed_away_at: datetime | None
    conditions: tuple[PetCondition, ...]
    created_at: datetime   # 등록한 날 — 쉬는 아이를 가를 때 "갓 등록한 아이"를 알아본다. 기본값을 두지 않는다
    grooming_consent_on: date | None = None   # 미용 동의를 가장 최근에 받은 날(③-B)
    grooming_consent_signature_id: int | None = None   # 그날을 찍은 서명(⑪). 손으로 적은 동의면 None
    grooming_cycle_weeks: int | None = None   # 직접 정한 미용 주기(⑬, 1~52주) — 없으면 visit 이 계산한다
    revisit_nudged_on: date | None = None     # 다시 올 때라고 안내한 날(⑬ — 공유 시트를 연 날)

    @property
    def has_conditions(self) -> bool:
        return bool(self.conditions)

    @property
    def passed_away(self) -> bool:
        return self.passed_away_at is not None
