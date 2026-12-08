import pytest

from visit.app.dtos.add_record_field_dto import AddRecordFieldCommand
from visit.app.dtos.add_training_option_dto import AddTrainingOptionCommand
from visit.app.dtos.get_training_form_dto import GetTrainingFormQuery
from visit.app.dtos.remove_record_field_dto import RemoveRecordFieldCommand
from visit.app.dtos.remove_training_option_dto import RemoveTrainingOptionCommand
from visit.app.dtos.update_record_field_dto import UpdateRecordFieldCommand
from visit.app.dtos.update_training_fields_dto import UpdateTrainingFieldsCommand
from visit.app.dtos.update_training_option_dto import UpdateTrainingOptionCommand
from visit.app.use_cases.add_record_field_interactor import AddRecordFieldInteractor
from visit.app.use_cases.add_training_option_interactor import AddTrainingOptionInteractor
from visit.app.use_cases.get_training_form_interactor import GetTrainingFormInteractor
from visit.app.use_cases.remove_record_field_interactor import RemoveRecordFieldInteractor
from visit.app.use_cases.remove_training_option_interactor import RemoveTrainingOptionInteractor
from visit.app.use_cases.update_record_field_interactor import UpdateRecordFieldInteractor
from visit.app.use_cases.update_training_fields_interactor import UpdateTrainingFieldsInteractor
from visit.app.use_cases.update_training_option_interactor import UpdateTrainingOptionInteractor
from visit.domain.entities.training import ACTIVITY, GROOMING, SITUATION, TRAINING, FieldSetting
from visit.domain.errors import RecordFieldNotFoundError, TrainingOptionNotFoundError, VisitInputError
from visit.tests.helpers.builders import ctx, kst
from visit.tests.helpers.fakes import FakeTrainingForm

NOW = kst(12, 8, 10)


async def _form(form: FakeTrainingForm, shop_id: int = 1):
    return await GetTrainingFormInteractor(form).get_training_form(GetTrainingFormQuery(ctx=ctx(shop_id)))


async def test_양식을_처음_읽으면_기본_항목이_생긴다():
    form = FakeTrainingForm()
    view = await _form(form)
    assert (len(view.options[ACTIVITY]), len(view.options[SITUATION])) == (7, 10)
    assert [o.code for o in view.options[ACTIVITY]][:3] == ["mat", "tub", "touch"]
    assert len(view.fields) == 9 and len(view.levels) == 6
    assert view.record_fields == {GROOMING: (), TRAINING: ()}


async def test_기본_칸_이름을_바꾸면_label_과_default_label_이_다르다():
    form = FakeTrainingForm()
    views = await UpdateTrainingFieldsInteractor(form).update_training_fields(UpdateTrainingFieldsCommand(
        ctx=ctx(), settings=(FieldSetting("tension", "FAS", False, True),)))
    tension = next(v for v in views if v.code == "tension")
    assert (tension.label, tension.default_label, tension.report_visible) == ("FAS", "긴장 정도", True)
    assert [v.code for v in views][:2] == ["program", "goal"]   # 아홉 칸이 기본 순서로 온다
    assert next(v for v in await _fields(form) if v.code == "goal").label == "오늘의 목표"


async def _fields(form):
    return (await _form(form)).fields


async def test_프로그램을_끄면_VISIT_INPUT():
    form = FakeTrainingForm()
    with pytest.raises(VisitInputError):
        await UpdateTrainingFieldsInteractor(form).update_training_fields(UpdateTrainingFieldsCommand(
            ctx=ctx(), settings=(FieldSetting("program", None, True, True),)))
    assert form.journal == []


async def test_기본_칸_설정은_보내지_않은_코드를_기본값으로_돌린다():
    form = FakeTrainingForm()
    interactor = UpdateTrainingFieldsInteractor(form)
    await interactor.update_training_fields(UpdateTrainingFieldsCommand(
        ctx=ctx(), settings=(FieldSetting("goal", "목표", True, False),)))
    views = await interactor.update_training_fields(UpdateTrainingFieldsCommand(ctx=ctx(), settings=()))
    assert next(v for v in views if v.code == "goal") == next(v for v in await _fields(FakeTrainingForm()) if v.code == "goal")


async def test_기본_항목은_지우지_못하고_끌_수는_있다():
    form = FakeTrainingForm()
    view = await _form(form)
    mat = view.options[ACTIVITY][0]
    with pytest.raises(VisitInputError, match="기본 항목은 지울 수 없고 끌 수 있습니다"):
        await RemoveTrainingOptionInteractor(form, lambda: NOW).remove_training_option(
            RemoveTrainingOptionCommand(ctx=ctx(), option_id=mat.id))
    hidden = await UpdateTrainingOptionInteractor(form).update_training_option(
        UpdateTrainingOptionCommand(ctx=ctx(), option_id=mat.id, label="매트", position=0, hidden=True))
    assert (hidden.hidden, hidden.code) == (True, "mat")


