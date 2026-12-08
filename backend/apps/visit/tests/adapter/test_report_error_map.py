import pytest

from visit.adapter.inbound.api.error_map import VISIT_ERROR_STATUS
from visit.domain.errors import (
    ProgramNotFoundError,
    ProgramVersionConflictError,
    RecordFieldNotFoundError,
    ReportClosedError,
    ReportEmptyError,
    ReportNotFoundError,
    TooManyReportRequestsError,
    TrainingOptionNotFoundError,
    TrainingRefError,
    TrainingWithoutPetError,
    VisitNotCompletedError,
    VisitReportSentError,
)


@pytest.mark.parametrize(("error", "code", "status"), [
    (ReportNotFoundError, "REPORT_NOT_FOUND", 404),
    (ReportClosedError, "REPORT_CLOSED", 410),
    (ReportEmptyError, "REPORT_EMPTY", 422),
    (VisitNotCompletedError, "VISIT_NOT_COMPLETED", 409),
    (VisitReportSentError, "VISIT_REPORT_SENT", 409),
    (TooManyReportRequestsError, "TOO_MANY_ATTEMPTS", 429),   # 초대 코드 시도 제한과 같은 코드
    (TrainingWithoutPetError, "TRAINING_WITHOUT_PET", 422),
    (TrainingRefError, "TRAINING_REF_INVALID", 422),
    (ProgramNotFoundError, "PROGRAM_NOT_FOUND", 404),
    (ProgramVersionConflictError, "PROGRAM_VERSION_CONFLICT", 409),
    (TrainingOptionNotFoundError, "TRAINING_OPTION_NOT_FOUND", 404),
    (RecordFieldNotFoundError, "RECORD_FIELD_NOT_FOUND", 404),
])
def test_알림장_오류의_코드와_상태(error, code, status):
    assert error.code == code
    assert VISIT_ERROR_STATUS[error] == status
