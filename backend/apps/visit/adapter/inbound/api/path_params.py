"""visit 경로 변수. bigint 를 넘는 값은 DB 에 닿기 전에 422 로 막는다(닿으면 asyncpg 오류로 500 이 된다)."""
from typing import Annotated

from fastapi import Path

_MAX_BIGINT = 9_223_372_036_854_775_807

VisitId = Annotated[int, Path(ge=1, le=_MAX_BIGINT)]
MenuId = Annotated[int, Path(ge=1, le=_MAX_BIGINT)]
SeriesId = Annotated[int, Path(ge=1, le=_MAX_BIGINT)]
TrainingOptionId = Annotated[int, Path(ge=1, le=_MAX_BIGINT)]
RecordFieldId = Annotated[int, Path(ge=1, le=_MAX_BIGINT)]
PetId = Annotated[int, Path(ge=1, le=_MAX_BIGINT)]
ProgramId = Annotated[int, Path(ge=1, le=_MAX_BIGINT)]
