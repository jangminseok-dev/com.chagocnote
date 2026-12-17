"""⑰ 기본 양식 — 긴장 정도의 단계, 기본 항목, 기본 칸 아홉, 매장이 바꾼 설정의 검사(설계 5·6·7절)."""
from __future__ import annotations

from collections.abc import Iterable, Sequence
from dataclasses import dataclass

from visit.domain.entities.training import ACTIVITY, FIELD_KINDS, SECTIONS, SITUATION, FieldSetting
from visit.domain.errors import VisitInputError

MAX_LABEL = 30
MAX_UNIT = 10
MAX_OPTIONS_PER_LIST = 60   # 끈 것 포함, 지운 것 제외
MAX_FIELDS_PER_SECTION = 20


@dataclass(frozen=True)
class Level:
    value: int
    name: str
    text: str


# 단계의 이름과 글은 매장이 바꾸지 못한다 — 바뀌면 처음과 지금의 비교가 뜻을 잃는다.
LEVELS: tuple[Level, ...] = (
    Level(0, "편안함", "몸이 풀려 있다. 간식을 먹고 다가온다"),
    Level(1, "살짝 긴장", "입술 핥기, 하품, 눈을 피함. 간식은 먹는다"),
    Level(2, "긴장", "몸이 굳고 피하려 한다. 간식을 망설인다"),
    Level(3, "많이 긴장", "떨거나 벗어나려 한다. 간식을 먹지 않는다"),
    Level(4, "심함", "얼어붙거나 발버둥친다. 비명. 공격은 없다"),
    Level(5, "공격", "으르렁, 이빨을 드러냄, 입질, 물기"),
)


def level_name(value: int) -> str:
    return LEVELS[value].name


DEFAULT_OPTIONS: dict[str, tuple[tuple[str, str], ...]] = {
    ACTIVITY: (("mat", "매트"), ("tub", "욕조"), ("touch", "터치 둔감화"), ("sound", "도구 소리"),
               ("play", "놀이"), ("nosework", "노즈워크"), ("rest", "쉬는 시간")),
    SITUATION: (("bath", "목욕"), ("towel", "수건"), ("dry", "드라이"), ("brush", "빗질"),
                ("clipper", "클리퍼"), ("scissors", "가위"), ("face", "얼굴"), ("ears", "귀"),
                ("paws", "발"), ("nails", "발톱")),
}


@dataclass(frozen=True)
class FieldDefault:
    code: str
    label: str
    hideable: bool         # 끌 수 있는가
    report_default: bool   # 알림장에 나가는 것이 기본인가
    reportable: bool       # 알림장에 켤 수 있는가


DEFAULT_FIELDS: tuple[FieldDefault, ...] = (
    FieldDefault("program", "프로그램", False, True, True),
    FieldDefault("goal", "오늘의 목표", True, True, True),
    FieldDefault("activities", "오늘 한 교육", True, True, True),
    FieldDefault("reactions", "상황별 긴장 정도", True, False, True),
    FieldDefault("tension", "긴장 정도", True, False, True),
    FieldDefault("stopped", "멈춤", True, False, True),
    FieldDefault("note", "교육 메모", True, False, False),
    FieldDefault("next_plan", "다음에 할 것", True, False, False),
    FieldDefault("homework", "집에서 해 볼 것", True, True, True),
)
_DEFAULTS_BY_CODE = {d.code: d for d in DEFAULT_FIELDS}


def merged_settings(overrides: Iterable[FieldSetting]) -> tuple[FieldSetting, ...]:
    """DEFAULT_FIELDS 순서로 아홉 개. 매장이 바꾼 것만 덮는다."""
    by_code = {s.code: s for s in overrides}
    return tuple(
        by_code.get(d.code) or FieldSetting(d.code, None, False, d.report_default)
        for d in DEFAULT_FIELDS
    )


def label_of(setting: FieldSetting) -> str:
    return setting.label if setting.label is not None else _DEFAULTS_BY_CODE[setting.code].label


def check_field_settings(settings: Sequence[FieldSetting]) -> None:
    codes = [s.code for s in settings]
    if len(codes) != len(set(codes)):
        raise VisitInputError("같은 칸의 설정이 두 번 있습니다.")
    for s in settings:
        default = _DEFAULTS_BY_CODE.get(s.code)
        if default is None:
            raise VisitInputError("알 수 없는 기본 칸입니다.")
        if s.label is not None and (not s.label.strip() or len(s.label) > MAX_LABEL):
            raise VisitInputError(f"칸 이름은 1자 이상 {MAX_LABEL}자 이하여야 합니다.")
        if s.hidden and not default.hideable:
            raise VisitInputError("이 칸은 끌 수 없습니다.")
        if s.report_visible and not default.reportable:
            raise VisitInputError("이 칸은 알림장에 보일 수 없습니다.")


def check_option(label: str, existing: int) -> None:
    """항목 하나를 더할 때 — existing 은 그 목록의 지금 항목 수(끈 것 포함, 지운 것 제외)."""
    if not label.strip() or len(label) > MAX_LABEL:
        raise VisitInputError(f"항목 이름은 1자 이상 {MAX_LABEL}자 이하여야 합니다.")
    if existing >= MAX_OPTIONS_PER_LIST:
        raise VisitInputError(f"목록 하나에 항목은 {MAX_OPTIONS_PER_LIST}개까지입니다.")


def check_field(section: str, kind: str, label: str, unit: str | None, existing: int) -> None:
    """매장 칸 하나를 더할 때 — existing 은 그 부분의 지금 칸 수(지운 것 제외)."""
    if section not in SECTIONS:
        raise VisitInputError("칸을 놓을 부분이 올바르지 않습니다.")
    if kind not in FIELD_KINDS:
        raise VisitInputError("칸의 종류가 올바르지 않습니다.")
    if not label.strip() or len(label) > MAX_LABEL:
        raise VisitInputError(f"칸 이름은 1자 이상 {MAX_LABEL}자 이하여야 합니다.")
    if unit is not None:
        if kind != "number":
            raise VisitInputError("단위는 수 칸에만 붙일 수 있습니다.")
        if len(unit) > MAX_UNIT:
            raise VisitInputError(f"단위는 {MAX_UNIT}자까지입니다.")
    if existing >= MAX_FIELDS_PER_SECTION:
        raise VisitInputError(f"부분마다 칸은 {MAX_FIELDS_PER_SECTION}개까지입니다.")
