"""⑰ 프로그램을 실제 배선으로 — 만들고 회차 둘을 적고 처음과 지금을 읽는다."""
from datetime import datetime, timedelta
from zoneinfo import ZoneInfo

import pytest
from sqlalchemy import text

from tests.integration.support import accept_invite, bearer, error_of, make_operator, shop_with_owner

pytestmark = pytest.mark.integration

SEOUL = ZoneInfo("Asia/Seoul")
CUSTOMER = {"name": "김민지", "phone": "010-1234-5678", "marketing_consent": True}
PET = {"name": "콩이", "species": "dog", "breed": "말티즈", "sex": "female", "neutered": True, "birth_year": 2021,
       "weight_kg": 3.2, "no_known_conditions": True}


def _at(days: int, hour: int) -> str:
    day = datetime.now(SEOUL).date() + timedelta(days=days)
    return datetime(day.year, day.month, day.day, hour, tzinfo=SEOUL).isoformat()


async def _shop(wired, name="Hiss Haus", owner="사장님", operator=None):
    operator = operator or await make_operator(wired)
    shop_id, login = await shop_with_owner(wired, operator, name, owner)
    return shop_id, bearer(login["access_token"]), operator


async def _family(wired, shop_id, headers):
    response = await wired.api.post(f"/v1/shops/{shop_id}/customers", json={"customer": CUSTOMER, "pet": PET},
                                    headers=headers)
    assert response.status_code == 201, response.text
    return response.json()["customer"]["customer_id"], response.json()["pets"][0]["pet_id"]


async def _started_visit(wired, shop_id, headers, customer_id, pet_id, days):
    booked = await wired.api.post(f"/v1/shops/{shop_id}/visits", headers=headers,
                                  json={"customer_id": customer_id, "pet_ids": [pet_id], "starts_at": _at(days, 11)})
    assert booked.status_code == 201, booked.text
    visit_id = booked.json()["visits"][0]["visit_id"]
    started = await wired.api.post(f"/v1/shops/{shop_id}/visits/transitions", headers=headers,
                                   json={"visit_ids": [visit_id], "action": "start"})
    assert started.status_code == 200, started.text
    return visit_id


async def _write_record(wired, shop_id, headers, visit_id, training, version=None):
    body = {"training": training, **({"version": version} if version else {})}
    return await wired.api.put(f"/v1/shops/{shop_id}/visits/{visit_id}/record", json=body, headers=headers)


