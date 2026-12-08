from __future__ import annotations

from hub.app.dtos.search_events import SearchSourceChanged
from hub.app.ports.customer_directory_port import CustomerDirectoryPort
from hub.app.ports.domain_event_port import DomainEventPort
from hub.app.ports.media_library_port import MediaLibraryPort
from visit.app.dtos.put_visit_record_dto import PutVisitRecordCommand
from visit.app.dtos.record_view_dto import RecordView
from visit.app.ports.input.put_visit_record_use_case import PutVisitRecordUseCase
from visit.app.ports.output.menu_repository import MenuRepository
from visit.app.ports.output.training_form_repository import TrainingFormRepository
from visit.app.ports.output.training_program_repository import TrainingProgramRepository
from visit.app.ports.output.visit_history_repository import VisitHistoryRepository
from visit.app.ports.output.visit_lookup_repository import VisitLookupRepository
from visit.app.ports.output.visit_record_repository import VisitRecordRepository
from visit.app.services.completion_effects import sync_pet_weight
from visit.app.services.record_reader import describe_record
from visit.app.services.visit_locking import lock_visits
from visit.domain.entities.visit_record import RecordMedia, VisitRecord
from visit.domain.entities.training import ACTIVITY, SITUATION, TRAINING, FieldValue, TrainingRecord
from visit.domain.errors import (
    MenuNotAvailableError,
    ProgramNotFoundError,
    RecordSalesForbiddenError,
    TrainingRefError,
)
from visit.domain.services.report_rules import carry_hidden
from visit.domain.services.training_rules import check_field_values, check_training
from visit.domain.services.visit_record_rules import (
    check_input,
    check_media_limits,
    check_recordable,
    check_version,
    next_version,
)

_REF_MESSAGE = "고른 프로그램·항목·칸을 찾을 수 없습니다. 다시 불러와 주세요."


