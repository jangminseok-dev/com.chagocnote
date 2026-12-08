"""알림장을 보여 줄 모양으로 조립한다 — 공개 조회와 매장의 미리보기가 같은 함수를 쓴다.

매장이 끈 항목과 뺀 사진은 여기서 뺀다. 반려동물 이름은 허브 포트로 읽고 보호자는 읽지 않는다(설계 6.3).
"""
from __future__ import annotations

from dataclasses import replace

from hub.app.dtos.shop_context import ShopContext
from hub.app.dtos.shop_profile import ShopProfile
from hub.app.ports.customer_directory_port import CustomerDirectoryPort
from hub.app.ports.media_library_port import MediaLibraryPort
from visit.app.dtos.report_view_dto import (
    ReportCoverView,
    ReportExtraView,
    ReportLevelView,
    ReportLineView,
    ReportLinkView,
    ReportListView,
    ReportMediaView,
    ReportMenuView,
    ReportReactionsView,
    ReportReactionView,
    ReportShopView,
    ReportTrainingView,
    ReportView,
)
from visit.app.ports.output.menu_repository import MenuRepository
from visit.app.ports.output.training_form_repository import TrainingFormRepository
from visit.app.ports.output.training_program_repository import TrainingProgramRepository
from visit.app.services.program_reader import session_info
from visit.domain.entities.training import GROOMING, TRAINING, FieldValue, RecordField
from visit.domain.errors import ProgramNotFoundError
from visit.domain.services.training_form import label_of, level_name, merged_settings
from visit.domain.services.training_rules import report_lines
from visit.domain.entities.visit import Visit
from visit.domain.entities.visit_record import VisitRecord
from visit.domain.entities.visit_report import VisitReport
from visit.domain.services.report_rules import hide, report_cover_media_id, review_of, visible_media
from core.link_token import make_token
from visit.domain.services.visit_schedule import local_date
from visit.domain.value_objects.report_settings import ReportSettings


async def describe_report(
    ctx: ShopContext, visit: Visit, record: VisitRecord, settings: ReportSettings, shop: ShopProfile,
    menus: MenuRepository, directory: CustomerDirectoryPort, library: MediaLibraryPort, form: TrainingFormRepository,
    programs: TrainingProgramRepository, *, include_hidden: bool, show_review: bool = True,
) -> ReportView:
    hidden = {m.media_id for m in record.media if m.hidden}
    # 미리보기는 뺀 것도 같은 순서로 보여 준다 — 표시를 모두 지운 기록에 보이는 순서 규칙을 그대로 쓴다.
    shown = visible_media(replace(record, media=hide(record, ())) if include_hidden else record)
    urls = await library.read_urls(ctx, [m.media_id for m in shown])
    cover = urls.get(report_cover_media_id(record))
    # 리뷰 남기기 줄(⑫) — 미리보기는 그 알림장이 뺐어도 주소를 보인다(스위치 곁에 그린다).
    review_url, review_text = review_of(settings, show_review or include_hidden)
    training, extras = await training_part(ctx, record, form, programs)
    return ReportView(
        pet_name=await _pet_name(ctx, visit, directory),
        visit_date=local_date(visit.starts_at, ctx.timezone),
        care_note=record.care_note if record.care_note and record.care_note.strip() else None,
        media=tuple(
            ReportMediaView(
                media_id=m.media_id, kind=m.kind, phase=m.phase, hidden=m.media_id in hidden,
                width=urls[m.media_id].width, height=urls[m.media_id].height,
                duration_seconds=urls[m.media_id].duration_seconds,
                display_url=urls[m.media_id].display_url or urls[m.media_id].original_url,
                thumb_url=urls[m.media_id].thumb_url, download_url=urls[m.media_id].download_url,
            )
            for m in shown if m.media_id in urls
        ),
        cover=ReportCoverView(url=cover.display_url or cover.thumb_url, width=cover.width, height=cover.height)
        if cover else None,
        menus=await _menus(ctx, record, settings, menus) if settings.show_menus else None,
        total_amount=record.total_amount if settings.show_amount else None,
        weight_kg=record.weight_kg if settings.show_weight else None,
        shop=ReportShopView(name=shop.name, phone=shop.phone, address=shop.address)
        if settings.show_shop_info else None,
        settings=settings,
        review_url=review_url,
        review_text=review_text,
        training=training,
        extras=extras,
    )


async def has_training_lines(
    ctx: ShopContext, record: VisitRecord, form: TrainingFormRepository, programs: TrainingProgramRepository,
) -> bool:
    """알림장에 나갈 교육 줄이나 보이는 매장 칸이 하나라도 있는가 — 보내기의 빈 알림장 판정."""
    training, extras = await training_part(ctx, record, form, programs)
    return training is not None or bool(extras)