async def test_프로그램을_만들고_회차_둘을_적고_처음과_지금을_읽는다(wired, media_storage):
    shop_id, o, operator = await _shop(wired)
    customer_id, pet_id = await _family(wired, shop_id, o)
    form = (await wired.api.get(f"/v1/shops/{shop_id}/training-form", headers=o)).json()
    bath, towel = [s["id"] for s in form["options"]["situation"][:2]]
    first_visit = await _started_visit(wired, shop_id, o, customer_id, pet_id, days=-3)
    second_visit = await _started_visit(wired, shop_id, o, customer_id, pet_id, days=-1)
    saved = await _write_record(wired, shop_id, o, first_visit,
                                {"reactions": [{"option_id": bath, "level": 4}], "next_plan": "수건 대 보기"})
    assert saved.status_code == 200, saved.text
    assert (saved.json()["training"]["program_title"], saved.json()["training"]["session_no"]) == (None, None)

    base = f"/v1/shops/{shop_id}"
    created = await wired.api.post(f"{base}/pets/{pet_id}/training-programs", headers=o, json={
        "name": None, "goal": "목욕 편하게", "baseline": [{"option_id": bath, "level": 5}, {"option_id": towel, "level": 0}]})
    assert created.status_code == 201, created.text
    program = created.json()
    assert (program["title"], program["version"], program["active"]) == ("교육 1", 1, True)
    assert [s["visit_id"] for s in program["sessions"]] == [first_visit]   # 지난 교육 기록을 이었다
    assert (await wired.api.get(f"{base}/pets/{pet_id}/training-programs", headers=o)).json()["unlinked_count"] == 0

    draft = (await wired.api.get(f"{base}/visits/{second_visit}/training-draft", headers=o)).json()
    assert (draft["program_id"], draft["goal"], draft["activity_ids"], draft["situation_ids"]) == (
        program["id"], "수건 대 보기", [], [bath])
    assert [(p["id"], p["title"], p["next_session_no"]) for p in draft["programs"]] == [(program["id"], "교육 1", 2)]

    second = await _write_record(wired, shop_id, o, second_visit, {
        "program_id": program["id"], "reactions": [{"option_id": bath, "level": 3}], "tension": 0})
    assert second.status_code == 200, second.text
    assert (second.json()["training"]["program_title"], second.json()["training"]["session_no"]) == ("교육 1", 2)

    detail = (await wired.api.get(f"{base}/training-programs/{program['id']}", headers=o)).json()
    assert [(p["label"], p["first"], p["now"]) for p in detail["progress"]] == [("목욕", 5, 3), ("수건", 0, None)]
    assert [(s["visit_id"], s["session_no"], s["tension"]) for s in detail["sessions"]] == [
        (second_visit, 2, 0), (first_visit, 1, None)]

    ended = await wired.api.put(f"{base}/training-programs/{program['id']}", headers=o, json={
        "version": 1, "name": "목욕 적응", "goal": None, "background": None, "started_on": program["started_on"],
        "baseline": [], "ended": True, "end_note": "졸업"})
    assert (ended.status_code, ended.json()["active"], ended.json()["version"]) == (200, False, 2)
    stale = await wired.api.put(f"{base}/training-programs/{program['id']}", headers=o, json={
        "version": 1, "name": None, "goal": None, "background": None, "started_on": program["started_on"],
        "baseline": [], "ended": False, "end_note": None})
    assert error_of(stale) == (409, "PROGRAM_VERSION_CONFLICT")
    # 끝낸 프로그램은 새로 잇지 못하지만 이미 이어진 기록은 고칠 수 있다.
    again = await _write_record(wired, shop_id, o, second_visit, {
        "program_id": program["id"], "tension": 1}, version=second.json()["version"])
    assert again.status_code == 200, again.text

    staff = await wired.login("직원")
    code = (await wired.api.post(f"{base}/invites", headers=o)).json()["code"]
    assert (await accept_invite(wired, staff, code)).status_code == 200
    s = bearer(staff["access_token"])
    assert error_of(await wired.api.delete(f"{base}/training-programs/{program['id']}", headers=s)) == (
        403, "PERMISSION_DENIED")
    assert (await wired.api.delete(f"{base}/training-programs/{program['id']}", headers=o)).status_code == 204
    kept = (await wired.api.get(f"{base}/visits/{second_visit}", headers=o)).json()["record"]["training"]
    assert kept["program_id"] is None and kept["tension"] == 1   # 기록은 남고 이음만 풀렸다
    assert error_of(await wired.api.get(f"{base}/training-programs/{program['id']}", headers=o)) == (
        404, "PROGRAM_NOT_FOUND")


async def test_다른_매장의_아이와_프로그램은_404_다른_아이의_프로그램은_422(wired, media_storage):
    a_shop, a, operator = await _shop(wired, "A 매장", "A사장")
    b_shop, b, _ = await _shop(wired, "B 매장", "B사장", operator)
    a_customer, a_pet = await _family(wired, a_shop, a)
    b_customer, b_pet = await _family(wired, b_shop, b)
    theirs = await wired.api.post(f"/v1/shops/{b_shop}/pets/{b_pet}/training-programs", headers=b, json={})
    assert theirs.status_code == 201, theirs.text
    assert error_of(await wired.api.post(f"/v1/shops/{a_shop}/pets/{b_pet}/training-programs", headers=a, json={})
                    ) == (404, "PROGRAM_NOT_FOUND")
    assert error_of(await wired.api.get(f"/v1/shops/{a_shop}/pets/{b_pet}/training-programs", headers=a)) == (
        404, "PROGRAM_NOT_FOUND")
    assert error_of(await wired.api.get(f"/v1/shops/{a_shop}/training-programs/{theirs.json()['id']}", headers=a)
                    ) == (404, "PROGRAM_NOT_FOUND")
    visit = await _started_visit(wired, a_shop, a, a_customer, a_pet, days=-1)
    refused = await _write_record(wired, a_shop, a, visit, {"program_id": theirs.json()["id"]})
    assert error_of(refused) == (422, "TRAINING_REF_INVALID")


