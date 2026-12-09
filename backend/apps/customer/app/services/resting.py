"""쉬는 아이를 가르는 규칙. 저장하지 않고 읽을 때 센다 — SQL(고객 목록의 거르기)과 같은 뜻이어야 한다."""
from __future__ import annotations

from customer.domain.entities.pet import Pet
from hub.app.dtos.resting import RestingFacts


def is_resting(pet: Pet, rest: RestingFacts) -> bool:
    """직접 쉬게 둔 아이이거나, 기준일 뒤에 방문이 없고 기준일 전에 등록한 아이.

    등록한 시각이 기준과 같으면 쉬는 아이가 아니다. 자동 전환이 꺼져 있으면(since 없음) 직접 쉬게 둔 아이뿐이다.
    """
    if pet.passed_away:
        return True
    return rest.since is not None and pet.id not in rest.active_pet_ids and pet.created_at < rest.since
