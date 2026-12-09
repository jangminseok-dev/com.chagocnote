import base64
import json
from datetime import datetime, timedelta, timezone

import pytest
from sqlalchemy import text

from customer.adapter.outbound.pg.customer_pg_repository import CustomerPgRepository
from customer.adapter.outbound.pg.customer_search_pg_adapter import CustomerSearchPgAdapter
from customer.adapter.outbound.pg.pet_pg_repository import PetPgRepository
from customer.app.dtos.customer_search_dto import SearchRequest
from customer.domain.errors import CustomerInputError
from customer.domain.services.search_terms import parse_query
from customer.tests.helpers.profiles import ctx, customer_profile, pet_profile
from hub.app.dtos.resting import RestingFacts

pytestmark = pytest.mark.integration

A, B = ctx(shop_id=1), ctx(shop_id=2)


async def _family(session, name, phone, pets, shop=A):
    """가족 하나를 넣고 검색 줄을 만든다. 유스케이스가 하는 순서 그대로다."""
    customer = await CustomerPgRepository(session).create(shop, customer_profile(name=name, phone=phone))
    for pet_name in pets:
        await PetPgRepository(session).add(shop, customer.id, pet_profile(name=pet_name))
    await CustomerSearchPgAdapter(session).rebuild_search_entry(shop, customer.id)
    return customer.id


async def _find(session, q, shop=A, sort="recent", include_passed=False, cursor=None, limit=30):
    page = await CustomerSearchPgAdapter(session).search(
        shop, SearchRequest(words=parse_query(q), sort=sort, include_passed=include_passed,
                            cursor=cursor, limit=limit),
    )
    return page


async def _ids(session, q, **kwargs):
    return (await _find(session, q, **kwargs)).customer_ids


async def test_검색_줄은_원본에서_만든다(db_session):
    customer_id = await _family(db_session, "김민지", "01012345678", ["콩이", "두부"])
    row = (await db_session.execute(text(
        "SELECT shop_id, terms, phone_last4, sort_name FROM customer_search_entries WHERE customer_id = :id"
    ), {"id": customer_id})).one()
    assert tuple(row) == (1, "김민지 ㄱㅁㅈ 콩이 ㅋㅇ 두부 ㄷㅂ 01012345678", "5678", "김민지")


async def test_뒷자리가_같은_가족을_모두_찾는다(db_session):
    first = await _family(db_session, "김민지", "01012345678", ["콩이"])
    second = await _family(db_session, "박서준", "01098765678", ["보리"])
    await _family(db_session, "이하나", "01011112222", ["구름"])
    assert set(await _ids(db_session, "5678")) == {first, second}
    assert set(await _ids(db_session, "56")) == {first, second}   # 뒷자리를 앞에서부터 치는 중
    assert await _ids(db_session, "1234-5678") == [first]          # 다섯 자리 이상은 전체 번호 부분 일치


async def test_이름_초성_여러_낱말로_찾는다(db_session):
    kong = await _family(db_session, "김민지", "01012345678", ["콩이", "두부"])
    await _family(db_session, "박서준", "01098765678", ["콩떡"])
    assert await _ids(db_session, "두부") == [kong]
    assert await _ids(db_session, "ㄱㅁㅈ") == [kong]
    assert await _ids(db_session, "ㅋㅇ") == [kong]
    assert await _ids(db_session, "5678 콩이") == [kong]      # 모든 낱말이 걸려야 한다
    assert await _ids(db_session, "민지 ㄷㅂ") == [kong]
    assert await _ids(db_session, "5678 없는이름") == []


async def test_LIKE_특수_문자는_글자_그대로_찾는다(db_session):
    percent = await _family(db_session, "100%보호자", "01012345678", ["콩이"])
    await _family(db_session, "김민지", "01098765678", ["두부"])
    under = await _family(db_session, "a_b", "01011112222", ["보리"])
    assert await _ids(db_session, "%") == [percent]
    assert await _ids(db_session, "_") == [under]
    assert await _ids(db_session, "\\") == []


async def test_다른_매장의_가족은_찾지_않는다(db_session):
    await _family(db_session, "김민지", "01012345678", ["콩이"], shop=B)
    assert await _ids(db_session, "콩이") == []
    assert await _ids(db_session, "") == []


