from dataclasses import replace
from decimal import Decimal

from visit.adapter.inbound.api.v1.put_visit_record_router import put_visit_record_router
from visit.app.dtos.record_view_dto import (
    FieldValueView,
    OptionView,
    ReactionView,
    RecordItemView,
    RecordMediaView,
    RecordView,
    TrainingView,
)
from visit.dependencies.put_visit_record_provider import get_put_visit_record_use_case
from visit.domain.errors import (
    RecordItemDuplicateError,
    RecordSalesForbiddenError,
    RecordVersionConflictError,
    TrainingRefError,
    TrainingWithoutPetError,
    VisitNoRecordYetError,
)
from visit.tests.helpers.api import READ_ONLY, STAFF, Recorder, build_app, client, error_of

VIEW = RecordView(
    visit_id=4, weight_kg=Decimal("3.4"), care_note="케어", internal_note=None, payment_method="card",
    total_amount=28_000, items=[RecordItemView(menu_id=1, name="목욕", amount=28_000)],
    media=[RecordMediaView(media_id=51, kind="photo", phase="after", sort_order=0, original_url="o", display_url="d",
                           thumb_url="t", width=3000, height=2000, duration_seconds=None)],
    version=2,
)
BODY = {"version": 1, "weight_kg": 3.4, "care_note": " 케어 ", "payment_method": "card", "total_amount": 28000,
        "items": [{"menu_id": 1, "amount": 28000}], "media": [{"media_id": 51, "phase": "after", "sort_order": 0}]}


async def test_직원은_기록을_쓰고_기록_전체를_받는다():
    stub = Recorder(VIEW)
    async with client(build_app(put_visit_record_router, get_put_visit_record_use_case, stub, STAFF)) as c:
        response = await c.put("/v1/shops/3/visits/4/record", json=BODY)
    assert (response.status_code, response.json()["version"], response.json()["weight_kg"]) == (200, 2, 3.4)
    call = stub.calls[0]
    assert (call.visit_id, call.version, call.record.weight_kg, call.record.care_note) == (4, 1, Decimal("3.4"), "케어")
    assert (call.record.items[0].amount, call.record.media[0].phase) == (28000, "after")


async def test_빈_몸통은_모든_칸을_비운_첫_기록이다():
    stub = Recorder(VIEW)
    async with client(build_app(put_visit_record_router, get_put_visit_record_use_case, stub)) as c:
        await c.put("/v1/shops/3/visits/4/record", json={})
    wanted = stub.calls[0].record
    assert (stub.calls[0].version, wanted.items, wanted.media, wanted.has_money) == (None, (), (), False)


async def test_기록_권한이_없으면_403():
    async with client(build_app(put_visit_record_router, get_put_visit_record_use_case, Recorder(VIEW), READ_ONLY)) as c:
        assert error_of(await c.put("/v1/shops/3/visits/4/record", json=BODY)) == (403, "PERMISSION_DENIED")


async def test_입력_경계를_넘으면_422_다():
    placement = {"media_id": 51, "phase": "after", "sort_order": 0}
    bad_bodies = [
        {"weight_kg": 0}, {"weight_kg": 1000}, {"weight_kg": 3.25}, {"total_amount": -1},
        {"total_amount": 100_000_001}, {"items": [{"menu_id": 1, "amount": 100_000_001}]},
        {"payment_method": "point"}, {"care_note": "가" * 1001}, {"internal_note": "a\x00b"},
        {"media": [placement, placement]},
        {"media": [placement, {**placement, "media_id": 52}]},              # 같은 자리
        {"media": [{**placement, "sort_order": 100}]}, {"media": [{**placement, "phase": "during"}]},
        {"media": [{**placement, "media_id": 60 + i, "sort_order": i} for i in range(34)]},
        {"version": 0}, {"version": "1"},
    ]
    async with client(build_app(put_visit_record_router, get_put_visit_record_use_case, Recorder(VIEW))) as c:
        for body in bad_bodies:
            assert error_of(await c.put("/v1/shops/3/visits/4/record", json=body)) == (422, "VALIDATION_ERROR"), body


