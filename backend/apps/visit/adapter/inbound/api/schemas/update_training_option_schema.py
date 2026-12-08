from __future__ import annotations

from typing import Annotated

from pydantic import BaseModel, Field, StrictBool, StrictInt

from visit.adapter.inbound.api.schemas.add_training_option_schema import OptionLabel


class UpdateTrainingOptionRequestSchema(BaseModel):
    label: OptionLabel
    position: Annotated[StrictInt, Field(ge=0, le=999)]
    hidden: StrictBool