async def test_매장이_더한_항목은_지우면_목록에서_빠지고_행은_남는다():
    form = FakeTrainingForm()
    added = await AddTrainingOptionInteractor(form).add_training_option(
        AddTrainingOptionCommand(ctx=ctx(), list=ACTIVITY, label="공 던지기"))
    await RemoveTrainingOptionInteractor(form, lambda: NOW).remove_training_option(
        RemoveTrainingOptionCommand(ctx=ctx(), option_id=added.id))
    assert added.id not in [o.id for o in await form.list_options(ctx())]
    assert (await form.options_by_ids(ctx(), [added.id]))[added.id].removed is True


async def test_없거나_다른_매장의_항목은_NOT_FOUND():
    form = FakeTrainingForm()
    theirs = (await _form(form, shop_id=2)).options[ACTIVITY][0]
    with pytest.raises(TrainingOptionNotFoundError):
        await RemoveTrainingOptionInteractor(form, lambda: NOW).remove_training_option(
            RemoveTrainingOptionCommand(ctx=ctx(shop_id=1), option_id=theirs.id))
    with pytest.raises(TrainingOptionNotFoundError):
        await UpdateTrainingOptionInteractor(form).update_training_option(
            UpdateTrainingOptionCommand(ctx=ctx(shop_id=1), option_id=theirs.id, label="침입", position=0,
                                        hidden=False))


async def test_목록_61번째는_VISIT_INPUT():
    form = FakeTrainingForm()
    await _form(form)   # 한 것 7개
    add = AddTrainingOptionInteractor(form)
    for n in range(53):
        await add.add_training_option(AddTrainingOptionCommand(ctx=ctx(), list=ACTIVITY, label=f"항목 {n}"))
    with pytest.raises(VisitInputError):
        await add.add_training_option(AddTrainingOptionCommand(ctx=ctx(), list=ACTIVITY, label="하나 더"))
    # 상황 목록은 따로 센다
    await add.add_training_option(AddTrainingOptionCommand(ctx=ctx(), list=SITUATION, label="하나 더"))


async def test_항목_이름이_비었거나_목록이_틀리면_VISIT_INPUT():
    add = AddTrainingOptionInteractor(FakeTrainingForm())
    for list_, label in ((ACTIVITY, " "), (ACTIVITY, "가" * 31), ("etc", "공")):
        with pytest.raises(VisitInputError):
            await add.add_training_option(AddTrainingOptionCommand(ctx=ctx(), list=list_, label=label))


async def test_수_칸에_단위를_붙인다():
    field = await AddRecordFieldInteractor(FakeTrainingForm()).add_record_field(
        AddRecordFieldCommand(ctx=ctx(), section=TRAINING, kind="number", label="쉬는 시간", unit="분",
                              report_visible=False))
    assert (field.label, field.kind, field.unit, field.section) == ("쉬는 시간", "number", "분", TRAINING)


async def test_글_칸에_단위를_붙이면_VISIT_INPUT():
    with pytest.raises(VisitInputError):
        await AddRecordFieldInteractor(FakeTrainingForm()).add_record_field(
            AddRecordFieldCommand(ctx=ctx(), section=TRAINING, kind="text", label="메모", unit="분",
                                  report_visible=False))


async def test_교육_부분_21번째_칸은_VISIT_INPUT():
    add = AddRecordFieldInteractor(FakeTrainingForm())
    for n in range(20):
        await add.add_record_field(AddRecordFieldCommand(ctx=ctx(), section=TRAINING, kind="text",
                                                         label=f"칸 {n}", unit=None, report_visible=False))
    with pytest.raises(VisitInputError):
        await add.add_record_field(AddRecordFieldCommand(ctx=ctx(), section=TRAINING, kind="text", label="하나 더",
                                                         unit=None, report_visible=False))
    # 미용 부분은 따로 센다
    await add.add_record_field(AddRecordFieldCommand(ctx=ctx(), section=GROOMING, kind="check", label="하나 더",
                                                     unit=None, report_visible=False))


async def test_칸을_고치면_종류는_그대로고_지운_칸은_NOT_FOUND다():
    form = FakeTrainingForm()
    field = await AddRecordFieldInteractor(form).add_record_field(AddRecordFieldCommand(
        ctx=ctx(), section=TRAINING, kind="number", label="쉬는 시간", unit="분", report_visible=False))
    changed = await UpdateRecordFieldInteractor(form).update_record_field(UpdateRecordFieldCommand(
        ctx=ctx(), field_id=field.id, label="휴식", unit="초", report_visible=True, position=3))
    assert (changed.label, changed.unit, changed.report_visible, changed.position, changed.kind) == (
        "휴식", "초", True, 3, "number")
    await RemoveRecordFieldInteractor(form, lambda: NOW).remove_record_field(
        RemoveRecordFieldCommand(ctx=ctx(), field_id=field.id))
    assert (await form.fields_by_ids(ctx(), [field.id]))[field.id].removed is True
    with pytest.raises(RecordFieldNotFoundError):
        await UpdateRecordFieldInteractor(form).update_record_field(UpdateRecordFieldCommand(
            ctx=ctx(), field_id=field.id, label="다시", unit=None, report_visible=False, position=0))
    with pytest.raises(RecordFieldNotFoundError):
        await RemoveRecordFieldInteractor(form, lambda: NOW).remove_record_field(
            RemoveRecordFieldCommand(ctx=ctx(), field_id=999))