async def test_도메인_거절은_코드로_나간다():
    cases = [(VisitNoRecordYetError("아직"), (409, "VISIT_NO_RECORD_YET")),
             (RecordVersionConflictError("버전"), (409, "RECORD_VERSION_CONFLICT")),
             (RecordItemDuplicateError("중복"), (422, "RECORD_ITEM_DUPLICATE")),
             (RecordSalesForbiddenError("돈"), (403, "PERMISSION_DENIED"))]
    for error, expected in cases:
        async with client(build_app(put_visit_record_router, get_put_visit_record_use_case, Recorder(error=error))) as c:
            assert error_of(await c.put("/v1/shops/3/visits/4/record", json=BODY)) == expected


# ── ⑰ 교육 부분과 매장 칸의 값

async def test_training_과_field_values_를_명령으로_옮긴다():
    stub = Recorder(VIEW)
    body = {"training": {"goal": " 앉아 ", "note": "첫 줄\n둘째 줄", "next_plan": "다음", "homework": "집에서",
                         "activity_ids": [3, 4], "reactions": [{"option_id": 9, "level": 0}],
                         "tension": 0, "stopped": True},
            "field_values": [{"field_id": 5, "text": " 짖음 "}, {"field_id": 6, "number": 7.5},
                             {"field_id": 7, "checked": False}, {"field_id": 8, "text": "   "}]}
    async with client(build_app(put_visit_record_router, get_put_visit_record_use_case, stub)) as c:
        response = await c.put("/v1/shops/3/visits/4/record", json=body)
    assert response.status_code == 200
    wanted = stub.calls[0].record
    t = wanted.training
    assert (t.program_id, t.goal, t.note, t.activity_ids, t.tension, t.stopped) == (
        None, "앉아", "첫 줄\n둘째 줄", (3, 4), 0, True)
    assert [(r.option_id, r.level) for r in t.reactions] == [(9, 0)]
    assert [(v.field_id, v.text, v.number, v.checked) for v in wanted.field_values] == [
        (5, "짖음", None, None), (6, None, Decimal("7.5"), None), (7, None, None, False), (8, None, None, None)]


async def test_긴장_6_한_것_21개_NaN_수는_422():
    option = {"option_id": 1, "level": 1}
    bad = [
        {"training": {"tension": 6}}, {"training": {"tension": -1}}, {"training": {"tension": 2.5}},
        {"training": {"tension": "3"}}, {"training": {"reactions": [{"option_id": 1, "level": 6}]}},
        {"training": {"activity_ids": list(range(1, 22))}},
        {"training": {"reactions": [{**option, "option_id": i} for i in range(1, 22)]}},
        {"training": {"stopped": "true"}}, {"training": {"goal": "가" * 301}}, {"training": {"goal": "a\nb"}},
        {"training": {"next_plan": "a\nb"}}, {"training": {"note": "가" * 1001}},
        {"training": {"next_plan": "가" * 301}}, {"training": {"homework": "가" * 501}},
        {"training": {"note": "a\x00b"}}, {"training": {"program_id": 0}},
        {"field_values": [{"field_id": 1, "number": "NaN"}]}, {"field_values": [{"field_id": 1, "number": "Infinity"}]},
        {"field_values": [{"field_id": 1, "number": -1}]}, {"field_values": [{"field_id": 1, "number": 100000}]},
        {"field_values": [{"field_id": 1, "number": 1.25}]}, {"field_values": [{"field_id": 1, "text": "가" * 201}]},
        {"field_values": [{"field_id": 1, "checked": "yes"}]},
        {"field_values": [{"field_id": 1, "text": "a"}, {"field_id": 1, "text": "b"}]},
        {"field_values": [{"field_id": i, "text": "a"} for i in range(1, 42)]},
    ]
    async with client(build_app(put_visit_record_router, get_put_visit_record_use_case, Recorder(VIEW))) as c:
        for body in bad:
            assert error_of(await c.put("/v1/shops/3/visits/4/record", json=body)) == (422, "VALIDATION_ERROR"), body


