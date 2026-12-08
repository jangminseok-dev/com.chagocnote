from __future__ import annotations

from datetime import date, datetime
from decimal import Decimal

from sqlalchemy import (
    BigInteger,
    Boolean,
    CheckConstraint,
    Date,
    DateTime,
    ForeignKey,
    Index,
    Integer,
    Numeric,
    SmallInteger,
    String,
    func,
    text,
)
from sqlalchemy.orm import Mapped, mapped_column

from core.database import Base


class TrainingOptionOrm(Base):
    """교육 기록의 목록 항목(한 것·상황). 기본 항목은 code 가 있고, 매장이 더한 것은 code 가 NULL 이다."""

    __tablename__ = "training_options"
    __table_args__ = (
        CheckConstraint("list IN ('activity', 'situation')", name="ck_training_options_list"),
        Index(
            "uq_training_options_shop_list_code", "shop_id", "list", "code",
            unique=True, postgresql_where=text("code IS NOT NULL"),
        ),
    )

    id: Mapped[int] = mapped_column(BigInteger, primary_key=True)
    shop_id: Mapped[int] = mapped_column(BigInteger, index=True)
    list: Mapped[str] = mapped_column(String(10))
    code: Mapped[str | None] = mapped_column(String(20))
    label: Mapped[str] = mapped_column(String(30))
    position: Mapped[int] = mapped_column(SmallInteger)
    hidden: Mapped[bool] = mapped_column(Boolean, server_default=text("false"))
    removed_at: Mapped[datetime | None] = mapped_column(DateTime(timezone=True))


class TrainingFieldOverrideOrm(Base):
    """매장이 바꾼 기본 칸(이름·끄기·알림장에 보이기). 바꾸지 않은 기본 칸은 행이 없다."""

    __tablename__ = "training_field_overrides"

    shop_id: Mapped[int] = mapped_column(BigInteger, primary_key=True)
    code: Mapped[str] = mapped_column(String(20), primary_key=True)
    label: Mapped[str | None] = mapped_column(String(30))
    hidden: Mapped[bool] = mapped_column(Boolean)
    report_visible: Mapped[bool] = mapped_column(Boolean)


class RecordFieldOrm(Base):
    """매장이 더한 기록 칸(미용·교육 부분마다)."""

    __tablename__ = "record_fields"
    __table_args__ = (
        CheckConstraint("section IN ('grooming', 'training')", name="ck_record_fields_section"),
        CheckConstraint("kind IN ('text', 'number', 'check')", name="ck_record_fields_kind"),
    )

    id: Mapped[int] = mapped_column(BigInteger, primary_key=True)
    shop_id: Mapped[int] = mapped_column(BigInteger, index=True)
    section: Mapped[str] = mapped_column(String(10))
    label: Mapped[str] = mapped_column(String(30))
    kind: Mapped[str] = mapped_column(String(10))
    unit: Mapped[str | None] = mapped_column(String(10))
    report_visible: Mapped[bool] = mapped_column(Boolean, server_default=text("false"))
    position: Mapped[int] = mapped_column(SmallInteger)
    removed_at: Mapped[datetime | None] = mapped_column(DateTime(timezone=True))


class TrainingProgramOrm(Base):
    """아이 하나의 교육 프로그램(목표·시작할 때의 상태·끝낸 까닭)."""

    __tablename__ = "training_programs"
    __table_args__ = (
        Index("ix_training_programs_shop_pet", "shop_id", "pet_id"),
        Index("ix_training_programs_shop_customer", "shop_id", "customer_id"),
    )

    id: Mapped[int] = mapped_column(BigInteger, primary_key=True)
    shop_id: Mapped[int] = mapped_column(BigInteger)
    customer_id: Mapped[int] = mapped_column(BigInteger)
    pet_id: Mapped[int] = mapped_column(BigInteger)
    name: Mapped[str | None] = mapped_column(String(50))
    goal: Mapped[str | None] = mapped_column(String(500))
    background: Mapped[str | None] = mapped_column(String(2000))
    started_on: Mapped[date] = mapped_column(Date)
    ended_on: Mapped[date | None] = mapped_column(Date)
    end_note: Mapped[str | None] = mapped_column(String(200))
    version: Mapped[int] = mapped_column(Integer, server_default=text("1"))
    created_by_member_id: Mapped[int] = mapped_column(BigInteger)
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), server_default=func.now())
    updated_at: Mapped[datetime] = mapped_column(
        DateTime(timezone=True), server_default=func.now(), onupdate=func.now()
    )


