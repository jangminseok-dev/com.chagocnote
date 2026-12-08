from __future__ import annotations

from abc import ABC, abstractmethod

from visit.app.dtos.update_record_field_dto import UpdateRecordFieldCommand
from visit.domain.entities.training import RecordField


class UpdateRecordFieldUseCase(ABC):
    @abstractmethod
    async def update_record_field(self, command: UpdateRecordFieldCommand) -> RecordField: ...
