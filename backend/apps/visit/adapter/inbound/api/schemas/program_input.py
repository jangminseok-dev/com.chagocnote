"""프로그램을 만들고 고치는 요청이 함께 쓰는 칸의 모양. 빈 글은 None 으로 한다."""
from __future__ import annotations

from typing import Annotated

from pydantic import AfterValidator, Field, StringConstraints

from visit.adapter.inbound.api.schemas.put_visit_record_schema import ReactionInput
from visit.adapter.inbound.api.schemas.text_validators import reject_control_chars
from visit.domain.entities.training import Reaction

ProgramName = Annotated[
    str, StringConstraints(strip_whitespace=True, max_length=50), AfterValidator(reject_control_chars),
    AfterValidator(lambda v: v or None),
] | None
ProgramGoal = Annotated[
    str, StringConstraints(strip_whitespace=True, max_length=500),
    AfterValidator(lambda v: reject_control_chars(v, allow_newline=True)), AfterValidator(lambda v: v or None),
] | None
ProgramBackground = Annotated[
    str, StringConstraints(strip_whitespace=True, max_length=2000),
    AfterValidator(lambda v: reject_control_chars(v, allow_newline=True)), AfterValidator(lambda v: v or None),
] | None
EndNote = Annotated[
    str, StringConstraints(strip_whitespace=True, max_length=200), AfterValidator(reject_control_chars),
    AfterValidator(lambda v: v or None),
] | None
Baseline = Annotated[list[ReactionInput], Field(max_length=20)]


def to_baseline(items: list[ReactionInput]) -> tuple[Reaction, ...]:
    return tuple(Reaction(option_id=r.option_id, level=r.level) for r in items)