async def test_training_키가_없으면_keep_이고_null_이면_지우기다():
    stub = Recorder(VIEW)
    async with client(build_app(put_visit_record_router, get_put_visit_record_use_case, stub)) as c:
        response = await c.put("/v1/shops/3/visits/4/record", json=BODY)   # 이 키를 모르는 예전 앱의 본문
        explicit = await c.put("/v1/shops/3/visits/4/record", json={**BODY, "training": None})
        opened = await c.put("/v1/shops/3/visits/4/record", json={**BODY, "training": {}})
    assert response.status_code == explicit.status_code == opened.status_code == 200
    missing, cleared, empty = (c_.record for c_ in stub.calls)
    assert (missing.keep_training, missing.training) == (True, None)
    assert (cleared.keep_training, cleared.training) == (False, None)
    assert empty.keep_training is False and empty.training is not None
    body = response.json()
    assert (body["training"], body["field_values"]) == (None, [])


async def test_field_values_키가_없으면_keep_이다():
    stub = Recorder(VIEW)
    async with client(build_app(put_visit_record_router, get_put_visit_record_use_case, stub)) as c:
        await c.put("/v1/shops/3/visits/4/record", json=BODY)
        await c.put("/v1/shops/3/visits/4/record", json={**BODY, "field_values": []})
        await c.put("/v1/shops/3/visits/4/record", json={**BODY, "field_values": [{"field_id": 5, "text": "짖음"}]})
    missing, cleared, given = (c_.record for c_ in stub.calls)
    assert (missing.keep_field_values, missing.field_values) == (True, ())
    assert (cleared.keep_field_values, cleared.field_values) == (False, ())
    assert given.keep_field_values is False and [v.field_id for v in given.field_values] == [5]


async def test_교육_글_칸의_빈_글은_None_으로_옮긴다():
    stub = Recorder(VIEW)
    body = {"training": {"goal": "   ", "note": "", "next_plan": " ", "homework": "\n"}}
    async with client(build_app(put_visit_record_router, get_put_visit_record_use_case, stub)) as c:
        assert (await c.put("/v1/shops/3/visits/4/record", json=body)).status_code == 200
    t = stub.calls[0].record.training
    assert (t.goal, t.note, t.next_plan, t.homework) == (None, None, None, None)


async def test_교육_오류는_코드로_나간다():
    for error, expected in [(TrainingWithoutPetError("펫"), (422, "TRAINING_WITHOUT_PET")),
                            (TrainingRefError("참조"), (422, "TRAINING_REF_INVALID"))]:
        async with client(build_app(put_visit_record_router, get_put_visit_record_use_case,
                                    Recorder(error=error))) as c:
            assert error_of(await c.put("/v1/shops/3/visits/4/record", json=BODY)) == expected


async def test_응답에_교육_부분이_실린다():
    view = replace(VIEW, training=TrainingView(
        program_id=None, program_title=None, session_no=None, goal="앉아", activities=[OptionView(3, "매트")],
        reactions=[ReactionView(9, "차 소리", 0)], tension=0, stopped=False, note="메모", next_plan=None,
        homework=None), field_values=[FieldValueView(5, "training", "쉬는 시간", "number", "분", None, Decimal("7.5"),
                                                      None)])
    async with client(build_app(put_visit_record_router, get_put_visit_record_use_case, Recorder(view))) as c:
        body = (await c.put("/v1/shops/3/visits/4/record", json={})).json()
    assert body["training"] == {
        "program_id": None, "program_title": None, "session_no": None, "goal": "앉아",
        "activities": [{"id": 3, "label": "매트"}], "reactions": [{"option_id": 9, "label": "차 소리", "level": 0}],
        "tension": 0, "stopped": False, "note": "메모", "next_plan": None, "homework": None}
    assert body["field_values"] == [{"field_id": 5, "section": "training", "label": "쉬는 시간", "kind": "number",
                                     "unit": "분", "text": None, "number": 7.5, "checked": None}]
