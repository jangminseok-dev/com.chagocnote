from __future__ import annotations

from abc import ABC, abstractmethod

from visit.app.dtos.add_record_field_dto import AddRecordFieldCommand
from visit.domain.entities.training import RecordField


class AddRecordFieldUseCase(ABC):
    @abstractmethod
    async def add_record_field(self, command: AddRecordFieldCommand) -> RecordField: ...
