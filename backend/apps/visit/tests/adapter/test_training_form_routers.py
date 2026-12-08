import pytest

from visit.adapter.inbound.api.v1.add_record_field_router import add_record_field_router
from visit.adapter.inbound.api.v1.add_training_option_router import add_training_option_router
from visit.adapter.inbound.api.v1.get_training_form_router import get_training_form_router
from visit.adapter.inbound.api.v1.remove_record_field_router import remove_record_field_router
from visit.adapter.inbound.api.v1.remove_training_option_router import remove_training_option_router
from visit.adapter.inbound.api.v1.update_record_field_router import update_record_field_router
from visit.adapter.inbound.api.v1.update_training_fields_router import update_training_fields_router
from visit.adapter.inbound.api.v1.update_training_option_router import update_training_option_router
from visit.app.dtos.get_training_form_dto import TrainingFormView, field_views
from visit.dependencies.add_record_field_provider import get_add_record_field_use_case
from visit.dependencies.add_training_option_provider import get_add_training_option_use_case
from visit.dependencies.get_training_form_provider import get_get_training_form_use_case
from visit.dependencies.remove_record_field_provider import get_remove_record_field_use_case
from visit.dependencies.remove_training_option_provider import get_remove_training_option_use_case
from visit.dependencies.update_record_field_provider import get_update_record_field_use_case
from visit.dependencies.update_training_fields_provider import get_update_training_fields_use_case
from visit.dependencies.update_training_option_provider import get_update_training_option_use_case
from visit.domain.entities.training import ACTIVITY, GROOMING, SITUATION, TRAINING, RecordField, TrainingOption
from visit.domain.errors import RecordFieldNotFoundError, TrainingOptionNotFoundError, VisitInputError
from visit.domain.services.training_form import LEVELS
from visit.tests.helpers.api import STAFF, Recorder, build_app, client, error_of

MAT = TrainingOption(1, ACTIVITY, "mat", "매트", 0, False, False)
BALL = TrainingOption(8, ACTIVITY, None, "공 던지기", 7, False, False)
REST = RecordField(4, TRAINING, "쉬는 시간", "number", "분", False, 0, False)
FORM = TrainingFormView(levels=LEVELS, fields=field_views([]), options={ACTIVITY: (MAT,), SITUATION: ()},
                        record_fields={GROOMING: (), TRAINING: (REST,)})
OPTION_JSON = {"id": 8, "code": None, "label": "공 던지기", "position": 7, "hidden": False}
FIELD_JSON = {"id": 4, "label": "쉬는 시간", "kind": "number", "unit": "분", "report_visible": False, "position": 0}
SETTING = {"code": "tension", "label": "FAS", "hidden": False, "report_visible": True}


async def test_양식은_멤버가_읽고_칸을_고정한다():
    stub = Recorder(FORM)
    async with client(build_app(get_training_form_router, get_get_training_form_use_case, stub, STAFF)) as c:
        response = await c.get("/v1/shops/3/training-form")
    body = response.json()
    assert response.status_code == 200
    assert set(body) == {"levels", "fields", "options", "record_fields"}
    assert set(body["levels"][0]) == {"value", "name", "text"} and len(body["levels"]) == 6
    assert set(body["fields"][0]) == {"code", "label", "default_label", "hidden", "hideable", "report_visible",
                                      "reportable"} and len(body["fields"]) == 9
    assert set(body["options"]) == {"activity", "situation"}
    assert body["options"]["activity"] == [{"id": 1, "code": "mat", "label": "매트", "position": 0, "hidden": False}]
    assert set(body["record_fields"]) == {"grooming", "training"}
    assert body["record_fields"]["training"] == [FIELD_JSON]
    assert stub.calls[0].ctx.shop_id == 3


