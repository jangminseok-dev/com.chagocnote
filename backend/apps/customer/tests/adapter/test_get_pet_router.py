from dataclasses import replace

from httpx import ASGITransport, AsyncClient

from customer.adapter.inbound.api.v1.get_pet_router import get_pet_router
from customer.dependencies.get_pet_provider import get_get_pet_use_case
from customer.app.dtos.customer_view_dto import PetOverviewView, SiblingView
from customer.tests.helpers.api import NO_WRITE, build_app, pet_detail_view


class _StubUseCase:
    def __init__(self):
        self.queries = []

    async def get_pet(self, query):
        self.queries.append(query)
        return PetOverviewView(detail=pet_detail_view(), photo="t/51")


async def test_멤버는_반려동물_상세를_보고_보호자_번호는_가려져_있다():
    stub = _StubUseCase()
    app = build_app(get_pet_router, get_get_pet_use_case, stub, access=NO_WRITE)
    async with AsyncClient(transport=ASGITransport(app=app), base_url="http://t") as client:
        response = await client.get("/v1/shops/3/pets/101")
    assert response.status_code == 200
    assert response.json()["owner"] == {"customer_id": 1, "name": "김민지", "phone_masked": "010-12··-5678"}
    assert (response.json()["pet"]["pet_id"], response.json()["pet"]["photo"]) == (101, "t/51")
    assert (stub.queries[0].ctx.shop_id, stub.queries[0].pet_id) == (3, 101)


async def test_응답에_resting_과_형제의_resting_과_rest_after_months_가_실린다():
    class _Resting(_StubUseCase):
        async def get_pet(self, query):
            view = await super().get_pet(query)
            detail = replace(view.detail, resting=True,
                             siblings=[SiblingView(pet_id=102, name="별이", species="dog", passed_away=False,
                                                   resting=True)])
            return replace(view, detail=detail, rest_after_months=6)

    app = build_app(get_pet_router, get_get_pet_use_case, _Resting(), access=NO_WRITE)
    async with AsyncClient(transport=ASGITransport(app=app), base_url="http://t") as client:
        body = (await client.get("/v1/shops/3/pets/101")).json()
    assert (body["resting"], body["rest_after_months"]) == (True, 6)
    assert body["siblings"][0]["resting"] is True


async def test_쉬지_않는_아이의_resting_은_거짓이고_자동_전환이_꺼져_있으면_개월_수가_없다():
    app = build_app(get_pet_router, get_get_pet_use_case, _StubUseCase(), access=NO_WRITE)
    async with AsyncClient(transport=ASGITransport(app=app), base_url="http://t") as client:
        body = (await client.get("/v1/shops/3/pets/101")).json()
    assert (body["resting"], body["rest_after_months"]) == (False, None)
