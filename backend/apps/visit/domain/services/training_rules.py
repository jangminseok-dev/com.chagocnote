"""⑰ 교육 부분의 규칙 — 입력의 모양, 한도, 회차, 처음과 지금, 알림장에 나갈 줄, 검색 글(설계 5~9절).

전부 순수 함수다. 오류 문구에 교육 글·매장 칸의 값·아이 이름을 싣지 않는다.
"""
from __future__ import annotations

from collections.abc import Mapping, Sequence
from decimal import Decimal

from visit.domain.entities.training import (
    TRAINING,
    FieldSetting,
    FieldValue,
    Progress,
    Reaction,
    RecordField,
    Session,
    TrainingProgram,
    TrainingRecord,
)
from visit.domain.entities.visit import Visit
from visit.domain.errors import TrainingRefError, TrainingWithoutPetError, VisitInputError
from visit.domain.services.training_form import DEFAULT_FIELDS

MAX_LEVEL = 5
MAX_PICKS = 20          # 한 것 · 상황별 긴장 정도 줄
MAX_GOAL = 300
MAX_NOTE = 1000
MAX_NEXT_PLAN = 300
MAX_HOMEWORK = 500
MAX_FIELD_TEXT = 200
MAX_FIELD_NUMBER = Decimal(99999)


def _check_level(level: int | None) -> None:
    if level is not None and not 0 <= level <= MAX_LEVEL:
        raise VisitInputError("긴장 정도는 0부터 5까지입니다.")


def _check_length(text: str | None, limit: int, name: str) -> None:
    if text is not None and len(text) > limit:
        raise VisitInputError(f"{name}은(는) {limit}자까지 적을 수 있습니다.")


def check_training(visit: Visit, training: TrainingRecord) -> None:
    if visit.pet_id is None:
        raise TrainingWithoutPetError("보호자만의 방문에는 교육 기록을 적을 수 없습니다.")
    if len(training.activity_ids) > MAX_PICKS:
        raise VisitInputError(f"한 것은 {MAX_PICKS}개까지 고를 수 있습니다.")
    if len(set(training.activity_ids)) != len(training.activity_ids):
        raise VisitInputError("같은 항목을 두 번 고를 수 없습니다.")
    if len(training.reactions) > MAX_PICKS:
        raise VisitInputError(f"상황별 긴장 정도는 {MAX_PICKS}줄까지입니다.")
    reaction_ids = [r.option_id for r in training.reactions]
    if len(set(reaction_ids)) != len(reaction_ids):
        raise VisitInputError("같은 상황을 두 번 적을 수 없습니다.")
    for reaction in training.reactions:
        _check_level(reaction.level)
    _check_level(training.tension)
    _check_length(training.goal, MAX_GOAL, "오늘의 목표")
    _check_length(training.note, MAX_NOTE, "교육 메모")
    _check_length(training.next_plan, MAX_NEXT_PLAN, "다음에 할 것")
    _check_length(training.homework, MAX_HOMEWORK, "집에서 해 볼 것")


def _check_value_shape(field: RecordField, value: FieldValue) -> None:
    filled = [name for name, v in (("text", value.text), ("number", value.number), ("check", value.checked))
              if v is not None]
    if len(filled) > 1:
        raise VisitInputError("칸 하나에는 값 하나만 적을 수 있습니다.")
    if filled and filled[0] != field.kind:
        raise VisitInputError("칸의 종류와 맞지 않는 값입니다.")
    if value.text is not None and len(value.text) > MAX_FIELD_TEXT:
        raise VisitInputError(f"글 칸은 {MAX_FIELD_TEXT}자까지 적을 수 있습니다.")
    number = value.number
    if number is not None:
        if not number.is_finite():
            raise VisitInputError("수 칸에는 유한한 수만 적을 수 있습니다.")
        if not 0 <= number <= MAX_FIELD_NUMBER:
            raise VisitInputError("수 칸은 0부터 99999까지입니다.")
        if number != number.quantize(Decimal("0.1")):
            raise VisitInputError("수 칸은 소수 한 자리까지입니다.")


def check_field_values(fields: Mapping[int, RecordField], values: Sequence[FieldValue], has_training: bool) -> None:
    ids = [v.field_id for v in values]
    if len(set(ids)) != len(ids):
        raise VisitInputError("같은 칸을 두 번 적을 수 없습니다.")
    for value in values:
        field = fields.get(value.field_id)
        if field is None:
            raise TrainingRefError("고른 프로그램·항목·칸을 찾을 수 없습니다. 다시 불러와 주세요.")
        if field.section == TRAINING and not has_training:
            raise VisitInputError("교육 기록을 연 뒤에 교육 칸을 적을 수 있습니다.")
        _check_value_shape(field, value)


def _ordered(sessions: Sequence[Session]) -> list[Session]:
    return sorted(sessions, key=lambda s: (s.starts_at, s.visit_id))


def session_numbers(sessions: Sequence[Session]) -> dict[int, int]:
    """{방문 ID: 회차}. 기록이 있는 방문만 센다 — 지운 기록·취소한 방문은 저절로 빠지고 남은 것으로 다시 매겨진다."""
    return {s.visit_id: n for n, s in enumerate(_ordered(sessions), start=1)}


def first_and_now(baseline: Sequence[Reaction], sessions: Sequence[Session]) -> tuple[Progress, ...]:
    """상황마다 처음(시작할 때의 긴장 정도, 없으면 처음 적힌 회차의 값)과 지금(가장 최근 회차의 값)."""
    values: dict[int, list[int]] = {}
    for reaction in baseline:
        values.setdefault(reaction.option_id, []).append(reaction.level)
    for session in _ordered(sessions):
        for reaction in session.training.reactions:
            values.setdefault(reaction.option_id, []).append(reaction.level)
    return tuple(
        Progress(option_id, levels[0], levels[-1] if len(levels) > 1 else None)
        for option_id, levels in values.items()
    )


def program_title(name: str | None, order: int) -> str:
    return name if name else f"교육 {order}"


def _present(code: str, training: TrainingRecord) -> bool:
    return {
        "program": training.program_id is not None,
        "goal": bool(training.goal and training.goal.strip()),
        "activities": bool(training.activity_ids),
        "reactions": bool(training.reactions),
        "tension": training.tension is not None,
        "stopped": training.stopped,
        "note": bool(training.note and training.note.strip()),
        "next_plan": bool(training.next_plan and training.next_plan.strip()),
        "homework": bool(training.homework and training.homework.strip()),
    }[code]


def report_lines(training: TrainingRecord, settings: Sequence[FieldSetting]) -> frozenset[str]:
    """알림장에 나갈 기본 칸의 코드 — 끄지 않았고, 알림장에 켰고, 값이 비지 않은 것. 알림장에 켤 수 없는 칸은 켜져 있어도 뺀다."""
    reportable = {d.code for d in DEFAULT_FIELDS if d.reportable}
    return frozenset(
        s.code for s in settings
        if s.code in reportable and not s.hidden and s.report_visible and _present(s.code, training)
    )


def _joined(parts: Sequence[str | None]) -> str | None:
    stripped = [p.strip() for p in parts if p is not None and p.strip()]
    return "\n".join(stripped) if stripped else None


def training_text(training: TrainingRecord | None, texts: Sequence[str]) -> str | None:
    """검색 글 — 목표·교육 메모·다음에 할 것·집에서 해 볼 것·매장 글 칸의 값."""
    own = [training.goal, training.note, training.next_plan, training.homework] if training else []
    return _joined([*own, *texts])


def program_text(program: TrainingProgram) -> str | None:
    return _joined([program.name, program.goal, program.background, program.end_note])
