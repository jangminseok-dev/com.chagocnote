"""⑰ 프로그램 경로 여섯 — 권한, 응답의 칸, 요청의 모양(설계 9절)."""
from datetime import date

from visit.adapter.inbound.api.v1.create_program_router import create_program_router
from visit.adapter.inbound.api.v1.delete_program_router import delete_program_router
from visit.adapter.inbound.api.v1.get_program_router import get_program_router
from visit.adapter.inbound.api.v1.get_training_draft_router import get_training_draft_router
from visit.adapter.inbound.api.v1.list_pet_programs_router import list_pet_programs_router
from visit.adapter.inbound.api.v1.update_program_router import update_program_router
from visit.app.dtos.program_view_dto import (
    ProgramListView,
    ProgramSummaryView,
    ProgramView,
    ProgressView,
    ReactionLevelView,
    SessionView,
)
from visit.app.dtos.get_training_draft_dto import DraftProgramView, TrainingDraftView
from visit.dependencies.create_program_provider import get_create_program_use_case
from visit.dependencies.delete_program_provider import get_delete_program_use_case
from visit.dependencies.get_program_provider import get_get_program_use_case
from visit.dependencies.get_training_draft_provider import get_get_training_draft_use_case
from visit.dependencies.list_pet_programs_provider import get_list_pet_programs_use_case
from visit.dependencies.update_program_provider import get_update_program_use_case
from visit.domain.errors import ProgramNotFoundError, ProgramVersionConflictError, TrainingRefError
from visit.tests.helpers.api import READ_ONLY, STAFF, Recorder, build_app, client, error_of

DETAIL = ProgramView(
    id=7, pet_id=101, title="입질 고치기", name="입질 고치기", goal="손 닿기", background="미용 중 물었다",
    started_on=date(2026, 11, 1), ended_on=None, end_note=None, active=True, version=2,
    baseline=(ReactionLevelView(8, "목욕", 5),), progress=(ProgressView(8, "목욕", 5, 3),),
    sessions=(SessionView(visit_id=21, session_no=2, date=date(2026, 12, 1), activities=("매트",), tension=3,
                          stopped=False, note_head="앞 80자"),),
)
DETAIL_KEYS = {"id", "pet_id", "title", "name", "goal", "background", "started_on", "ended_on", "end_note", "active",
               "version", "baseline", "progress", "sessions"}
WRITE = {"name": "입질", "goal": None, "background": None, "started_on": "2026-12-01",
         "baseline": [{"option_id": 8, "level": 0}]}


async def test_목록은_멤버가_읽고_칸을_고정한다():
    view = ProgramListView(programs=(ProgramSummaryView(7, "교육 1", True, date(2026, 11, 1), None, 2,
                                                         date(2026, 12, 1)),), unlinked_count=3)
    stub = Recorder(view)
    async with client(build_app(list_pet_programs_router, get_list_pet_programs_use_case, stub, READ_ONLY)) as c:
        response = await c.get("/v1/shops/3/pets/101/training-programs")
    assert response.status_code == 200
    assert response.json() == {
        "programs": [{"id": 7, "title": "교육 1", "active": True, "started_on": "2026-11-01", "ended_on": None,
                      "session_count": 2, "last_session_on": "2026-12-01"}],
        "unlinked_count": 3}
    assert (stub.calls[0].ctx.shop_id, stub.calls[0].pet_id) == (3, 101)


async def test_상세의_칸을_고정한다():
    stub = Recorder(DETAIL)
    async with client(build_app(get_program_router, get_get_program_use_case, stub, READ_ONLY)) as c:
        response = await c.get("/v1/shops/3/training-programs/7")
    body = response.json()
    assert response.status_code == 200 and set(body) == DETAIL_KEYS
    assert body["baseline"] == [{"option_id": 8, "label": "목욕", "level": 5}]
    assert body["progress"] == [{"option_id": 8, "label": "목욕", "first": 5, "now": 3}]
    assert body["sessions"] == [{"visit_id": 21, "session_no": 2, "date": "2026-12-01", "activities": ["매트"],
                                 "tension": 3, "stopped": False, "note_head": "앞 80자"}]
    assert stub.calls[0].program_id == 7


async def test_만들기는_record_write_가_있어야_하고_201_상세를_준다():
    stub = Recorder(DETAIL)
    async with client(build_app(create_program_router, get_create_program_use_case, stub, STAFF)) as c:
        response = await c.post("/v1/shops/3/pets/101/training-programs", json=WRITE)
        blank = await c.post("/v1/shops/3/pets/101/training-programs", json={})
    assert (response.status_code, set(response.json())) == (201, DETAIL_KEYS)
    command = stub.calls[0]
    assert (command.pet_id, command.name, command.attach_past, command.started_on) == (101, "입질", True, date(2026, 12, 1))
    assert [(r.option_id, r.level) for r in command.baseline] == [(8, 0)]
    assert blank.status_code == 201 and (stub.calls[1].name, stub.calls[1].started_on, stub.calls[1].baseline) == (
        None, None, ())   # 아무것도 안 보내도 된다 — 이름 없이 오늘부터
    async with client(build_app(create_program_router, get_create_program_use_case, stub, READ_ONLY)) as c:
        assert error_of(await c.post("/v1/shops/3/pets/101/training-programs", json=WRITE)) == (
            403, "PERMISSION_DENIED")


