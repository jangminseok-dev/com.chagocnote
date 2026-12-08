"""검색에 넣을 글을 고른다(⑨ 설계 3.2) — 방문의 케어 노트·내부 메모·예약 메모·교육 글(⑰), 프로그램의 글. 글을 로그에 남기지 않는다."""
from __future__ import annotations

from collections.abc import Sequence
from zoneinfo import ZoneInfo

from hub.app.dtos.search_source import SourceDocument
from visit.domain.entities.visit import Visit
from visit.domain.entities.training import TrainingProgram
from visit.domain.entities.visit_record import VisitRecord
from visit.domain.services.training_rules import program_text, training_text


def visit_documents(
    visit: Visit, record: VisitRecord | None, timezone: str, field_texts: Sequence[str] = (),
) -> list[SourceDocument]:
    """빈 글·공백뿐인 글은 문서가 아니다. 방문의 상태는 가리지 않는다(취소한 예약의 메모도 찾아진다).
    날짜는 매장 시간대의 방문 날이다. 교육 글(목표·메모·다음에 할 것·집에서 해 볼 것)과 매장 글 칸의 값은
    `training_note` 하나로 이어 붙인다 — 칸의 부분(미용·교육)은 가리지 않는다."""
    happened_on = visit.starts_at.astimezone(ZoneInfo(timezone)).date()
    texts = (
        ("care_note", record.care_note if record else None),
        ("internal_note", record.internal_note if record else None),
        ("visit_memo", visit.memo),
        ("training_note", training_text(record.training if record else None, field_texts)),
    )
    return [
        SourceDocument(kind=kind, source_id=visit.id, customer_id=visit.customer_id, pet_id=visit.pet_id,
                       visit_id=visit.id, happened_on=happened_on, body=text.strip())
        for kind, text in texts
        if text and text.strip()
    ]


def program_documents(program: TrainingProgram) -> list[SourceDocument]:
    """프로그램의 글(이름·목표·시작할 때의 상태·끝낸 까닭)은 `program_note` 하나다. 방문도 날짜도 없다."""
    text = program_text(program)
    if text is None:
        return []
    return [SourceDocument(kind="program_note", source_id=program.id, customer_id=program.customer_id,
                           pet_id=program.pet_id, visit_id=None, happened_on=None, body=text)]