async def test_익명화하면_검색_줄이_지워진다(db_session):
    customer_id = await _family(db_session, "김민지", "01012345678", ["콩이"])
    await CustomerPgRepository(db_session).anonymize(A, customer_id)
    await CustomerSearchPgAdapter(db_session).rebuild_search_entry(A, customer_id)
    assert (await db_session.execute(text("SELECT count(*) FROM customer_search_entries"))).scalar_one() == 0


async def test_다른_매장_컨텍스트로는_검색_줄을_지우지도_만들지도_못한다(db_session):
    customer_id = await _family(db_session, "김민지", "01012345678", ["콩이"])
    await CustomerSearchPgAdapter(db_session).rebuild_search_entry(B, customer_id)
    assert await _ids(db_session, "콩이") == [customer_id]


async def test_반려동물이_모두_무지개다리인_가족은_기본에서_빠진다(db_session):
    customer_id = await _family(db_session, "김민지", "01012345678", ["콩이"])
    pet_id = (await PetPgRepository(db_session).list_for_customers(A, [customer_id]))[0].id
    await PetPgRepository(db_session).set_passed_away(A, pet_id, True)
    assert await _ids(db_session, "") == []
    assert await _ids(db_session, "", include_passed=True) == [customer_id]


async def test_반려동물_수는_검색과_무지개다리를_따른다(db_session):
    adapter = CustomerSearchPgAdapter(db_session)
    kong = await _family(db_session, "김민지", "01012345678", ["콩이", "두부"])
    await _family(db_session, "박서준", "01098765678", ["보리"])
    dubu = (await PetPgRepository(db_session).list_for_customers(A, [kong]))[1].id
    await PetPgRepository(db_session).set_passed_away(A, dubu, True)
    assert await adapter.count_pets(A, parse_query(""), include_passed=False) == 2
    assert await adapter.count_pets(A, parse_query(""), include_passed=True) == 3
    assert await adapter.count_pets(A, parse_query("5678 콩"), include_passed=False) == 1   # 콩이만 (두부는 무지개다리)
    assert await adapter.count_pets(B, parse_query(""), include_passed=True) == 0


async def test_가나다순과_최근순으로_커서를_따라_끝까지_읽는다(db_session):
    names = ["다현", "가은", "나래", "라희", "마루"]
    ids = {}
    for index, name in enumerate(names):
        ids[name] = await _family(db_session, name, f"0101234{index:04d}", ["콩이"])
        await db_session.execute(text(
            "UPDATE customer_search_entries SET last_activity_at = now() - make_interval(mins => :m) "
            "WHERE customer_id = :id"
        ), {"m": 10 - index, "id": ids[name]})

    async def read_all(sort):
        seen, cursor = [], None
        while True:
            page = await _find(db_session, "", sort=sort, cursor=cursor, limit=2)
            seen += page.customer_ids
            if page.next_cursor is None:
                return seen
            cursor = page.next_cursor

    assert await read_all("name") == [ids[n] for n in ["가은", "나래", "다현", "라희", "마루"]]
    assert await read_all("recent") == [ids[n] for n in reversed(names)]


async def test_같은_정렬_값이면_ID_로_이어서_빠지거나_겹치지_않는다(db_session):
    ids = [await _family(db_session, "같은이름", f"0101234{i:04d}", ["콩이"]) for i in range(3)]
    first = await _find(db_session, "", sort="name", limit=2)
    second = await _find(db_session, "", sort="name", cursor=first.next_cursor, limit=2)
    assert first.customer_ids + second.customer_ids == ids
    assert second.next_cursor is None


@pytest.mark.parametrize("cursor", ["", "not-base64!", "WzEsMiwzXQ", "eyJhIjoxfQ"])
async def test_엉터리_커서는_VALIDATION_ERROR_다(db_session, cursor):
    with pytest.raises(CustomerInputError):
        await _find(db_session, "", sort="name", cursor=cursor)


@pytest.mark.parametrize("sort", ["recent", "last_visit"])
async def test_범위를_벗어난_시각_커서는_VALIDATION_ERROR_다(db_session, sort):
    """조작한 커서로 9999년 시각대를 UTC 로 바꾸면 넘치는 값 — 500 이 아니라 422 여야 한다."""
    raw = json.dumps([sort, "9999-12-31T23:00:00-05:00", 1]).encode()
    cursor = base64.urlsafe_b64encode(raw).decode().rstrip("=")
    with pytest.raises(CustomerInputError):
        await _find(db_session, "", sort=sort, cursor=cursor)