async def test_만들기와_고치기의_요청_모양을_막는다():
    stub = Recorder(DETAIL)
    twenty_one = [{"option_id": i, "level": 1} for i in range(1, 22)]
    bad = [{"name": "가" * 51}, {"goal": "가" * 501}, {"background": "가" * 2001}, {"baseline": twenty_one},
           {"baseline": [{"option_id": 8, "level": 6}]}, {"baseline": [{"option_id": 8, "level": "1"}]},
           {"baseline": [{"option_id": 8, "level": -1}]}, {"name": "긴\x00장"}, {"attach_past": "yes"},
           {"started_on": "어제"}]
    async with client(build_app(create_program_router, get_create_program_use_case, stub, STAFF)) as c:
        results = [await c.post("/v1/shops/3/pets/101/training-programs", json={**WRITE, **item}) for item in bad]
        edge = await c.post("/v1/shops/3/pets/101/training-programs",
                            json={**WRITE, "name": "가" * 50, "goal": "가" * 500, "background": "가" * 2000,
                                  "baseline": twenty_one[:20], "attach_past": False})
    assert [error_of(r) for r in results] == [(422, "VALIDATION_ERROR")] * len(bad)
    assert edge.status_code == 201 and stub.calls[0].attach_past is False and len(stub.calls) == 1


async def test_고치기는_버전과_ended_를_받는다():
    stub = Recorder(DETAIL)
    body = {**WRITE, "version": 2, "ended": True, "end_note": "졸업"}
    async with client(build_app(update_program_router, get_update_program_use_case, stub, STAFF)) as c:
        ok = await c.put("/v1/shops/3/training-programs/7", json=body)
        no_version = await c.put("/v1/shops/3/training-programs/7", json=WRITE)
        long_note = await c.put("/v1/shops/3/training-programs/7", json={**body, "end_note": "가" * 201})
        not_bool = await c.put("/v1/shops/3/training-programs/7", json={**body, "ended": "true"})
    assert (ok.status_code, set(ok.json())) == (200, DETAIL_KEYS)
    command = stub.calls[0]
    assert (command.program_id, command.version, command.ended, command.end_note) == (7, 2, True, "졸업")
    assert [error_of(r) for r in (no_version, long_note, not_bool)] == [(422, "VALIDATION_ERROR")] * 3
    assert len(stub.calls) == 1
    async with client(build_app(update_program_router, get_update_program_use_case, Recorder(), READ_ONLY)) as c:
        assert error_of(await c.put("/v1/shops/3/training-programs/7", json=body)) == (403, "PERMISSION_DENIED")


async def test_프로그램_지우기는_record_delete_가_있어야_한다():
    denied = Recorder()
    async with client(build_app(delete_program_router, get_delete_program_use_case, denied, STAFF)) as c:
        assert error_of(await c.delete("/v1/shops/3/training-programs/7")) == (403, "PERMISSION_DENIED")
    assert denied.calls == []
    stub = Recorder()
    async with client(build_app(delete_program_router, get_delete_program_use_case, stub)) as c:
        response = await c.delete("/v1/shops/3/training-programs/7")
    assert (response.status_code, response.content, stub.calls[0].program_id) == (204, b"", 7)


async def test_다른_매장의_아이면_404_버전이_다르면_409_다른_매장의_상황이면_422():
    missing = Recorder(error=ProgramNotFoundError("없음"))
    async with client(build_app(create_program_router, get_create_program_use_case, missing, STAFF)) as c:
        assert error_of(await c.post("/v1/shops/3/pets/202/training-programs", json=WRITE)) == (
            404, "PROGRAM_NOT_FOUND")
    async with client(build_app(list_pet_programs_router, get_list_pet_programs_use_case, missing)) as c:
        assert error_of(await c.get("/v1/shops/3/pets/202/training-programs")) == (404, "PROGRAM_NOT_FOUND")
        assert error_of(await c.get("/v1/shops/3/pets/9223372036854775808/training-programs")) == (
            422, "VALIDATION_ERROR")
    async with client(build_app(get_program_router, get_get_program_use_case, missing)) as c:
        assert error_of(await c.get("/v1/shops/3/training-programs/9")) == (404, "PROGRAM_NOT_FOUND")
    conflict = Recorder(error=ProgramVersionConflictError("먼저 바뀜"))
    async with client(build_app(update_program_router, get_update_program_use_case, conflict)) as c:
        assert error_of(await c.put("/v1/shops/3/training-programs/7", json={**WRITE, "version": 1, "ended": False})
                        ) == (409, "PROGRAM_VERSION_CONFLICT")
    refused = Recorder(error=TrainingRefError("남의 항목"))
    async with client(build_app(create_program_router, get_create_program_use_case, refused, STAFF)) as c:
        assert error_of(await c.post("/v1/shops/3/pets/101/training-programs", json=WRITE)) == (
            422, "TRAINING_REF_INVALID")


async def test_초안은_멤버가_읽고_칸을_고정한다():
    draft = TrainingDraftView(programs=(DraftProgramView(7, "교육 1", 3),), program_id=7, goal="손 닿기",
                              activity_ids=(1, 2), situation_ids=(8,))
    stub = Recorder(draft)
    async with client(build_app(get_training_draft_router, get_get_training_draft_use_case, stub, READ_ONLY)) as c:
        response = await c.get("/v1/shops/3/visits/21/training-draft")
    assert response.status_code == 200
    assert response.json() == {"programs": [{"id": 7, "title": "교육 1", "next_session_no": 3}], "program_id": 7,
                               "goal": "손 닿기", "activity_ids": [1, 2], "situation_ids": [8]}
    assert stub.calls[0].visit_id == 21