async def test_기본_칸_설정은_사장이_고치고_아홉_개까지다():
    stub = Recorder(field_views([]))
    app = build_app(update_training_fields_router, get_update_training_fields_use_case, stub)
    async with client(app) as c:
        ok = await c.put("/v1/shops/3/training-form/fields", json={"fields": [SETTING]})
        too_many = await c.put("/v1/shops/3/training-form/fields", json={"fields": [SETTING] * 10})
        bad = [{**SETTING, "label": ""}, {**SETTING, "label": "가" * 31}, {**SETTING, "label": "긴\x00장"},
               {**SETTING, "hidden": "yes"}, {k: v for k, v in SETTING.items() if k != "report_visible"}]
        results = [await c.put("/v1/shops/3/training-form/fields", json={"fields": [item]}) for item in bad]
    assert (ok.status_code, len(ok.json()["fields"])) == (200, 9)
    assert [s.code for s in stub.calls[0].settings] == ["tension"] and stub.calls[0].settings[0].label == "FAS"
    assert error_of(too_many) == (422, "VALIDATION_ERROR")
    assert [error_of(r) for r in results] == [(422, "VALIDATION_ERROR")] * len(bad)
    assert len(stub.calls) == 1


async def test_항목_더하기는_직원도_된다():
    stub = Recorder(BALL)
    async with client(build_app(add_training_option_router, get_add_training_option_use_case, stub, STAFF)) as c:
        response = await c.post("/v1/shops/3/training-options", json={"list": "activity", "label": " 공 던지기 "})
    assert (response.status_code, response.json()) == (201, OPTION_JSON)
    assert (stub.calls[0].list, stub.calls[0].label) == ("activity", "공 던지기")


async def test_항목_끄기와_칸_만들기는_직원이_못_한다():
    option = {"label": "공", "position": 1, "hidden": True}
    field = {"section": "training", "kind": "text", "label": "칸", "unit": None}
    attempts = [
        (update_training_option_router, get_update_training_option_use_case, "put", "/training-options/8", option),
        (remove_training_option_router, get_remove_training_option_use_case, "delete", "/training-options/8", None),
        (add_record_field_router, get_add_record_field_use_case, "post", "/record-fields", field),
        (update_record_field_router, get_update_record_field_use_case, "put", "/record-fields/4",
         {"label": "칸", "unit": None, "report_visible": False, "position": 0}),
        (remove_record_field_router, get_remove_record_field_use_case, "delete", "/record-fields/4", None),
        (update_training_fields_router, get_update_training_fields_use_case, "put", "/training-form/fields",
         {"fields": []}),
    ]
    for router, provider, method, path, body in attempts:
        stub = Recorder()
        async with client(build_app(router, provider, stub, STAFF)) as c:
            response = await c.request(method, f"/v1/shops/3{path}", json=body)
        assert error_of(response) == (403, "PERMISSION_DENIED"), path
        assert stub.calls == []


async def test_항목을_고치고_지운다():
    stub = Recorder(BALL)
    async with client(build_app(update_training_option_router, get_update_training_option_use_case, stub)) as c:
        response = await c.put("/v1/shops/3/training-options/8",
                               json={"label": "공 던지기", "position": 999, "hidden": True})
        too_far = await c.put("/v1/shops/3/training-options/8", json={"label": "공", "position": 1000, "hidden": True})
    assert (response.status_code, response.json()) == (200, OPTION_JSON)
    assert (stub.calls[0].option_id, stub.calls[0].position, stub.calls[0].hidden) == (8, 999, True)
    assert error_of(too_far) == (422, "VALIDATION_ERROR")
    gone = Recorder()
    async with client(build_app(remove_training_option_router, get_remove_training_option_use_case, gone)) as c:
        deleted = await c.delete("/v1/shops/3/training-options/8")
    assert (deleted.status_code, deleted.content, gone.calls[0].option_id) == (204, b"", 8)


