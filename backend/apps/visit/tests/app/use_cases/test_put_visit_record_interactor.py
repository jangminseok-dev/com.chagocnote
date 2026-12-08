from dataclasses import replace
from datetime import date
from decimal import Decimal

import pytest

from hub.app.errors import FamilyNotFoundError, MediaClaimAlreadyAttachedError
from visit.app.dtos.put_visit_record_dto import PutVisitRecordCommand
from visit.app.use_cases.put_visit_record_interactor import PutVisitRecordInteractor
from visit.domain.entities.training import ACTIVITY, SITUATION, TRAINING, FieldValue, Reaction, RecordField, TrainingOption, TrainingRecord
from visit.domain.entities.visit_record import RecordItem, RecordMedia, VisitRecord
from visit.domain.errors import (
    MenuNotAvailableError,
    RecordMediaLimitError,
    RecordSalesForbiddenError,
    RecordVersionConflictError,
    TrainingRefError,
    TrainingWithoutPetError,
    VisitInputError,
    VisitNoRecordYetError,
    VisitNotFoundError,
)
from visit.domain.value_objects.record_input import MediaPlacement, RecordInput
from visit.tests.helpers.builders import ctx, kst
from visit.tests.helpers.fakes import (
    FakeDirectory,
    FakeEvents,
    FakeLibrary,
    FakeMenus,
    FakePrograms,
    FakeRecords,
    FakeTrainingForm,
    FakeVisits,
    Journal,
)


class _World:
    def __init__(self, status="in_progress"):
        self.journal = Journal()
        self.visits = FakeVisits(self.journal)
        self.directory = FakeDirectory(self.journal)
        self.directory.family(1, pets=(101,))
        self.records = FakeRecords(self.visits, self.journal)
        self.menus = FakeMenus(self.journal)
        self.library = FakeLibrary(self.journal)
        self.visit = self.visits.seed(status=status, started_at=kst(9, 23, 14) if status != "reserved" else None)
        self.bath = self.menus.seed("목욕", price=30_000)
        self.events = FakeEvents(self.journal)
        self.form = FakeTrainingForm(self.journal)
        self.programs = FakePrograms(self.records, self.journal)
        self.interactor = PutVisitRecordInteractor(self.visits, self.visits, self.records, self.menus,
                                                   self.directory, self.library, events=self.events,
                                                   form=self.form, programs=self.programs)

    def option(self, option_id, list_=ACTIVITY, label="항목", shop_id=1, hidden=False, removed=False, position=0):
        self.form.options[option_id] = (shop_id, TrainingOption(option_id, list_, None, label, position, hidden,
                                                                removed))
        return option_id

    def field(self, field_id, kind="text", section=TRAINING, label="칸", unit=None, shop_id=1, removed=False):
        self.form.fields[field_id] = (shop_id, RecordField(field_id, section, label, kind, unit, False, 0, removed))
        return field_id

    async def put(self, record, version=None, context=None):
        return await self.interactor.put_visit_record(
            PutVisitRecordCommand(ctx=context or ctx(), visit_id=self.visit.id, version=version, record=record))

    def existing(self, media=(), version=2, **fields):
        return self.records.seed(VisitRecord(
            visit_id=self.visit.id, weight_kg=None, care_note="옛 메모", internal_note=None, payment_method=None,
            total_amount=None, items=(), media=tuple(media), version=version, created_by_member_id=7,
            updated_by_member_id=7, **fields))


def record(weight=None, items=(), media=(), total=None, payment=None, care="눈물 자국 관리", training=None,
           field_values=()):
    return RecordInput(weight_kg=weight, care_note=care, internal_note="예민함", payment_method=payment,
                       total_amount=total, items=tuple(items), media=tuple(media), training=training,
                       field_values=tuple(field_values))


def training(activity_ids=(), reactions=(), tension=None, stopped=False, program_id=None, goal=None, note=None,
             next_plan=None, homework=None):
    return TrainingRecord(program_id=program_id, goal=goal, activity_ids=tuple(activity_ids),
                          reactions=tuple(reactions), tension=tension, stopped=stopped, note=note,
                          next_plan=next_plan, homework=homework)


def at(media_id, phase="after", order=0):
    return MediaPlacement(media_id=media_id, phase=phase, sort_order=order)


