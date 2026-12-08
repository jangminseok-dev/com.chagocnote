from __future__ import annotations

from collections.abc import Callable
from datetime import datetime

from visit.app.dtos.remove_record_field_dto import RemoveRecordFieldCommand
from visit.app.ports.input.remove_record_field_use_case import RemoveRecordFieldUseCase
from visit.app.ports.output.training_form_repository import TrainingFormRepository


class RemoveRecordFieldInteractor(RemoveRecordFieldUseCase):
    """칸을 지운다(행은 남긴다 — 지난 기록의 값이 가리킨다)."""

    def __init__(self, form: TrainingFormRepository, now: Callable[[], datetime]) -> None:
        self._form = form
        self._now = now

    async def remove_record_field(self, command: RemoveRecordFieldCommand) -> None:
        await self._form.remove_field(command.ctx, command.field_id, self._now())