async def test_없는_항목과_칸은_404_기본_항목_삭제는_422다():
    missing = Recorder(error=TrainingOptionNotFoundError("없음"))
    async with client(build_app(remove_training_option_router, get_remove_training_option_use_case, missing)) as c:
        assert error_of(await c.delete("/v1/shops/3/training-options/9")) == (404, "TRAINING_OPTION_NOT_FOUND")
        assert error_of(await c.delete("/v1/shops/3/training-options/9223372036854775808")) == (
            422, "VALIDATION_ERROR")
    default = Recorder(error=VisitInputError("기본 항목은 지울 수 없고 끌 수 있습니다."))
    async with client(build_app(remove_training_option_router, get_remove_training_option_use_case, default)) as c:
        assert error_of(await c.delete("/v1/shops/3/training-options/1")) == (422, "VALIDATION_ERROR")
    gone = Recorder(error=RecordFieldNotFoundError("없음"))
    async with client(build_app(remove_record_field_router, get_remove_record_field_use_case, gone)) as c:
        assert error_of(await c.delete("/v1/shops/3/record-fields/9")) == (404, "RECORD_FIELD_NOT_FOUND")


async def test_칸을_만들고_고치고_지운다():
    stub = Recorder(REST)
    async with client(build_app(add_record_field_router, get_add_record_field_use_case, stub)) as c:
        created = await c.post("/v1/shops/3/record-fields",
                               json={"section": "training", "kind": "number", "label": "쉬는 시간", "unit": "분"})
    assert (created.status_code, created.json()) == (201, FIELD_JSON)
    assert (stub.calls[0].section, stub.calls[0].unit, stub.calls[0].report_visible) == ("training", "분", False)
    edit = Recorder(REST)
    body = {"label": "휴식", "unit": None, "report_visible": True, "position": 2}
    async with client(build_app(update_record_field_router, get_update_record_field_use_case, edit)) as c:
        changed = await c.put("/v1/shops/3/record-fields/4", json=body)
    assert changed.status_code == 200
    assert (edit.calls[0].field_id, edit.calls[0].label, edit.calls[0].position) == (4, "휴식", 2)
    gone = Recorder()
    async with client(build_app(remove_record_field_router, get_remove_record_field_use_case, gone)) as c:
        assert (await c.delete("/v1/shops/3/record-fields/4")).status_code == 204


@pytest.mark.parametrize("bad", [
    {"section": "bath", "kind": "text", "label": "칸", "unit": None},
    {"section": "training", "kind": "photo", "label": "칸", "unit": None},
    {"section": "training", "kind": "text", "label": " ", "unit": None},
    {"section": "training", "kind": "text", "label": "가" * 31, "unit": None},
    {"section": "training", "kind": "number", "label": "칸", "unit": "가" * 11},
    {"section": "training", "kind": "text", "label": "칸", "unit": None, "report_visible": "yes"},
], ids=str)
async def test_칸의_부분_종류_이름_단위가_틀리면_422(bad):
    stub = Recorder(REST)
    async with client(build_app(add_record_field_router, get_add_record_field_use_case, stub)) as c:
        assert error_of(await c.post("/v1/shops/3/record-fields", json=bad)) == (422, "VALIDATION_ERROR")
    assert stub.calls == []


async def test_제어_문자가_든_이름은_422():
    option = Recorder(BALL)
    async with client(build_app(add_training_option_router, get_add_training_option_use_case, option)) as c:
        assert error_of(await c.post("/v1/shops/3/training-options",
                                     json={"list": "activity", "label": "공\x00"})) == (422, "VALIDATION_ERROR")
        assert error_of(await c.post("/v1/shops/3/training-options",
                                     json={"list": "etc", "label": "공"})) == (422, "VALIDATION_ERROR")
    field = Recorder(REST)
    async with client(build_app(add_record_field_router, get_add_record_field_use_case, field)) as c:
        for body in ({"section": "training", "kind": "text", "label": "칸\x07", "unit": None},
                     {"section": "training", "kind": "number", "label": "칸", "unit": "분\x00"}):
            assert error_of(await c.post("/v1/shops/3/record-fields", json=body)) == (422, "VALIDATION_ERROR")
    assert option.calls == [] and field.calls == []