async def test_처음_쓰면_버전_1_이고_잠근_뒤_가져가고_저장하고_몸무게를_넘긴다():
    w = _World()
    w.library.add(51)
    w.library.add(52, kind="video")
    view = await w.put(record(Decimal("3.4"), [RecordItem(w.bath.id, 28_000)], [at(51), at(52, "before")],
                              total=28_000, payment="card"))
    assert (view.version, view.total_amount, view.payment_method, view.weight_kg) == (1, 28_000, "card", Decimal("3.4"))
    assert [(i.name, i.amount) for i in view.items] == [("목욕", 28_000)]
    assert [(m.media_id, m.kind, m.phase, m.thumb_url) for m in view.media] == [
        (51, "photo", "after", "t/51"), (52, "video", "before", "t/52")]
    assert [e[0] for e in w.journal] == ["lock_family", "lock_visits", "claim", "release", "save_record",
                                         "set_pet_weight"]
    assert w.records.rows[w.visit.id].created_by_member_id == 11


async def test_다시_쓰면_버전이_오르고_남은_사진은_다시_가져가지_않고_빠진_사진은_놓는다():
    w = _World()
    for i in (51, 52, 53):
        w.library.add(i, attached=i in (51, 52))
    w.existing(media=[RecordMedia(51, "photo", "after", 0), RecordMedia(52, "photo", "after", 1)])
    view = await w.put(record(media=[at(52, order=0), at(53, order=1)]), version=2)
    assert view.version == 3
    assert ("claim", [53]) in w.journal and ("release", [51]) in w.journal
    assert w.records.rows[w.visit.id].created_by_member_id == 7   # 처음 쓴 사람은 그대로


async def test_돈_칸은_sales_write_가_없으면_잠그기_전에_403():
    w = _World()
    no_sales = replace(ctx(role="staff"), permissions=frozenset({"record:write"}))
    for wanted in (record(total=0), record(items=[RecordItem(1, 0)]), record(payment="cash")):
        with pytest.raises(RecordSalesForbiddenError):
            await w.put(wanted, context=no_sales)
    assert w.journal == []
    assert (await w.put(record(Decimal("3.1")), context=no_sales)).version == 1   # 돈 칸이 없으면 된다


@pytest.mark.parametrize("status", ["reserved", "canceled", "no_show"])
async def test_시작하지_않은_방문은_VISIT_NO_RECORD_YET(status):
    w = _World(status="reserved")
    w.visits.rows[w.visit.id] = replace(w.visit, status=status)
    with pytest.raises(VisitNoRecordYetError):
        await w.put(record())
    assert "save_record" not in [e[0] for e in w.journal]


async def test_버전이_어긋나면_아무것도_가져가지_않는다():
    w = _World()
    w.library.add(51)
    w.existing(version=4)
    for version in (None, 3):
        with pytest.raises(RecordVersionConflictError):
            await w.put(record(media=[at(51)]), version=version)
    assert "claim" not in [e[0] for e in w.journal]


async def test_다른_매장의_메뉴는_422_MENU_NOT_FOUND_보관한_메뉴는_된다():
    w = _World()
    theirs = w.menus.seed("남의 메뉴", shop_id=2)
    with pytest.raises(MenuNotAvailableError):
        await w.put(record(items=[RecordItem(theirs.id, 1000)]))
    old = w.menus.seed("옛 메뉴", archived=True)
    assert [i.name for i in (await w.put(record(items=[RecordItem(old.id, 1000)]))).items] == ["옛 메뉴"]


async def test_한도를_넘으면_거절한다():
    w = _World()
    for i in range(1, 32):
        w.library.add(i)
    with pytest.raises(RecordMediaLimitError):
        await w.put(record(media=[at(i, order=i) for i in range(1, 32)]))
    assert "save_record" not in [e[0] for e in w.journal]


async def test_다른_기록에_붙은_미디어는_허브_오류가_그대로_나간다():
    w = _World()
    w.library.add(51, attached=True)
    with pytest.raises(MediaClaimAlreadyAttachedError):
        await w.put(record(media=[at(51)]))


async def test_옛_방문의_기록을_고치면_현재_몸무게는_그대로다():
    w = _World(status="completed")
    w.visits.seed(status="completed", starts_at=kst(9, 30, 14))   # 더 최근에 미용한 방문
    await w.put(record(Decimal("2.9")))
    assert "set_pet_weight" not in [e[0] for e in w.journal]