async def test_익명화한_고객의_아이에게는_프로그램을_만들_수_없다(wired, media_storage):
    shop_id, o, _ = await _shop(wired)
    customer_id, pet_id = await _family(wired, shop_id, o)
    assert (await wired.api.delete(f"/v1/shops/{shop_id}/customers/{customer_id}", headers=o)).status_code == 204
    refused = await wired.api.post(f"/v1/shops/{shop_id}/pets/{pet_id}/training-programs", headers=o,
                                   json={"name": "입질 고치기"})
    assert error_of(refused) == (404, "CUSTOMER_NOT_FOUND"), refused.text   # 가족 잠금이 거절한다
    async with wired.engine.connect() as conn:
        assert (await conn.execute(text("SELECT count(*) FROM training_programs WHERE pet_id = :p"),
                                   {"p": pet_id})).scalar() == 0


async def test_무지개다리_아이에게는_프로그램을_만들_수_없고_있던_프로그램은_끝낼_수_있다(wired, media_storage):
    shop_id, o, _ = await _shop(wired)
    _, pet_id = await _family(wired, shop_id, o)
    base = f"/v1/shops/{shop_id}"
    made = await wired.api.post(f"{base}/pets/{pet_id}/training-programs", headers=o, json={"name": "입질 고치기"})
    assert made.status_code == 201, made.text
    assert (await wired.api.post(f"{base}/pets/{pet_id}/passed-away", headers=o)).status_code == 200
    refused = await wired.api.post(f"{base}/pets/{pet_id}/training-programs", headers=o, json={"name": "하나 더"})
    assert error_of(refused) == (422, "PET_PASSED_AWAY"), refused.text
    async with wired.engine.connect() as conn:
        assert (await conn.execute(text("SELECT count(*) FROM training_programs WHERE pet_id = :p"),
                                   {"p": pet_id})).scalar() == 1
    program = made.json()
    ended = await wired.api.put(f"{base}/training-programs/{program['id']}", headers=o, json={
        "version": program["version"], "name": program["name"], "goal": program["goal"],
        "background": program["background"], "started_on": program["started_on"], "baseline": [], "ended": True})
    assert ended.status_code == 200, ended.text
    assert ended.json()["active"] is False



async def test_프로그램을_만들며_이은_기록의_버전이_올라_오래_연_화면의_저장은_409(wired, media_storage):
    """미룬 것 529 — 이음은 기록을 바꾼 것이다. 이음 전에 읽은 버전으로 저장하면 이음을 조용히 풀지 않고 409 다."""
    shop_id, o, _ = await _shop(wired)
    customer_id, pet_id = await _family(wired, shop_id, o)
    base = f"/v1/shops/{shop_id}"
    visit_id = await _started_visit(wired, shop_id, o, customer_id, pet_id, days=-2)
    written = await _write_record(wired, shop_id, o, visit_id, {"note": "처음 회차"})
    assert written.status_code == 200, written.text
    opened = written.json()["version"]   # 다른 기기의 기록 화면이 들고 있는 버전

    created = await wired.api.post(f"{base}/pets/{pet_id}/training-programs", headers=o, json={"name": None})
    assert created.status_code == 201, created.text
    program_id = created.json()["id"]
    assert [s["visit_id"] for s in created.json()["sessions"]] == [visit_id]

    stale = await _write_record(wired, shop_id, o, visit_id, {"program_id": None, "note": "고친 회차"},
                                version=opened)
    assert error_of(stale) == (409, "RECORD_VERSION_CONFLICT")
    fresh = (await wired.api.get(f"{base}/visits/{visit_id}", headers=o)).json()["record"]
    assert (fresh["version"], fresh["training"]["program_id"]) == (opened + 1, program_id)   # 이음은 남았다
    retried = await _write_record(wired, shop_id, o, visit_id, {"program_id": program_id, "note": "고친 회차"},
                                  version=fresh["version"])
    assert retried.status_code == 200, retried.text
    detail = (await wired.api.get(f"{base}/training-programs/{program_id}", headers=o)).json()
    assert [s["visit_id"] for s in detail["sessions"]] == [visit_id]
