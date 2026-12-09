"""⑱ 쉬는 아이 — 다시 올 때 설정에 자동 전환과 개월 수.

visit_shop_settings.auto_rest: 방문도 예약도 없이 오래된 아이를 저절로 쉬는 아이로 볼지(켬).
visit_shop_settings.rest_after_months: 그 기간(개월, 1~12, 처음 6). 쉬는 아이는 저장하지 않고 읽을 때 센다.

Revision ID: 0028
Revises: 0027
"""
from alembic import op
import sqlalchemy as sa

revision = "0028"
down_revision = "0027"
branch_labels = None
depends_on = None


def upgrade() -> None:
    op.add_column("visit_shop_settings",
                  sa.Column("auto_rest", sa.Boolean, nullable=False, server_default=sa.true()))
    op.add_column("visit_shop_settings",
                  sa.Column("rest_after_months", sa.SmallInteger, nullable=False, server_default="6"))
    op.create_check_constraint(
        "ck_visit_shop_settings_rest_after_months", "visit_shop_settings", "rest_after_months BETWEEN 1 AND 12")


def downgrade() -> None:
    op.drop_constraint("ck_visit_shop_settings_rest_after_months", "visit_shop_settings", type_="check")
    op.drop_column("visit_shop_settings", "rest_after_months")
    op.drop_column("visit_shop_settings", "auto_rest")