async def test_몸무게를_바꾸지_않고_메모만_고치면_현재_몸무게를_건드리지_않는다():
    w = _World()
    await w.put(record(Decimal("3.4")))
    w.journal.clear()
    await w.put(record(Decimal("3.4"), care="발톱 정리"), version=1)
    assert "set_pet_weight" not in [e[0] for e in w.journal]
    await w.put(record(Decimal("3.5"), care="발톱 정리"), version=2)   # 바꾸면 넘긴다
    assert "set_pet_weight" in [e[0] for e in w.journal]


async def test_익명화한_고객과_다른_매장의_방문은_쓸_수_없다():
    w = _World()
    w.directory.families.clear()
    with pytest.raises(FamilyNotFoundError):
        await w.put(record())
    with pytest.raises(VisitNotFoundError):
        await w.put(record(), context=ctx(shop_id=2))


async def test_알림장에서_뺀_사진은_기록을_다시_저장해도_빠져_있다():
    """R5 — 저장은 미디어 줄을 지우고 다시 넣는다. 뺀 표시는 자리가 아니라 미디어 ID 를 따라간다."""
    w = _World(status="completed")
    for i in (51, 52, 53):
        w.library.add(i, attached=i != 53)
    w.existing(media=[RecordMedia(51, "photo", "after", 0, hidden=True), RecordMedia(52, "photo", "after", 1)])

    await w.put(record(media=[at(53, order=0), at(52, order=1), at(51, "before", 0)]), version=2)   # 자리를 바꿨다

    assert {m.media_id: m.hidden for m in w.records.rows[w.visit.id].media} == {53: False, 52: False, 51: True}
    await w.put(record(care="메모만 고침", media=[at(53, order=0), at(52, order=1), at(51, "before", 0)]), version=3)
    assert {m.media_id: m.hidden for m in w.records.rows[w.visit.id].media} == {53: False, 52: False, 51: True}


async def test_기록_응답에는_뺀_표시가_없다():
    w = _World(status="completed")
    w.library.add(51, attached=True)
    w.existing(media=[RecordMedia(51, "photo", "after", 0, hidden=True)])
    view = await w.put(record(media=[at(51)]), version=2)
    assert not hasattr(view.media[0], "hidden")


async def test_저장하면_그_방문을_다시_색인하라고_알린다():
    world = _World()
    await world.put(record())
    assert world.events.changed == [("visit", world.visit.id)]


async def test_거절된_저장은_알리지_않는다():
    world = _World(status="reserved")
    with pytest.raises(VisitNoRecordYetError):
        await world.put(record())
    assert world.events.changed == []


# ── ⑰ 교육 부분과 매장 칸의 값

async def test_교육_부분을_함께_저장한다():
    w = _World()
    mat, bath = w.option(1, label="매트", position=0), w.option(2, label="욕조", position=1)
    car = w.option(11, SITUATION, "차 소리", position=1)
    stranger = w.option(12, SITUATION, "낯선 사람", position=0)
    memo = w.field(21, "text", label="특이사항")
    number = w.field(22, "number", label="쉬는 시간", unit="분")
    wanted = training([bath, mat], [Reaction(car, 3), Reaction(stranger, 0)], tension=4, stopped=True, goal="앉아",
                      note="메모", next_plan="다음", homework="집에서")
    view = await w.put(record(training=wanted, field_values=[FieldValue(memo, text="짖음"),
                                                              FieldValue(number, number=Decimal("7.5"))]))
    assert w.records.rows[w.visit.id].training == wanted
    t = view.training
    assert [(a.id, a.label) for a in t.activities] == [(mat, "매트"), (bath, "욕조")]   # 항목 순서대로
    assert [(r.option_id, r.label, r.level) for r in t.reactions] == [(stranger, "낯선 사람", 0), (car, "차 소리", 3)]
    assert (t.goal, t.tension, t.stopped, t.note, t.next_plan, t.homework) == ("앉아", 4, True, "메모", "다음", "집에서")
    assert (t.program_id, t.program_title, t.session_no) == (None, None, None)
    assert [(v.field_id, v.section, v.label, v.kind, v.unit, v.text, v.number, v.checked)
            for v in view.field_values] == [
        (memo, "training", "특이사항", "text", None, "짖음", None, None),
        (number, "training", "쉬는 시간", "number", "분", None, Decimal("7.5"), None)]