class TrainingProgramReactionOrm(Base):
    """프로그램을 시작할 때의 상황별 긴장 정도(처음)."""

    __tablename__ = "training_program_reactions"
    __table_args__ = (CheckConstraint("level BETWEEN 0 AND 5", name="ck_training_program_reactions_level"),)

    program_id: Mapped[int] = mapped_column(
        ForeignKey("training_programs.id", ondelete="CASCADE"), primary_key=True
    )
    option_id: Mapped[int] = mapped_column(ForeignKey("training_options.id"), primary_key=True)
    level: Mapped[int] = mapped_column(SmallInteger)


class VisitTrainingRecordOrm(Base):
    """방문 기록의 교육 부분. 행이 있다는 것이 곧 '교육 부분이 열려 있다'이다."""

    __tablename__ = "visit_training_records"
    __table_args__ = (
        CheckConstraint("tension IS NULL OR tension BETWEEN 0 AND 5", name="ck_visit_training_records_tension"),
    )

    visit_id: Mapped[int] = mapped_column(
        ForeignKey("visit_records.visit_id", ondelete="CASCADE"), primary_key=True
    )
    program_id: Mapped[int | None] = mapped_column(
        ForeignKey("training_programs.id", ondelete="SET NULL"), index=True
    )
    goal: Mapped[str | None] = mapped_column(String(300))
    tension: Mapped[int | None] = mapped_column(SmallInteger)
    stopped: Mapped[bool] = mapped_column(Boolean, server_default=text("false"))
    note: Mapped[str | None] = mapped_column(String(1000))
    next_plan: Mapped[str | None] = mapped_column(String(300))
    homework: Mapped[str | None] = mapped_column(String(500))


class VisitTrainingActivityOrm(Base):
    """그날 한 것."""

    __tablename__ = "visit_training_activities"

    visit_id: Mapped[int] = mapped_column(
        ForeignKey("visit_training_records.visit_id", ondelete="CASCADE"), primary_key=True
    )
    option_id: Mapped[int] = mapped_column(ForeignKey("training_options.id"), primary_key=True)


class VisitTrainingReactionOrm(Base):
    """그날 상황별 긴장 정도."""

    __tablename__ = "visit_training_reactions"
    __table_args__ = (CheckConstraint("level BETWEEN 0 AND 5", name="ck_visit_training_reactions_level"),)

    visit_id: Mapped[int] = mapped_column(
        ForeignKey("visit_training_records.visit_id", ondelete="CASCADE"), primary_key=True
    )
    option_id: Mapped[int] = mapped_column(ForeignKey("training_options.id"), primary_key=True)
    level: Mapped[int] = mapped_column(SmallInteger)


class VisitRecordFieldValueOrm(Base):
    """매장 칸의 값. 칸의 종류에 맞는 값 칸 하나만 쓴다."""

    __tablename__ = "visit_record_field_values"

    visit_id: Mapped[int] = mapped_column(
        ForeignKey("visit_records.visit_id", ondelete="CASCADE"), primary_key=True
    )
    field_id: Mapped[int] = mapped_column(ForeignKey("record_fields.id"), primary_key=True)
    text_value: Mapped[str | None] = mapped_column(String(200))
    number_value: Mapped[Decimal | None] = mapped_column(Numeric(6, 1))
    bool_value: Mapped[bool | None] = mapped_column(Boolean)
