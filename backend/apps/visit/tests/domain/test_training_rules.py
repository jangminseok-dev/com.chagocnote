from datetime import date
from decimal import Decimal

import pytest

from visit.domain.entities.training import (
    FieldSetting,
    FieldValue,
    Progress,
    Reaction,
    RecordField,
    Session,
    TrainingProgram,
    TrainingRecord,
)
from visit.domain.errors import TrainingRefError, TrainingWithoutPetError, VisitInputError
from visit.domain.services.training_form import merged_settings
from visit.domain.services.training_rules import (
    check_field_values,
    check_training,
    first_and_now,
    program_text,
    program_title,
    report_lines,
    session_numbers,
    training_text,
)
from visit.tests.helpers.builders import but, kst, visit


def _t(**fields) -> TrainingRecord:
    base = dict(program_id=None, goal=None, activity_ids=(), reactions=(), tension=None, stopped=False,
                note=None, next_plan=None, homework=None)
    base.update(fields)
    return TrainingRecord(**base)


def _s(visit_id, starts_at, *reactions) -> Session:
    return Session(visit_id, starts_at, _t(reactions=tuple(Reaction(o, lv) for o, lv in reactions)))


def test_아이_없는_방문의_교육_부분은_TRAINING_WITHOUT_PET():
    with pytest.raises(TrainingWithoutPetError):
        check_training(visit(pet_id=None), _t())
    check_training(visit(), _t())


def test_한_것_21개_상황_21줄_겹친_항목_긴장_6은_VISIT_INPUT():
    check_training(visit(), _t(activity_ids=tuple(range(20)), reactions=tuple(Reaction(i, 1) for i in range(20))))
    for bad in (
        _t(activity_ids=tuple(range(21))),
        _t(reactions=tuple(Reaction(i, 1) for i in range(21))),
        _t(activity_ids=(1, 1)),
        _t(reactions=(Reaction(1, 1), Reaction(1, 2))),
        _t(reactions=(Reaction(1, 6),)),
        _t(reactions=(Reaction(1, -1),)),
        _t(tension=6),
        _t(tension=-1),
    ):
        with pytest.raises(VisitInputError):
            check_training(visit(), bad)


def test_긴장_0은_받는다():
    check_training(visit(), _t(tension=0, reactions=(Reaction(1, 0),)))


def test_글_칸의_한도를_넘으면_VISIT_INPUT():
    check_training(visit(), _t(goal="가" * 300, note="가" * 1000, next_plan="가" * 300, homework="가" * 500))
    for bad in (_t(goal="가" * 301), _t(note="가" * 1001), _t(next_plan="가" * 301), _t(homework="가" * 501)):
        with pytest.raises(VisitInputError):
            check_training(visit(), bad)


def test_회차는_시작_시각_순으로_1부터():
    sessions = [_s(1, kst(12, 1)), _s(2, kst(11, 24)), _s(3, kst(11, 30))]
    assert session_numbers(sessions) == {1: 3, 2: 1, 3: 2}


def test_시작_시각이_같으면_방문_ID_순이다():
    sessions = [_s(5, kst(12, 1)), _s(4, kst(12, 1))]
    assert session_numbers(sessions) == {4: 1, 5: 2}


def test_처음과_지금():
    baseline = [Reaction(10, 5)]   # 목욕
    sessions = [
        _s(1, kst(11, 1), (10, 4), (20, 4)),   # 목욕 4, 드라이 4
        _s(2, kst(11, 8), (10, 3)),
        _s(3, kst(11, 15), (30, 5)),           # 발 5
    ]
    assert first_and_now(baseline, sessions) == (Progress(10, 5, 3), Progress(20, 4, None), Progress(30, 5, None))


def test_처음_긴장_정도가_없으면_첫_회차의_값이_처음이다():
    sessions = [_s(1, kst(11, 1), (10, 4)), _s(2, kst(11, 8), (10, 2))]
    assert first_and_now([], sessions) == (Progress(10, 4, 2),)


def test_처음_긴장_정도만_있고_회차가_없으면_지금은_없다():
    assert first_and_now([Reaction(10, 5)], []) == (Progress(10, 5, None),)


def test_회차를_하나_빼면_지금이_앞_회차의_값이_된다():
    baseline = [Reaction(10, 5)]
    sessions = [_s(1, kst(11, 1), (10, 4)), _s(2, kst(11, 8), (10, 3))]
    assert first_and_now(baseline, sessions)[0].now == 3
    assert first_and_now(baseline, sessions[:1])[0] == Progress(10, 5, 4)


def _field(field_id, kind, section="training") -> RecordField:
    return RecordField(field_id, section, "칸", kind, None, False, 0, False)