async def test_칸을_하나도_적지_않은_교육_부분도_있는_것이다():
    w = _World()
    view = await w.put(record(training=training()))
    assert w.records.rows[w.visit.id].training is not None
    assert view.training is not None and view.training.activities == [] and view.training.tension is None


def legacy(**fields):
    """training·field_values 키를 모르는 예전 앱의 본문 — 두 부분 모두 지금 값을 둔다."""
    return replace(record(**fields), keep_training=True, keep_field_values=True)


async def test_training_키가_없는_예전_본문은_교육_부분과_칸_값을_그대로_둔다():
    w = _World()
    mat = w.option(1)
    memo, size = w.field(5, "text"), w.field(6, "text", section="grooming")
    wanted = training([mat], tension=2, goal="앉아", note="메모")
    values = (FieldValue(memo, text="짖음"), FieldValue(size, text="소형"))
    await w.put(record(training=wanted, field_values=values))
    view = await w.put(legacy(payment="card"), version=1)
    saved = w.records.rows[w.visit.id]
    assert (view.version, saved.payment_method) == (2, "card")
    assert (saved.training, saved.field_values) == (wanted, values)
    assert view.training.goal == "앉아" and sorted(v.field_id for v in view.field_values) == [memo, size]


async def test_training_이_null_이면_교육_부분을_지운다():
    w = _World()
    mat = w.option(1)
    await w.put(record(training=training([mat])))
    view = await w.put(record(), version=1)
    assert w.records.rows[w.visit.id].training is None and view.training is None


async def test_field_values_가_빈_목록이면_칸_값을_비운다():
    w = _World()
    memo = w.field(5, "text")
    await w.put(record(training=training(), field_values=[FieldValue(memo, text="짖음")]))
    await w.put(replace(record(field_values=()), keep_training=True), version=1)
    saved = w.records.rows[w.visit.id]
    assert saved.field_values == () and saved.training is not None


async def test_training_을_null_로_지우면_교육_칸의_값도_지워지고_미용_칸의_값은_남는다():
    w = _World()
    memo, size = w.field(5, "text"), w.field(6, "text", section="grooming")
    await w.put(record(training=training(), field_values=[FieldValue(memo, text="짖음"), FieldValue(size, text="소형")]))
    await w.put(replace(record(training=None), keep_field_values=True), version=1)
    saved = w.records.rows[w.visit.id]
    assert saved.training is None and saved.field_values == (FieldValue(size, text="소형"),)


async def test_그대로_두는_교육_부분은_지운_항목과_끝낸_프로그램을_가리켜도_막히지_않는다():
    w = _World()
    gone = w.option(1, removed=True)
    dead_field = w.field(5, "text", removed=True)
    ended = w.programs.seed(pet_id=101, ended_on=date(2026, 11, 30))
    others = w.programs.seed(pet_id=202)   # 지금은 다른 아이의 프로그램
    kept = training([gone], program_id=ended.id, goal="앉아")
    w.existing(training=kept, field_values=(FieldValue(dead_field, text="짖음"),), version=2)
    view = await w.put(legacy(payment="cash"), version=2)
    assert view.version == 3 and w.records.rows[w.visit.id].training == kept
    w.existing(training=training(program_id=others.id), version=3)
    assert (await w.put(legacy(), version=3)).version == 4
    assert "lock_program" not in [e[0] for e in w.journal]   # 둔 값은 다시 검사하지 않는다


async def test_기록이_없던_방문에_키_없이_저장하면_교육_부분이_없다():
    w = _World()
    view = await w.put(legacy())
    saved = w.records.rows[w.visit.id]
    assert (saved.training, saved.field_values, view.training) == (None, (), None)


async def test_교육_부분을_두고_교육_칸의_값만_보내면_받는다():
    w = _World()
    memo = w.field(5, "text")
    await w.put(record(training=training(goal="앉아")))
    await w.put(replace(record(field_values=[FieldValue(memo, text="짖음")]), keep_training=True), version=1)
    saved = w.records.rows[w.visit.id]
    assert saved.training.goal == "앉아" and saved.field_values == (FieldValue(memo, text="짖음"),)


