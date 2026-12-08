from __future__ import annotations

from visit.app.dtos.get_training_form_dto import GetTrainingFormQuery, TrainingFormView, field_views
from visit.app.ports.input.get_training_form_use_case import GetTrainingFormUseCase
from visit.app.ports.output.training_form_repository import TrainingFormRepository
from visit.domain.entities.training import LISTS, SECTIONS
from visit.domain.services.training_form import LEVELS


class GetTrainingFormInteractor(GetTrainingFormUseCase):
    """양식을 읽는 길에서만 모자란 기본 항목을 채운다 — 앱은 여기서 항목 ID 를 알게 된다."""

    def __init__(self, form: TrainingFormRepository) -> None:
        self._form = form

    async def get_training_form(self, query: GetTrainingFormQuery) -> TrainingFormView:
        ctx = query.ctx
        await self._form.ensure_defaults(ctx)
        options = await self._form.list_options(ctx)
        fields = await self._form.list_fields(ctx)
        return TrainingFormView(
            levels=LEVELS,
            fields=field_views(await self._form.field_overrides(ctx)),
            options={name: tuple(o for o in options if o.list == name) for name in LISTS},
            record_fields={name: tuple(f for f in fields if f.section == name) for name in SECTIONS},
        )
