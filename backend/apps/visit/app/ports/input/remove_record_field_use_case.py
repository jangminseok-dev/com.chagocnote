from __future__ import annotations

from abc import ABC, abstractmethod

from visit.app.dtos.remove_record_field_dto import RemoveRecordFieldCommand


class RemoveRecordFieldUseCase(ABC):
    @abstractmethod
    async def remove_record_field(self, command: RemoveRecordFieldCommand) -> None: ...
