from __future__ import annotations

from collections.abc import Callable
from datetime import datetime

from visit.app.dtos.remove_training_option_dto import RemoveTrainingOptionCommand
from visit.app.ports.input.remove_training_option_use_case import RemoveTrainingOptionUseCase
from visit.app.ports.output.training_form_repository import TrainingFormRepository
from visit.domain.errors import TrainingOptionNotFoundError, VisitInputError


class RemoveTrainingOptionInteractor(RemoveTrainingOptionUseCase):
    """매장이 더한 항목만 지운다(행은 남긴다 — 지난 기록이 가리킨다). 기본 항목은 끌 수만 있다."""

    def __init__(self, form: TrainingFormRepository, now: Callable[[], datetime]) -> None:
        self._form = form
        self._now = now

    async def remove_training_option(self, command: RemoveTrainingOptionCommand) -> None:
        option = (await self._form.options_by_ids(command.ctx, [command.option_id])).get(command.option_id)
        if option is None:
            raise TrainingOptionNotFoundError("항목을 찾을 수 없습니다.")
        if option.code is not None:
            raise VisitInputError("기본 항목은 지울 수 없고 끌 수 있습니다.")
        await self._form.remove_option(command.ctx, command.option_id, self._now())