async def test_아이_없는_방문은_TRAINING_WITHOUT_PET():
    w = _World()
    w.visits.rows[w.visit.id] = replace(w.visit, pet_id=None)
    with pytest.raises(TrainingWithoutPetError):
        await w.put(record(training=training()))
    assert "save_record" not in [e[0] for e in w.journal]


async def test_다른_매장의_항목이면_TRAINING_REF_INVALID_이고_아무것도_바뀌지_않는다():
    w = _World()
    w.library.add(51)
    theirs = w.option(1, shop_id=2)
    mine = w.option(2)
    theirs_situation = w.option(4, SITUATION, shop_id=2)
    theirs_field = w.field(5, shop_id=2)
    for wanted in (training([theirs]), training([mine, 999]), training(reactions=[Reaction(theirs_situation, 1)])):
        with pytest.raises(TrainingRefError):
            await w.put(record(media=[at(51)], training=wanted))
    with pytest.raises(TrainingRefError):
        await w.put(record(media=[at(51)], training=training([mine]), field_values=[FieldValue(theirs_field, text="a")]))
    assert not {"claim", "release", "save_record"} & {e[0] for e in w.journal}
    assert w.records.rows == {} and w.events.changed == []


async def test_상황_자리에_한_것_항목을_넣으면_TRAINING_REF_INVALID():
    w = _World()
    activity, situation = w.option(1, ACTIVITY), w.option(2, SITUATION)
    with pytest.raises(TrainingRefError):
        await w.put(record(training=training(reactions=[Reaction(activity, 1)])))
    with pytest.raises(TrainingRefError):
        await w.put(record(training=training([situation])))


async def test_끄거나_지운_항목과_칸을_쓴_기록을_그대로_다시_저장한다():
    w = _World()
    hidden, gone = w.option(1, hidden=True), w.option(2, removed=True)
    quiet = w.option(3, SITUATION, hidden=True)
    dead = w.option(4, SITUATION, removed=True)
    text_field, check_field = w.field(5, "text", removed=True), w.field(6, "check", removed=True)
    wanted = training([hidden, gone], [Reaction(quiet, 2), Reaction(dead, 0)], tension=0)
    values = [FieldValue(text_field, text="짖음"), FieldValue(check_field, checked=False)]
    first = await w.put(record(training=wanted, field_values=values))
    again = await w.put(record(training=wanted, field_values=values), version=1)
    assert again.version == 2
    assert w.records.rows[w.visit.id].training == wanted
    assert w.records.rows[w.visit.id].field_values == tuple(values)
    assert [a.label for a in again.training.activities] == [a.label for a in first.training.activities] == ["항목", "항목"]
    assert [(v.field_id, v.checked) for v in again.field_values] == [(text_field, None), (check_field, False)]


async def test_교육_부분이_있어도_버전은_하나다():
    w = _World()
    mat = w.option(1)
    assert (await w.put(record(training=training([mat], goal="앉아")))).version == 1
    assert (await w.put(record(training=training([mat], goal="엎드려")), version=1)).version == 2
    with pytest.raises(RecordVersionConflictError):
        await w.put(record(training=training([mat], goal="기다려")), version=1)
    assert w.records.rows[w.visit.id].training.goal == "엎드려"


async def test_교육만_적은_저장에_금액_권한이_필요하지_않다():
    w = _World()
    mat = w.option(1)
    no_sales = replace(ctx(role="staff"), permissions=frozenset({"record:write"}))
    view = await w.put(record(training=training([mat], tension=2)), context=no_sales)
    assert view.version == 1 and view.training.tension == 2


async def _unchanged_refusal(w, wanted, before):
    """거절된 저장은 가져가지도 놓지도 저장하지도 알리지도 않고 기록은 그대로다."""
    with pytest.raises(TrainingRefError):
        await w.put(wanted, version=before.version if before else None)
    kinds = [e[0] for e in w.journal]
    assert not {"claim", "release", "save_record"} & set(kinds)
    assert w.events.changed == [] and w.records.rows.get(w.visit.id) == before


