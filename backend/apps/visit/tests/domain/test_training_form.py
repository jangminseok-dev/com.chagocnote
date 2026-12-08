import pytest

from visit.domain.entities.training import FieldSetting
from visit.domain.errors import VisitInputError
from visit.domain.services.training_form import (
    DEFAULT_FIELDS,
    DEFAULT_OPTIONS,
    LEVELS,
    check_field,
    check_field_settings,
    check_option,
    label_of,
    level_name,
    merged_settings,
)


def test_단계는_여섯이고_0은_편안함_5는_공격이다():
    assert [level.name for level in LEVELS] == ["편안함", "살짝 긴장", "긴장", "많이 긴장", "심함", "공격"]
    assert [level.value for level in LEVELS] == [0, 1, 2, 3, 4, 5]
    assert level_name(0) == "편안함"
    assert level_name(5) == "공격"
    assert LEVELS[5].text == "으르렁, 이빨을 드러냄, 입질, 물기"


def test_기본_항목은_한_것_일곱과_상황_열이다():
    assert len(DEFAULT_OPTIONS["activity"]) == 7
    assert len(DEFAULT_OPTIONS["situation"]) == 10


def test_기본_칸은_아홉이고_바꾼_것만_덮는다():
    merged = merged_settings([FieldSetting("tension", "FAS", False, True)])
    assert [s.code for s in merged] == [d.code for d in DEFAULT_FIELDS]
    assert len(merged) == 9
    assert merged[4] == FieldSetting("tension", "FAS", False, True)
    assert label_of(merged[4]) == "FAS"
    assert merged[0] == FieldSetting("program", None, False, True)
    assert label_of(merged[0]) == "프로그램"
    assert [s.report_visible for s in merged] == [True, True, True, False, True, False, False, False, True]


@pytest.mark.parametrize("setting", [
    FieldSetting("program", None, True, True),
    FieldSetting("note", None, False, True),
    FieldSetting("next_plan", None, False, True),
])
def test_프로그램은_끌_수_없고_교육_메모와_다음에_할_것은_알림장에_켤_수_없다(setting):
    with pytest.raises(VisitInputError):
        check_field_settings([setting])


def test_끌_수_있는_칸과_알림장에_켤_수_있는_칸은_받는다():
    check_field_settings([FieldSetting("goal", "목표", True, False), FieldSetting("tension", None, False, True)])


def test_모르는_코드와_겹친_코드는_VISIT_INPUT():
    with pytest.raises(VisitInputError):
        check_field_settings([FieldSetting("nope", None, False, False)])
    with pytest.raises(VisitInputError):
        check_field_settings([FieldSetting("goal", None, False, True), FieldSetting("goal", "x", False, True)])


def test_칸_이름은_30자까지이고_비울_수_없다():
    check_field_settings([FieldSetting("goal", "가" * 30, False, True)])
    with pytest.raises(VisitInputError):
        check_field_settings([FieldSetting("goal", "가" * 31, False, True)])
    with pytest.raises(VisitInputError):
        check_field_settings([FieldSetting("goal", "  ", False, True)])


def test_목록_하나에_61번째_항목은_VISIT_INPUT():
    check_option("새 항목", 59)
    with pytest.raises(VisitInputError):
        check_option("새 항목", 60)


def test_항목_이름은_30자까지다():
    check_option("가" * 30, 0)
    with pytest.raises(VisitInputError):
        check_option("가" * 31, 0)
    with pytest.raises(VisitInputError):
        check_option(" ", 0)


def test_부분마다_21번째_칸은_VISIT_INPUT():
    check_field("training", "text", "칸", None, 19)
    with pytest.raises(VisitInputError):
        check_field("training", "text", "칸", None, 20)


def test_단위는_수_칸에만_붙는다():
    check_field("grooming", "number", "시간", "분", 0)
    with pytest.raises(VisitInputError):
        check_field("grooming", "text", "시간", "분", 0)
    with pytest.raises(VisitInputError):
        check_field("grooming", "check", "시간", "분", 0)
    with pytest.raises(VisitInputError):
        check_field("grooming", "number", "시간", "가" * 11, 0)


def test_부분과_종류는_정해진_것만_받는다():
    with pytest.raises(VisitInputError):
        check_field("other", "text", "칸", None, 0)
    with pytest.raises(VisitInputError):
        check_field("training", "date", "칸", None, 0)