async def test_다른_정렬의_커서는_VALIDATION_ERROR_다(db_session):
    for i in range(3):
        await _family(db_session, f"이름{i}", f"0101234{i:04d}", ["콩이"])
    recent = await _find(db_session, "", sort="recent", limit=1)
    with pytest.raises(CustomerInputError):
        await _find(db_session, "", sort="name", cursor=recent.next_cursor)


def _forged_cursor(key, customer_id) -> str:
    """정상 흐름으로는 만들 수 없는 값을 담은 커서 — 조작을 흉내 낸다."""
    raw = json.dumps(["name", key, customer_id]).encode()
    return base64.urlsafe_b64encode(raw).decode().rstrip("=")


@pytest.mark.parametrize("customer_id", [0, -1, 2**63])
async def test_customer_id가_bigint_범위를_벗어난_커서는_VALIDATION_ERROR_다(db_session, customer_id):
    with pytest.raises(CustomerInputError):
        await _find(db_session, "", sort="name", cursor=_forged_cursor("김민지", customer_id))


async def test_key에_NUL이_있는_커서는_VALIDATION_ERROR_다(db_session):
    with pytest.raises(CustomerInputError):
        await _find(db_session, "", sort="name", cursor=_forged_cursor("김민\x00지", 1))


async def _last_visit(session, customer_id):
    return (await session.execute(
        text("SELECT last_visit_at FROM customer_search_entries WHERE customer_id = :id"), {"id": customer_id}
    )).scalar_one()


async def test_마지막_방문_시각을_바꾸고_다시_만들어도_지킨다(db_session):
    """원본은 visits 라 검색 줄을 다시 만들 때(가족 수정) 이 칸은 건드리지 않는다."""
    customer_id = await _family(db_session, "김민지", "01012345678", ["콩이"])
    at = datetime(2026, 9, 23, 5, tzinfo=timezone.utc)
    search = CustomerSearchPgAdapter(db_session)
    await search.set_last_visit(A, customer_id, at)
    assert await _last_visit(db_session, customer_id) == at
    await search.rebuild_search_entry(A, customer_id)
    assert await _last_visit(db_session, customer_id) == at
    await search.set_last_visit(A, customer_id, None)
    assert await _last_visit(db_session, customer_id) is None


async def test_다른_매장_컨텍스트로는_마지막_방문_시각을_바꾸지_못한다(db_session):
    customer_id = await _family(db_session, "김민지", "01012345678", ["콩이"])
    await CustomerSearchPgAdapter(db_session).set_last_visit(
        B, customer_id, datetime(2026, 9, 23, tzinfo=timezone.utc))
    assert await _last_visit(db_session, customer_id) is None


async def test_최근_방문순은_마지막_방문_시각_내림차순이고_방문_없는_가족은_맨_뒤다(db_session):
    """쪽을 1가족씩 넘겨도 빠지거나 겹치지 않는다 — 같은 시각, 방문 없음(NULL) 경계 포함."""
    search = CustomerSearchPgAdapter(db_session)
    ids = [await _family(db_session, f"가족{i}", f"0101234{i:04d}", ["콩이"]) for i in range(6)]
    at = lambda day: datetime(2026, 9, day, 5, tzinfo=timezone.utc)   # noqa: E731
    for customer_id, day in zip(ids, (2, 20, 20, None, 9, None)):
        await search.set_last_visit(A, customer_id, at(day) if day else None)

    seen, cursor = [], None
    while True:
        page = await _find(db_session, "", sort="last_visit", cursor=cursor, limit=1)
        seen += page.customer_ids
        if page.next_cursor is None:
            break
        cursor = page.next_cursor
    assert seen == [ids[2], ids[1], ids[4], ids[0], ids[5], ids[3]]


async def test_최근_방문순의_커서를_다른_정렬에_쓰면_VALIDATION_ERROR_다(db_session):
    for i in range(3):
        await _family(db_session, f"이름{i}", f"0101234{i:04d}", ["콩이"])
    page = await _find(db_session, "", sort="last_visit", limit=1)
    with pytest.raises(CustomerInputError):
        await _find(db_session, "", sort="recent", cursor=page.next_cursor)


# --- 카톡 초안 후보 — 낱말 하나라도 걸리는 가족(match_any) ---


async def _any(session, q, shop=A, limit=20):
    return await CustomerSearchPgAdapter(session).match_any(shop, parse_query(q), limit=limit)


