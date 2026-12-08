from __future__ import annotations

from collections.abc import Iterable
from dataclasses import dataclass

from hub.app.dtos.shop_context import ShopContext
from visit.domain.entities.training import FieldSetting, RecordField, TrainingOption
from visit.domain.services.training_form import DEFAULT_FIELDS, Level, label_of, merged_settings


@dataclass(frozen=True)
class GetTrainingFormQuery:
    ctx: ShopContext


@dataclass(frozen=True)
class FieldSettingView:
    """기본 칸 하나 — 매장이 바꾼 이름과 기본 이름을 함께 보여 준다."""

    code: str
    label: str
    default_label: str
    hidden: bool
    hideable: bool
    report_visible: bool
    reportable: bool


@dataclass(frozen=True)
class TrainingFormView:
    levels: tuple[Level, ...]
    fields: tuple[FieldSettingView, ...]
    options: dict[str, tuple[TrainingOption, ...]]        # 목록 이름 → 항목
    record_fields: dict[str, tuple[RecordField, ...]]     # 부분 → 매장 칸


def field_views(overrides: Iterable[FieldSetting]) -> tuple[FieldSettingView, ...]:
    """DEFAULT_FIELDS 순서로 아홉 칸 — 바꾸지 않은 칸은 기본값이다."""
    return tuple(
        FieldSettingView(
            code=default.code, label=label_of(setting), default_label=default.label, hidden=setting.hidden,
            hideable=default.hideable, report_visible=setting.report_visible, reportable=default.reportable,
        )
        for default, setting in zip(DEFAULT_FIELDS, merged_settings(overrides), strict=True)
    )