async def test_이_아이의_진행_중_프로그램을_잇고_프로그램_행은_방문_행_뒤에_잠근다():
    w = _World()
    program = w.programs.seed(pet_id=101)
    view = await w.put(record(training=training(program_id=program.id)))
    assert view.training.program_id == program.id
    kinds = [e[0] for e in w.journal]
    assert kinds.index("lock_visits") < kinds.index("lock_program") < kinds.index("save_record")


async def test_프로그램을_안_이으면_프로그램_행을_잠그지_않는다():
    w = _World()
    await w.put(record(training=training()))
    assert "lock_program" not in [e[0] for e in w.journal]


async def test_다른_아이의_프로그램이면_TRAINING_REF_INVALID():
    w = _World()
    theirs = w.programs.seed(pet_id=202)
    await _unchanged_refusal(w, record(media=[at(51)], training=training(program_id=theirs.id)), None)
    other_shop = w.programs.seed(shop_id=2, pet_id=101)
    await _unchanged_refusal(w, record(training=training(program_id=other_shop.id)), None)


async def test_지운_프로그램을_가리키면_TRAINING_REF_INVALID_이고_기록은_그대로다():
    w = _World()
    program = w.programs.seed(pet_id=101)
    before = w.existing(training=training(program_id=program.id), version=3)
    await w.programs.delete(ctx(), program.id)   # 다른 기기가 지웠다 — 이 기록의 이음은 풀렸다
    stale = before.training                      # 앱은 예전 program_id 를 들고 있다
    w.journal.clear()
    before = w.records.rows[w.visit.id]
    assert before.training.program_id is None
    await _unchanged_refusal(w, record(training=stale), before)
    again = await w.put(record(training=training()), version=3)   # 다시 불러와 이음 없이 저장하면 된다
    assert again.training.program_id is None


async def test_끝낸_프로그램은_이미_이어진_기록에서만_받는다():
    w = _World()
    ended = w.programs.seed(pet_id=101, ended_on=date(2026, 11, 30))
    await _unchanged_refusal(w, record(training=training(program_id=ended.id)), None)   # 기록이 없을 때
    unlinked = w.existing(training=training(), version=1)
    await _unchanged_refusal(w, record(training=training(program_id=ended.id)), unlinked)   # 이어져 있지 않을 때
    linked = w.existing(training=training(program_id=ended.id, goal="앉아"), version=2)
    view = await w.put(record(training=training(program_id=ended.id, goal="엎드려")), version=linked.version)
    assert (view.version, view.training.program_id) == (3, ended.id)   # 이미 이어져 있으면 고칠 수 있다


async def test_다른_프로그램의_끝낸_것으로_옮기는_것도_거절한다():
    w = _World()
    open_one = w.programs.seed(pet_id=101)
    ended = w.programs.seed(pet_id=101, ended_on=date(2026, 11, 30))
    linked = w.existing(training=training(program_id=open_one.id), version=1)
    await _unchanged_refusal(w, record(training=training(program_id=ended.id)), linked)


async def test_저장한_응답에_프로그램_제목과_회차가_있다():
    w = _World()
    w.programs.seed(pet_id=202)                       # 다른 아이의 첫 프로그램 — 차례에 세지 않는다
    named = w.programs.seed(pet_id=101, name="입질 고치기")
    plain = w.programs.seed(pet_id=101)
    earlier = w.visits.seed(status="completed", starts_at=kst(9, 20, 14), started_at=kst(9, 20, 14))
    w.records.seed(VisitRecord(visit_id=earlier.id, weight_kg=None, care_note=None, internal_note=None,
                               payment_method=None, total_amount=None, items=(), media=(), version=1,
                               created_by_member_id=7, updated_by_member_id=7,
                               training=training(program_id=plain.id)))
    first = await w.put(record(training=training(program_id=named.id)))
    assert (first.training.program_title, first.training.session_no) == ("입질 고치기", 1)
    second = await w.put(record(training=training(program_id=plain.id)), version=first.version)
    assert (second.training.program_title, second.training.session_no) == ("교육 2", 2)
    unlinked = await w.put(record(training=training()), version=second.version)
    assert (unlinked.training.program_title, unlinked.training.session_no) == (None, None)


async def test_교육_칸은_교육_부분이_없으면_VALIDATION_ERROR():
    w = _World()
    memo = w.field(1, "text")
    with pytest.raises(VisitInputError):
        await w.put(record(field_values=[FieldValue(memo, text="짖음")]))