async def test_낱말_하나라도_걸리면_고객_ID_오름차순으로_찾는다(db_session):
    kong = await _family(db_session, "김민지", "01012345678", ["콩이"])
    dubu = await _family(db_session, "박서준", "01098765678", ["두부"])
    await _family(db_session, "이하나", "01011112222", ["구름"])
    assert await _any(db_session, "두부 콩이 없는이름") == [kong, dubu]
    assert await _any(db_session, "5678") == [kong, dubu]              # 뒷자리
    assert await _any(db_session, "01098765678") == [dubu]             # 전체 번호
    assert await _any(db_session, "두부 콩이", limit=1) == [kong]
    assert await _any(db_session, "") == []


async def test_match_any_는_다른_매장과_익명화한_가족을_찾지_않고_무지개다리만_남은_가족은_찾는다(db_session):
    await _family(db_session, "김민지", "01012345678", ["콩이"], shop=B)
    gone = await _family(db_session, "박서준", "01098765678", ["콩이"])
    await CustomerPgRepository(db_session).anonymize(A, gone)
    await CustomerSearchPgAdapter(db_session).rebuild_search_entry(A, gone)
    passed = await _family(db_session, "이하나", "01011112222", ["콩이"])
    pet_id = (await PetPgRepository(db_session).list_for_customers(A, [passed]))[0].id
    await PetPgRepository(db_session).set_passed_away(A, pet_id, True)
    assert await _any(db_session, "콩이") == [passed]


async def test_한_글자_낱말은_통단어로만_찾는다(db_session):
    bom = await _family(db_session, "김민지", "01012345678", ["봄"])
    bomi = await _family(db_session, "박서준", "01098765678", ["봄이"])
    assert await _any(db_session, "봄") == [bom]          # "봄이"·"봄" 둘 다가 아니라 통단어 "봄"만
    assert await _any(db_session, "봄이") == [bomi]


async def test_match_any_도_LIKE_특수_문자를_글자_그대로_찾는다(db_session):
    percent = await _family(db_session, "100%보호자", "01012345678", ["콩이"])
    await _family(db_session, "김민지", "01098765678", ["두부"])
    assert await _any(db_session, "%보") == [percent]   # "%" 는 글자 그대로(두 글자라 부분 일치)
    assert await _any(db_session, "\\") == []


# ---- 쉬는 아이(rest) ----

SINCE = datetime(2026, 3, 22, tzinfo=timezone.utc)


async def _pet_ids(session, customer_id):
    return [p.id for p in await PetPgRepository(session).list_for_customers(A, [customer_id])]


async def _set_created(session, pet_id, created_at):
    await session.execute(text("UPDATE pets SET created_at = :at WHERE id = :id"), {"at": created_at, "id": pet_id})


async def _resting_world(session):
    """가족 셋 — ㉮ 아이 둘 중 하나만 active ㉯ 아이 하나·active 아님·오래전 등록 ㉰ 아이 하나·active 아님·어제 등록."""
    old = SINCE - timedelta(days=100)
    a = await _family(session, "가가", "01011110001", ["콩이", "두부"])
    b = await _family(session, "나나", "01011110002", ["보리"])
    c = await _family(session, "다다", "01011110003", ["구름"])
    a_pets = await _pet_ids(session, a)
    for pet_id in [*a_pets, *await _pet_ids(session, b)]:
        await _set_created(session, pet_id, old)
    await _set_created(session, (await _pet_ids(session, c))[0], SINCE + timedelta(days=50))
    return a, b, c, a_pets


def _rest(active, since=SINCE):
    return RestingFacts(since=since, months=6, active_pet_ids=frozenset(active))


async def _find_rest(session, rest, **kwargs):
    page = await CustomerSearchPgAdapter(session).search(
        A, SearchRequest(words=parse_query(""), sort=kwargs.pop("sort", "recent"), include_passed=False,
                         cursor=kwargs.pop("cursor", None), limit=kwargs.pop("limit", 30), rest=rest),
    )
    return page


async def test_rest_가_있으면_쉬는_아이만_있는_가족이_빠지고_아이_수도_준다(db_session):
    a, b, c, a_pets = await _resting_world(db_session)
    rest = _rest([a_pets[0]])
    assert set((await _find_rest(db_session, rest)).customer_ids) == {a, c}
    adapter = CustomerSearchPgAdapter(db_session)
    assert await adapter.count_pets(A, parse_query(""), False, rest) == 2   # ㉮ 의 활동 아이와 ㉰


