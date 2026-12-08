"""⑰ 교육 기록과 기록 양식의 표.

training_options: 목록(한 것·상황)의 항목. 기본 항목은 code 가 있고 매장이 더한 것은 code 가 NULL.
training_field_overrides: 매장이 바꾼 기본 칸(바꾸지 않은 기본 칸은 행이 없다).
record_fields: 매장이 더한 기록 칸. visit_record_field_values: 그 값.
training_programs·training_program_reactions: 아이의 교육 프로그램과 처음 긴장 정도.
visit_training_records(+activities·reactions): 방문 기록의 교육 부분.
service_menus.is_training: 교육 메뉴 표시.
search_documents 의 글 종류에 training_note·program_note, search_jobs 의 대상에 program 을 더한다.

Revision ID: 0027
Revises: 0026
"""
from alembic import op
import sqlalchemy as sa

revision = "0027"
down_revision = "0026"
branch_labels = None
depends_on = None

_OLD_KINDS = "('care_note', 'internal_note', 'visit_memo', 'pet_memo', 'condition_note', 'customer_memo')"
_NEW_KINDS = (
    "('care_note', 'internal_note', 'visit_memo', 'training_note', 'pet_memo', 'condition_note', "
    "'customer_memo', 'program_note')"
)
_OLD_SCOPES = "('visit', 'pet', 'customer')"
_NEW_SCOPES = "('visit', 'pet', 'customer', 'program')"


def _level_check(table: str) -> sa.CheckConstraint:
    return sa.CheckConstraint("level BETWEEN 0 AND 5", name=f"ck_{table}_level")


def upgrade() -> None:
    op.add_column("service_menus", sa.Column("is_training", sa.Boolean, nullable=False, server_default=sa.text("false")))

    op.create_table(
        "training_options",
        sa.Column("id", sa.BigInteger, primary_key=True),
        sa.Column("shop_id", sa.BigInteger, nullable=False),
        sa.Column("list", sa.String(10), nullable=False),
        sa.Column("code", sa.String(20)),
        sa.Column("label", sa.String(30), nullable=False),
        sa.Column("position", sa.SmallInteger, nullable=False),
        sa.Column("hidden", sa.Boolean, nullable=False, server_default=sa.text("false")),
        sa.Column("removed_at", sa.DateTime(timezone=True)),
        sa.CheckConstraint("list IN ('activity', 'situation')", name="ck_training_options_list"),
    )
    op.create_index("ix_training_options_shop_id", "training_options", ["shop_id"])
    op.create_index(
        "uq_training_options_shop_list_code", "training_options", ["shop_id", "list", "code"],
        unique=True, postgresql_where=sa.text("code IS NOT NULL"),
    )

    op.create_table(
        "training_field_overrides",
        sa.Column("shop_id", sa.BigInteger, primary_key=True),
        sa.Column("code", sa.String(20), primary_key=True),
        sa.Column("label", sa.String(30)),
        sa.Column("hidden", sa.Boolean, nullable=False),
        sa.Column("report_visible", sa.Boolean, nullable=False),
    )

    op.create_table(
        "record_fields",
        sa.Column("id", sa.BigInteger, primary_key=True),
        sa.Column("shop_id", sa.BigInteger, nullable=False),
        sa.Column("section", sa.String(10), nullable=False),
        sa.Column("label", sa.String(30), nullable=False),
        sa.Column("kind", sa.String(10), nullable=False),
        sa.Column("unit", sa.String(10)),
        sa.Column("report_visible", sa.Boolean, nullable=False, server_default=sa.text("false")),
        sa.Column("position", sa.SmallInteger, nullable=False),
        sa.Column("removed_at", sa.DateTime(timezone=True)),
        sa.CheckConstraint("section IN ('grooming', 'training')", name="ck_record_fields_section"),
        sa.CheckConstraint("kind IN ('text', 'number', 'check')", name="ck_record_fields_kind"),
    )
    op.create_index("ix_record_fields_shop_id", "record_fields", ["shop_id"])

    op.create_table(
        "training_programs",
        sa.Column("id", sa.BigInteger, primary_key=True),
        sa.Column("shop_id", sa.BigInteger, nullable=False),
        sa.Column("customer_id", sa.BigInteger, nullable=False),
        sa.Column("pet_id", sa.BigInteger, nullable=False),
        sa.Column("name", sa.String(50)),
        sa.Column("goal", sa.String(500)),
        sa.Column("background", sa.String(2000)),
        sa.Column("started_on", sa.Date, nullable=False),
        sa.Column("ended_on", sa.Date),
        sa.Column("end_note", sa.String(200)),
        sa.Column("version", sa.Integer, nullable=False, server_default=sa.text("1")),
        sa.Column("created_by_member_id", sa.BigInteger, nullable=False),
        sa.Column("created_at", sa.DateTime(timezone=True), nullable=False, server_default=sa.func.now()),
        sa.Column("updated_at", sa.DateTime(timezone=True), nullable=False, server_default=sa.func.now()),
    )
    op.create_index("ix_training_programs_shop_pet", "training_programs", ["shop_id", "pet_id"])
    op.create_index("ix_training_programs_shop_customer", "training_programs", ["shop_id", "customer_id"])

    op.create_table(
        "training_program_reactions",
        sa.Column("program_id", sa.BigInteger, sa.ForeignKey("training_programs.id", ondelete="CASCADE"), primary_key=True),
        sa.Column("option_id", sa.BigInteger, sa.ForeignKey("training_options.id"), primary_key=True),
        sa.Column("level", sa.SmallInteger, nullable=False),
        _level_check("training_program_reactions"),
    )

    op.create_table(
        "visit_training_records",
        sa.Column("visit_id", sa.BigInteger, sa.ForeignKey("visit_records.visit_id", ondelete="CASCADE"), primary_key=True),
        sa.Column("program_id", sa.BigInteger, sa.ForeignKey("training_programs.id", ondelete="SET NULL")),
        sa.Column("goal", sa.String(300)),
        sa.Column("tension", sa.SmallInteger),
        sa.Column("stopped", sa.Boolean, nullable=False, server_default=sa.text("false")),
        sa.Column("note", sa.String(1000)),
        sa.Column("next_plan", sa.String(300)),
        sa.Column("homework", sa.String(500)),
        sa.CheckConstraint("tension IS NULL OR tension BETWEEN 0 AND 5", name="ck_visit_training_records_tension"),
    )
    op.create_index("ix_visit_training_records_program_id", "visit_training_records", ["program_id"])

    op.create_table(
        "visit_training_activities",
        sa.Column("visit_id", sa.BigInteger, sa.ForeignKey("visit_training_records.visit_id", ondelete="CASCADE"), primary_key=True),
        sa.Column("option_id", sa.BigInteger, sa.ForeignKey("training_options.id"), primary_key=True),
    )

    op.create_table(
        "visit_training_reactions",
        sa.Column("visit_id", sa.BigInteger, sa.ForeignKey("visit_training_records.visit_id", ondelete="CASCADE"), primary_key=True),
        sa.Column("option_id", sa.BigInteger, sa.ForeignKey("training_options.id"), primary_key=True),
        sa.Column("level", sa.SmallInteger, nullable=False),
        _level_check("visit_training_reactions"),
    )

    op.create_table(
        "visit_record_field_values",
        sa.Column("visit_id", sa.BigInteger, sa.ForeignKey("visit_records.visit_id", ondelete="CASCADE"), primary_key=True),
        sa.Column("field_id", sa.BigInteger, sa.ForeignKey("record_fields.id"), primary_key=True),
        sa.Column("text_value", sa.String(200)),
        sa.Column("number_value", sa.Numeric(6, 1)),
        sa.Column("bool_value", sa.Boolean),
    )

    op.drop_constraint("ck_search_documents_kind", "search_documents", type_="check")
    op.create_check_constraint("ck_search_documents_kind", "search_documents", "kind IN " + _NEW_KINDS)
    op.drop_constraint("ck_search_jobs_scope", "search_jobs", type_="check")
    op.create_check_constraint("ck_search_jobs_scope", "search_jobs", "scope IN " + _NEW_SCOPES)


