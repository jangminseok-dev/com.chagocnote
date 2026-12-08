"""기록을 보여 줄 모양으로 조립한다 — 메뉴 이름은 메뉴표(보관한 것도)에서, 사진 URL 은 허브 포트로.

기록 쓰기·덧붙이기가 쓰기를 마친 뒤, 방문 상세가 읽을 때 같은 모양으로 돌려준다.
"""
from __future__ import annotations

from hub.app.dtos.shop_context import ShopContext
from hub.app.ports.media_library_port import MediaLibraryPort
from visit.app.dtos.record_view_dto import (
    FieldValueView,
    OptionView,
    ReactionView,
    RecordItemView,
    RecordMediaView,
    RecordView,
    TrainingView,
)
from visit.app.ports.output.menu_repository import MenuRepository
from visit.app.ports.output.training_form_repository import TrainingFormRepository
from visit.app.ports.output.training_program_repository import TrainingProgramRepository
from visit.app.services.program_reader import session_info
from visit.domain.entities.visit_record import VisitRecord


async def _describe_training(
    ctx: ShopContext, record: VisitRecord, form: TrainingFormRepository, programs: TrainingProgramRepository,
):
    """교육 부분과 칸 값의 이름 — 끄거나 지운 항목·칸도 이름과 함께 나온다. 항목은 (position, id) 순, 칸은 (section, position, id) 순."""
    training = record.training
    option_ids = [*training.activity_ids, *(r.option_id for r in training.reactions)] if training else []
    options = await form.options_by_ids(ctx, option_ids) if option_ids else {}
    fields = await form.fields_by_ids(ctx, [v.field_id for v in record.field_values]) \
        if record.field_values else {}

    def order(option_id: int) -> tuple[int, int]:
        return options[option_id].position, option_id

    view = None
    if training is not None:
        program_title, session_no = await session_info(ctx, record, programs)
        view = TrainingView(
            program_id=training.program_id, program_title=program_title, session_no=session_no, goal=training.goal,
            activities=[OptionView(id=i, label=options[i].label) for i in sorted(training.activity_ids, key=order)],
            reactions=[
                ReactionView(option_id=r.option_id, label=options[r.option_id].label, level=r.level)
                for r in sorted(training.reactions, key=lambda r: order(r.option_id))
            ],
            tension=training.tension, stopped=training.stopped, note=training.note,
            next_plan=training.next_plan, homework=training.homework,
        )
    values = [
        FieldValueView(
            field_id=v.field_id, section=fields[v.field_id].section, label=fields[v.field_id].label,
            kind=fields[v.field_id].kind, unit=fields[v.field_id].unit, text=v.text, number=v.number,
            checked=v.checked,
        )
        for v in sorted(record.field_values,
                        key=lambda v: (fields[v.field_id].section, fields[v.field_id].position, v.field_id))
    ]
    return view, values


async def describe_record(
    ctx: ShopContext, record: VisitRecord, menus: MenuRepository, library: MediaLibraryPort,
    form: TrainingFormRepository, programs: TrainingProgramRepository,
) -> RecordView:
    names = {m.id: m.name for m in await menus.list_by_ids(ctx, [i.menu_id for i in record.items])} \
        if record.items else {}
    urls = await library.read_urls(ctx, [m.media_id for m in record.media])
    training, field_values = await _describe_training(ctx, record, form, programs)
    return RecordView(
        visit_id=record.visit_id, weight_kg=record.weight_kg, care_note=record.care_note,
        internal_note=record.internal_note, payment_method=record.payment_method,
        total_amount=record.total_amount,
        items=[RecordItemView(menu_id=i.menu_id, name=names[i.menu_id], amount=i.amount) for i in record.items],
        media=[
            RecordMediaView(
                media_id=m.media_id, kind=m.kind, phase=m.phase, sort_order=m.sort_order,
                original_url=urls[m.media_id].original_url, display_url=urls[m.media_id].display_url,
                thumb_url=urls[m.media_id].thumb_url, width=urls[m.media_id].width,
                height=urls[m.media_id].height, duration_seconds=urls[m.media_id].duration_seconds,
            )
            for m in record.media if m.media_id in urls
        ],
        version=record.version, training=training, field_values=field_values,
    )