async def test_rest_가_없으면_셋_다와_네_마리다(db_session):
    a, b, c, _ = await _resting_world(db_session)
    assert set((await _find_rest(db_session, None)).customer_ids) == {a, b, c}
    assert await CustomerSearchPgAdapter(db_session).count_pets(A, parse_query(""), False, None) == 4
    assert await CustomerSearchPgAdapter(db_session).count_pets(A, parse_query(""), False) == 4


async def test_자동_전환이_꺼져_있으면_since_가_없어_거르지_않는다(db_session):
    a, b, c, _ = await _resting_world(db_session)
    off = RestingFacts(since=None, months=None, active_pet_ids=frozenset())
    assert set((await _find_rest(db_session, off)).customer_ids) == {a, b, c}
    assert await CustomerSearchPgAdapter(db_session).count_pets(A, parse_query(""), False, off) == 4


async def test_최근_방문한_아이가_하나도_없어도_갓_등록한_아이만_보이고_깨지지_않는다(db_session):
    a, b, c, _ = await _resting_world(db_session)
    rest = _rest([])
    assert (await _find_rest(db_session, rest)).customer_ids == [c]
    assert await CustomerSearchPgAdapter(db_session).count_pets(A, parse_query(""), False, rest) == 1


async def test_등록한_시각이_기준과_같으면_쉬는_아이가_아니다(db_session):
    a = await _family(db_session, "가가", "01011110001", ["콩이"])
    await _set_created(db_session, (await _pet_ids(db_session, a))[0], SINCE)
    assert (await _find_rest(db_session, _rest([]))).customer_ids == [a]
    await _set_created(db_session, (await _pet_ids(db_session, a))[0], SINCE - timedelta(microseconds=1))
    assert (await _find_rest(db_session, _rest([]))).customer_ids == []


async def test_다른_매장의_아이_ID_가_active_에_섞여도_이_매장의_가족은_나오지_않는다(db_session):
    a, b, c, a_pets = await _resting_world(db_session)
    other = await _family(db_session, "남의", "01022220001", ["남의콩"], shop=B)
    foreign = (await PetPgRepository(db_session).list_for_customers(B, [other]))[0].id
    ids = (await _find_rest(db_session, _rest([foreign]))).customer_ids
    assert ids == [c]    # 남의 아이 ID 는 이 매장의 쉬는 아이를 살리지 않는다
    assert other not in ids


async def test_정렬_셋과_커서가_rest_와_함께_돌아_빠지거나_겹치지_않는다(db_session):
    old = SINCE - timedelta(days=100)
    keep, drop = [], []
    for i in range(7):
        customer_id = await _family(db_session, f"고객{i}", f"0101111{i:04d}", ["콩이"])
        pet_id = (await _pet_ids(db_session, customer_id))[0]
        await _set_created(db_session, pet_id, old)
        (keep if i % 2 == 0 else drop).append((customer_id, pet_id))
        await db_session.execute(text(
            "UPDATE customer_search_entries SET last_activity_at = now() - make_interval(mins => :m), "
            "last_visit_at = CASE WHEN :m % 3 = 0 THEN NULL ELSE now() - make_interval(mins => :m) END "
            "WHERE customer_id = :id"), {"m": 20 - i, "id": customer_id})
    rest = _rest([pet for _, pet in keep])

    async def read_all(sort):
        seen, cursor = [], None
        while True:
            page = await _find_rest(db_session, rest, sort=sort, cursor=cursor, limit=2)
            seen += page.customer_ids
            if page.next_cursor is None:
                return seen
            cursor = page.next_cursor

    for sort in ("recent", "name", "last_visit"):
        seen = await read_all(sort)
        assert sorted(seen) == sorted(c for c, _ in keep), sort
        assert len(seen) == len(set(seen)), sort
    # 거르지 않은 같은 정렬의 순서에서 빠진 가족만 뺀 것과 같다
    everything = (await _find_rest(db_session, None, sort="recent", limit=50)).customer_ids
    assert await read_all("recent") == [c for c in everything if c in {k for k, _ in keep}]


async def test_일부_쉬는_가족은_남고_활동_아이만_센다(db_session):
    a, b, c, a_pets = await _resting_world(db_session)
    await PetPgRepository(db_session).set_passed_away(A, a_pets[0], True)
    rest = _rest([a_pets[1]])
    assert set((await _find_rest(db_session, rest)).customer_ids) == {a, c}
    assert await CustomerSearchPgAdapter(db_session).count_pets(A, parse_query(""), False, rest) == 2