def downgrade() -> None:
    # 되돌릴 목록에 없는 글 종류·대상의 줄은 먼저 지운다(원본에서 다시 만들 수 있는 사본이다).
    op.execute("DELETE FROM search_documents WHERE kind IN ('training_note', 'program_note')")
    op.execute("DELETE FROM search_jobs WHERE scope = 'program'")
    op.drop_constraint("ck_search_jobs_scope", "search_jobs", type_="check")
    op.create_check_constraint("ck_search_jobs_scope", "search_jobs", "scope IN " + _OLD_SCOPES)
    op.drop_constraint("ck_search_documents_kind", "search_documents", type_="check")
    op.create_check_constraint("ck_search_documents_kind", "search_documents", "kind IN " + _OLD_KINDS)

    op.drop_table("visit_record_field_values")
    op.drop_table("visit_training_reactions")
    op.drop_table("visit_training_activities")
    op.drop_index("ix_visit_training_records_program_id", table_name="visit_training_records")
    op.drop_table("visit_training_records")
    op.drop_table("training_program_reactions")
    op.drop_index("ix_training_programs_shop_customer", table_name="training_programs")
    op.drop_index("ix_training_programs_shop_pet", table_name="training_programs")
    op.drop_table("training_programs")
    op.drop_index("ix_record_fields_shop_id", table_name="record_fields")
    op.drop_table("record_fields")
    op.drop_table("training_field_overrides")
    op.drop_index("uq_training_options_shop_list_code", table_name="training_options")
    op.drop_index("ix_training_options_shop_id", table_name="training_options")
    op.drop_table("training_options")
    op.drop_column("service_menus", "is_training")
