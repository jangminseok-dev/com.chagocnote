"""⑰ 프로그램의 규칙 — 한도, 끝내고 다시 열기, 회차 목록의 한 줄(설계 9절). 순수 함수다.

오류 문구에 프로그램의 글·아이 이름을 싣지 않는다.
"""
from __future__ import annotations

from collections.abc import Sequence
from datetime import date

from visit.domain.entities.training import Reaction, TrainingProgram
from visit.domain.errors import VisitInputError
from visit.domain.services.training_rules import MAX_LEVEL

MAX_PROGRAMS_PER_PET = 30
MAX_NAME = 50
MAX_GOAL = 500
MAX_BACKGROUND = 2000
MAX_END_NOTE = 200
MAX_BASELINE = 20
NOTE_HEAD = 80   # 회차 목록에 보여 줄 교육 메모의 앞부분


def check_can_add(existing: int) -> None:
    if existing >= MAX_PROGRAMS_PER_PET:
        raise VisitInputError(f"한 아이에 프로그램은 {MAX_PROGRAMS_PER_PET}개까지 만들 수 있습니다.")


def _check_length(text: str | None, limit: int, name: str) -> None:
    if text is not None and len(text) > limit:
        raise VisitInputError(f"{name}은(는) {limit}자까지 적을 수 있습니다.")


def check_program_input(
    name: str | None, goal: str | None, background: str | None, baseline: Sequence[Reaction],
    end_note: str | None = None,
) -> None:
    _check_length(name, MAX_NAME, "프로그램 이름")
    _check_length(goal, MAX_GOAL, "목표")
    _check_length(background, MAX_BACKGROUND, "시작할 때의 상태")
    _check_length(end_note, MAX_END_NOTE, "끝낸 까닭")
    if len(baseline) > MAX_BASELINE:
        raise VisitInputError(f"처음 긴장 정도는 {MAX_BASELINE}줄까지입니다.")
    ids = [r.option_id for r in baseline]
    if len(set(ids)) != len(ids):
        raise VisitInputError("같은 상황을 두 번 적을 수 없습니다.")
    for reaction in baseline:
        if not 0 <= reaction.level <= MAX_LEVEL:
            raise VisitInputError("긴장 정도는 0부터 5까지입니다.")


def ended_state(
    program: TrainingProgram, ended: bool, end_note: str | None, today: date,
) -> tuple[date | None, str | None]:
    """(끝낸 날, 끝낸 까닭). 끝내면 오늘이고 이미 끝났으면 그날 그대로, 다시 열면 둘 다 비운다."""
    if not ended:
        return None, None
    return program.ended_on or today, end_note


def note_head(note: str | None) -> str | None:
    return note[:NOTE_HEAD] if note else None