async def training_part(
    ctx: ShopContext, record: VisitRecord, form: TrainingFormRepository, programs: TrainingProgramRepository,
) -> tuple[ReportTrainingView | None, tuple[ReportExtraView, ...]]:
    """(교육 부분, 미용 부분의 매장 칸). 읽기만 한다 — 공개 경로가 부른다. 나갈 것이 없으면 (None, ()).

    교육 메모와 다음에 할 것은 어떤 설정으로도 여기에 오지 않는다(report_lines 가 두 칸을 뺀다).
    """
    fields = await form.fields_by_ids(ctx, [v.field_id for v in record.field_values])
    grooming = _extras(record.field_values, fields, GROOMING)
    training = record.training
    if training is None:
        return None, grooming
    settings = {s.code: s for s in merged_settings(await form.field_overrides(ctx))}
    lines = report_lines(training, tuple(settings.values()))
    option_ids = sorted({*training.activity_ids, *(r.option_id for r in training.reactions)})
    options = await form.options_by_ids(ctx, option_ids) if option_ids else {}

    def by_position(option_id: int) -> tuple[int, int]:
        return options[option_id].position, option_id

    def line(code: str, text: str | None) -> ReportLineView | None:
        return ReportLineView(label_of(settings[code]), text) if code in lines and text else None

    activities = tuple(options[i].label for i in sorted(
        (i for i in training.activity_ids if i in options), key=by_position)) if "activities" in lines else ()
    reactions = tuple(
        ReportReactionView(options[r.option_id].label, r.level, level_name(r.level))
        for r in sorted((r for r in training.reactions if r.option_id in options), key=lambda r: by_position(r.option_id))
    ) if "reactions" in lines else ()
    view = ReportTrainingView(
        program=await _program_title(ctx, record, programs) if "program" in lines else None,
        goal=line("goal", training.goal.strip() if training.goal else None),
        activities=ReportListView(label_of(settings["activities"]), activities) if activities else None,
        homework=line("homework", training.homework.strip() if training.homework else None),
        tension=ReportLevelView(label_of(settings["tension"]), training.tension, level_name(training.tension))
        if "tension" in lines and training.tension is not None else None,
        reactions=ReportReactionsView(label_of(settings["reactions"]), reactions) if reactions else None,
        stopped=line("stopped", "아이가 싫어해서 멈췄어요" if training.stopped else None),
        extras=_extras(record.field_values, fields, TRAINING),
    )
    return (view if _has_lines(view) else None), grooming


def _has_lines(view: ReportTrainingView) -> bool:
    return any((view.program, view.goal, view.activities, view.homework, view.tension, view.reactions,
                view.stopped, view.extras))


async def _program_title(ctx: ShopContext, record: VisitRecord, programs: TrainingProgramRepository) -> str | None:
    try:
        title, session_no = await session_info(ctx, record, programs)
    except ProgramNotFoundError:     # 이음이 풀리기 전에 지워졌다면 줄이 없다
        return None
    if title is None:
        return None
    return f"{title} · {session_no}회차" if session_no is not None else title


def _extras(
    values: tuple[FieldValue, ...], fields: dict[int, RecordField], section: str,
) -> tuple[ReportExtraView, ...]:
    """그 부분의 매장 칸 가운데 알림장에 보이기를 켠 것, 값이 있는 것 — 칸의 (순서, ID) 순.

    지운 칸은 나가지 않는다 — 지운 칸은 보이기를 끌 수 없어 지우는 것 말고 거둘 길이 없다(기록 화면에는 남는다).
    빈 알림장 판정(has_training_lines)도 이 결과를 쓴다.
    """
    shown = sorted(
        ((fields[v.field_id], v) for v in values
         if v.field_id in fields and fields[v.field_id].section == section and fields[v.field_id].report_visible
         and not fields[v.field_id].removed),
        key=lambda pair: (pair[0].position, pair[0].id))
    found = ((field, _shown_value(field, value)) for field, value in shown)
    return tuple(ReportExtraView(field.label, text) for field, text in found if text is not None)


def _shown_value(field: RecordField, value: FieldValue) -> str | None:
    """값이 비었으면 None. 수는 정수면 소수점 없이, 단위가 있으면 붙인다. 체크는 예/아니오(비움은 줄이 없다)."""
    if value.checked is not None:
        return "예" if value.checked else "아니오"
    if value.number is not None:
        number = int(value.number) if value.number == value.number.to_integral_value() else value.number
        return f"{number}{field.unit or ''}"
    return value.text.strip() or None if value.text is not None else None


async def _pet_name(ctx: ShopContext, visit: Visit, directory: CustomerDirectoryPort) -> str | None:
    """익명화한 고객의 아이는 이름이 없고 지워진 아이는 요약에 없다. 무지개다리를 건넌 아이는 이름이 남아 있다."""
    if visit.pet_id is None:
        return None
    pet = (await directory.briefs(ctx, [], [visit.pet_id])).pets.get(visit.pet_id)
    return pet.name if pet else None


async def _menus(
    ctx: ShopContext, record: VisitRecord, settings: ReportSettings, menus: MenuRepository
) -> tuple[ReportMenuView, ...]:
    """실제로 한 메뉴(기록의 항목). 이름은 메뉴표(보관한 것도)에서 읽는다."""
    if not record.items:
        return ()
    names = {m.id: m.name for m in await menus.list_by_ids(ctx, [i.menu_id for i in record.items])}
    return tuple(
        ReportMenuView(name=names[i.menu_id], amount=i.amount if settings.show_amount else None)
        for i in record.items
    )


def describe_link(report: VisitReport | None, key: bytes, base_url: str) -> ReportLinkView:
    """report 는 살아 있는 링크(없으면 None). 주소는 저장하지 않고 public_id 와 키로 그때마다 만든다."""
    if report is None:
        return ReportLinkView(status="none", url=None, expires_at=None, first_viewed_at=None, created_at=None)
    return ReportLinkView(
        status="live", url=f"{base_url}/r/{make_token(report.public_id, key)}", expires_at=report.expires_at,
        first_viewed_at=report.first_viewed_at, created_at=report.created_at, show_review=report.show_review,
    )