class PutVisitRecordInteractor(PutVisitRecordUseCase):
    """기록 전체 교체(설계 8절). 고객 행 → 방문 행을 잠그고, 다시 읽은 방문·기록으로 판정한 뒤 쓴다.

    새로 든 미디어는 가져가고(claim), 빠진 미디어는 놓는다(release) — 놓인 미디어는 정리 스크립트가 지운다.
    둘 다 조건부 UPDATE 라 잠금 안에서 불러도 된다. 하나라도 안 되면 요청 전체가 되돌려진다.
    저장은 미디어 줄을 지우고 다시 넣으므로, 알림장에서 뺀 표시를 미디어 ID 로 이어 붙인다 — 빠뜨리면 뺀 사진이
    보호자에게 보인다.
    """

    def __init__(
        self, visits: VisitLookupRepository, history: VisitHistoryRepository, records: VisitRecordRepository,
        menus: MenuRepository, directory: CustomerDirectoryPort, library: MediaLibraryPort,
        events: DomainEventPort, form: TrainingFormRepository, programs: TrainingProgramRepository,
    ) -> None:
        self._visits = visits
        self._history = history
        self._records = records
        self._menus = menus
        self._directory = directory
        self._library = library
        self._events = events
        self._form = form
        self._programs = programs

    async def put_visit_record(self, command: PutVisitRecordCommand) -> RecordView:
        ctx, wanted = command.ctx, command.record
        if wanted.has_money and "sales:write" not in ctx.permissions:
            raise RecordSalesForbiddenError("금액을 적을 권한이 없습니다.")
        [visit] = await lock_visits(ctx, [command.visit_id], self._visits, self._directory)
        check_recordable(visit)
        check_input(visit, wanted)
        current = await self._records.get(ctx, visit.id)
        check_version(current, command.version)
        menu_ids = [item.menu_id for item in wanted.items]
        if menu_ids and len(await self._menus.list_by_ids(ctx, menu_ids)) != len(menu_ids):
            raise MenuNotAvailableError("메뉴를 찾을 수 없습니다.")
        training, field_values = await self._kept(ctx, wanted, current)
        await self._check_training(ctx, visit, wanted, current, training)

        had = {m.media_id: m.kind for m in current.media} if current else {}
        wanted_ids = [p.media_id for p in wanted.media]
        kinds = had | await self._library.claim(ctx, [i for i in wanted_ids if i not in had])
        check_media_limits(kinds[i] for i in wanted_ids)
        await self._library.release(ctx, [i for i in had if i not in wanted_ids])

        saved = await self._records.save(ctx, VisitRecord(
            visit_id=visit.id, weight_kg=wanted.weight_kg, care_note=wanted.care_note,
            internal_note=wanted.internal_note, payment_method=wanted.payment_method,
            total_amount=wanted.total_amount, items=wanted.items,
            media=carry_hidden(current.media if current else (), tuple(
                RecordMedia(media_id=p.media_id, kind=kinds[p.media_id], phase=p.phase, sort_order=p.sort_order)
                for p in wanted.media)),
            training=training, field_values=field_values,
            version=next_version(current),
            created_by_member_id=current.created_by_member_id if current else ctx.member_id,
            updated_by_member_id=ctx.member_id,
        ))
        # 몸무게를 적거나 바꿨을 때만 현재 몸무게가 된다 — 메모만 고친 저장이 반려동물 쪽에서 고친 값을 덮지 않게.
        if current is None or current.weight_kg != saved.weight_kg:
            await sync_pet_weight(ctx, visit, saved.weight_kg, self._history, self._directory)
        # 케어 노트·내부 메모가 검색에 든다 — 다시 색인할 줄을 같은 트랜잭션에 넣게 한다(⑨).
        await self._events.publish(SearchSourceChanged(ctx=ctx, scope="visit", ref_id=visit.id))
        return await describe_record(ctx, saved, self._menus, self._library, self._form, self._programs)

    async def _check_training(
        self, ctx, visit, wanted, current: VisitRecord | None, training: TrainingRecord | None,
    ) -> None:
        """교육 부분이 열려 있으면(칸이 다 비어도) 저장한다. 고른 항목·칸은 이 매장의 것이면 끈 것·지운 것도 받는다.

        요청에 실려 온 값만 본다 — 키가 없어 그대로 두는 값은 다시 보지 않는다(지운 항목·끝낸 프로그램을 가리켜도
        예전 앱의 저장이 막히지 않게). 교육 칸의 값이 교육 부분 없이 남는지는 저장될 결과로 본다.
        """
        if not wanted.keep_training and training is not None:
            check_training(visit, training)
            if training.program_id is not None:
                await self._check_program(ctx, visit, training.program_id, current)
            ids = [*training.activity_ids, *(r.option_id for r in training.reactions)]
            options = await self._form.options_by_ids(ctx, ids) if ids else {}
            if any(i not in options or options[i].list != ACTIVITY for i in training.activity_ids) or any(
                r.option_id not in options or options[r.option_id].list != SITUATION for r in training.reactions
            ):
                raise TrainingRefError(_REF_MESSAGE)
        if wanted.keep_field_values:
            return
        fields = await self._form.fields_by_ids(ctx, [v.field_id for v in wanted.field_values]) \
            if wanted.field_values else {}
        check_field_values(fields, wanted.field_values, training is not None)

    async def _kept(
        self, ctx, wanted, current: VisitRecord | None,
    ) -> tuple[TrainingRecord | None, tuple[FieldValue, ...]]:
        """저장할 교육 부분과 칸 값. 키가 없던 부분은 잠근 뒤 읽은 지금 기록의 값이다(기록이 없으면 없는 것).
        교육 부분이 없어지는데 칸 값은 둘 때는 교육 부분의 칸의 값을 함께 지운다 — 미용 부분의 칸 값은 남는다."""
        training = (current.training if current else None) if wanted.keep_training else wanted.training
        if not wanted.keep_field_values:
            return training, wanted.field_values
        values = current.field_values if current else ()
        if training is None and values:
            fields = await self._form.fields_by_ids(ctx, [v.field_id for v in values])
            values = tuple(v for v in values if v.field_id not in fields or fields[v.field_id].section != TRAINING)
        return training, values

    async def _check_program(self, ctx, visit, program_id: int, current: VisitRecord | None) -> None:
        """이 매장·이 방문의 아이의 프로그램이어야 한다(방문 행을 잠근 뒤 프로그램 행을 잠근다). 끝낸 프로그램은 지금 저장된
        기록이 이미 그 프로그램에 이어져 있을 때만 받는다 — 새로 잇지는 못한다."""
        try:
            program = await self._programs.lock(ctx, program_id)
        except ProgramNotFoundError:
            raise TrainingRefError(_REF_MESSAGE) from None
        already = current is not None and current.training is not None and current.training.program_id == program_id
        if program.pet_id != visit.pet_id or (not program.active and not already):
            raise TrainingRefError(_REF_MESSAGE)