FIELDS = {1: _field(1, "text"), 2: _field(2, "number"), 3: _field(3, "check"), 4: _field(4, "text", "grooming")}


def test_칸_값은_종류와_맞아야_한다():
    check_field_values(FIELDS, [FieldValue(1, text="가" * 200), FieldValue(2, number=Decimal("99999")),
                                FieldValue(3, checked=False)], True)
    check_field_values(FIELDS, [FieldValue(1, number=None)], True)   # 빈 값은 받는다
    for bad in (
        FieldValue(1, number=Decimal(1)),                 # 글 칸에 수
        FieldValue(2, text="1"),                          # 수 칸에 글
        FieldValue(3, text="x"),                          # 체크 칸에 글
        FieldValue(1, text="가" * 201),
        FieldValue(2, number=Decimal("100000")),
        FieldValue(2, number=Decimal("-1")),
        FieldValue(2, number=Decimal("1.25")),            # 소수 한 자리까지
        FieldValue(2, number=Decimal("NaN")),
        FieldValue(2, number=Decimal("Infinity")),
        FieldValue(1, text="a", number=Decimal(1)),       # 둘 이상 채움
        FieldValue(3, text="a", checked=True),
    ):
        with pytest.raises(VisitInputError):
            check_field_values(FIELDS, [bad], True)


def test_겹친_칸은_VISIT_INPUT():
    with pytest.raises(VisitInputError):
        check_field_values(FIELDS, [FieldValue(1, text="a"), FieldValue(1, text="b")], True)


def test_없는_칸은_TRAINING_REF_INVALID():
    with pytest.raises(TrainingRefError):
        check_field_values(FIELDS, [FieldValue(99, text="a")], True)


def test_교육_부분이_없는데_교육_칸의_값이_오면_VISIT_INPUT():
    with pytest.raises(VisitInputError):
        check_field_values(FIELDS, [FieldValue(1, text="a")], False)
    check_field_values(FIELDS, [FieldValue(4, text="미용 칸")], False)


def test_알림장에_나갈_줄():
    settings = merged_settings([])
    assert report_lines(_t(goal="목표", homework="숙제", note="메모", next_plan="다음"), settings) == {"goal", "homework"}
    assert report_lines(_t(), settings) == frozenset()
    assert report_lines(_t(program_id=3), settings) == {"program"}


def test_긴장_0도_켜면_알림장에_나간다():
    settings = merged_settings([FieldSetting("tension", None, False, True)])
    assert "tension" in report_lines(_t(tension=0), settings)
    assert "tension" not in report_lines(_t(tension=None), settings)


def test_멈춤은_참일_때만_나간다():
    settings = merged_settings([FieldSetting("stopped", None, False, True)])
    assert report_lines(_t(stopped=False), settings) == frozenset()
    assert report_lines(_t(stopped=True), settings) == {"stopped"}


def test_끈_칸과_알림장에_끈_칸은_나가지_않는다():
    settings = merged_settings([FieldSetting("goal", None, True, True), FieldSetting("homework", None, False, False)])
    assert report_lines(_t(goal="목표", homework="숙제"), settings) == frozenset()


def test_한_것과_상황별_줄은_있을_때만_나간다():
    settings = merged_settings([FieldSetting("reactions", None, False, True)])
    assert report_lines(_t(activity_ids=(1,), reactions=(Reaction(1, 0),)), settings) == {"activities", "reactions"}


def test_검색_글은_빈_칸을_빼고_잇는다():
    t = _t(goal=" 목표 ", note="메모", next_plan="  ", homework=None)
    assert training_text(t, [" 값 ", "", "  "]) == "목표\n메모\n값"
    assert training_text(_t(), []) is None
    assert training_text(None, ["  "]) is None
    assert training_text(None, ["매장 글"]) == "매장 글"


def _program(**fields) -> TrainingProgram:
    base = dict(id=1, shop_id=1, customer_id=1, pet_id=101, name=None, goal=None, background=None,
                started_on=date(2026, 11, 1), ended_on=None, end_note=None, baseline=(), version=1)
    base.update(fields)
    return TrainingProgram(**base)


def test_프로그램_이름이_없으면_교육_N():
    assert program_title(None, 2) == "교육 2"
    assert program_title("입질 없는 미용", 2) == "입질 없는 미용"


def test_프로그램_글은_이름_목표_시작_상태_끝낸_까닭이다():
    p = _program(name="입질", goal="목표", background=" 상태 ", end_note="끝")
    assert program_text(p) == "입질\n목표\n상태\n끝"
    assert program_text(_program()) is None
    assert _program().active
    assert not but(_program(), ended_on=date(2026, 12, 1)).active
