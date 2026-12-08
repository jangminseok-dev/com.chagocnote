"""visit 슬라이스 프로바이더들이 함께 쓰는 조립 함수."""
from __future__ import annotations

from sqlalchemy.ext.asyncio import AsyncSession

from core.redis import get_redis
from visit.adapter.outbound.pg.menu_pg_repository import MenuPgRepository
from visit.adapter.outbound.pg.report_pg_repository import ReportPgRepository
from visit.adapter.outbound.pg.report_settings_pg_repository import ReportSettingsPgRepository
from visit.adapter.outbound.pg.revisit_settings_pg_repository import RevisitSettingsPgRepository
from visit.adapter.outbound.pg.sales_goal_pg_repository import SalesGoalPgRepository
from visit.adapter.outbound.pg.sales_pg_repository import SalesPgRepository
from visit.adapter.outbound.pg.schedule_pg_repository import SchedulePgRepository
from visit.adapter.outbound.pg.training_form_pg_repository import TrainingFormPgRepository
from visit.adapter.outbound.pg.training_program_pg_repository import TrainingProgramPgRepository
from visit.adapter.outbound.pg.visit_check_pg_repository import VisitCheckPgRepository
from visit.adapter.outbound.pg.visit_record_pg_repository import VisitRecordPgRepository
from visit.adapter.outbound.pg.visit_pg_repository import VisitPgRepository
from visit.adapter.outbound.pg.visit_series_pg_repository import VisitSeriesPgRepository
from core.public_redis_limiter import PublicRedisLimiter
from visit.app.ports.output.menu_repository import MenuRepository
from hub.app.ports.public_limiter_port import PublicLimiterPort
from visit.app.ports.output.report_settings_repository import ReportSettingsRepository
from visit.app.ports.output.revisit_settings_repository import RevisitSettingsRepository
from visit.app.ports.output.sales_goal_repository import SalesGoalRepository
from visit.app.ports.output.sales_repository import SalesRepository
from visit.app.ports.output.schedule_repository import ScheduleRepository
from visit.app.ports.output.training_form_repository import TrainingFormRepository
from visit.app.ports.output.training_program_repository import TrainingProgramRepository
from visit.app.ports.output.visit_check_repository import VisitCheckRepository
from visit.app.ports.output.visit_record_repository import VisitRecordRepository
from visit.app.ports.output.visit_series_repository import VisitSeriesRepository


def build_schedule_repository(db: AsyncSession) -> ScheduleRepository:
    return SchedulePgRepository(db)


def build_menu_repository(db: AsyncSession) -> MenuRepository:
    return MenuPgRepository(db)


def build_visit_repository(db: AsyncSession) -> VisitPgRepository:
    """visits 표의 리포지토리 하나. 여섯 포트를 다 구현하므로 프로바이더가 같은 인스턴스를 포트 인자마다 넘긴다."""
    return VisitPgRepository(db)


def build_record_repository(db: AsyncSession) -> VisitRecordRepository:
    return VisitRecordPgRepository(db)


def build_report_repository(db: AsyncSession) -> ReportPgRepository:
    """visit_reports 표의 리포지토리 하나. 매장 범위 포트와 공개 조회 포트를 다 구현한다."""
    return ReportPgRepository(db)


def build_report_settings_repository(db: AsyncSession) -> ReportSettingsRepository:
    return ReportSettingsPgRepository(db)


def build_revisit_settings_repository(db: AsyncSession) -> RevisitSettingsRepository:
    return RevisitSettingsPgRepository(db)


def build_check_repository(db: AsyncSession) -> VisitCheckRepository:
    return VisitCheckPgRepository(db)


def build_sales_repository(db: AsyncSession) -> SalesRepository:
    return SalesPgRepository(db)


def build_sales_goal_repository(db: AsyncSession) -> SalesGoalRepository:
    return SalesGoalPgRepository(db)


def build_public_report_limiter() -> PublicLimiterPort:
    return PublicRedisLimiter(get_redis(), "visit:report")


def build_visit_series_repository(db: AsyncSession) -> VisitSeriesRepository:
    return VisitSeriesPgRepository(db)


def build_training_form_repository(db: AsyncSession) -> TrainingFormRepository:
    return TrainingFormPgRepository(db)


def build_training_program_repository(db: AsyncSession) -> TrainingProgramRepository:
    return TrainingProgramPgRepository(db)
