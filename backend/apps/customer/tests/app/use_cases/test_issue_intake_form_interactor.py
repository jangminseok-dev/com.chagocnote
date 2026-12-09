import pytest

from customer.app.dtos.issue_intake_form_dto import IssueIntakeFormCommand
from customer.app.use_cases.issue_intake_form_interactor import IssueIntakeFormInteractor
from customer.domain.errors import CustomerInputError
from customer.tests.helpers.fakes import NOW, family
from customer.tests.helpers.profiles import ctx


async def test_직접_쉬게_둔_아이에게는_문진표를_보낼_수_없고_문구가_사용자에게_간다():
    journal, customers, pets, _, _ = family()
    pet = pets.seed(customers.seed().id, passed_away=True)
    # 쉬는 아이 검사는 서류·설정 표를 건드리기 전에 걸린다.
    interactor = IssueIntakeFormInteractor(customers, pets, None, None, lambda: NOW, b"k", "https://web.test")
    with pytest.raises(CustomerInputError) as raised:
        await interactor.issue_intake_form(IssueIntakeFormCommand(ctx=ctx(), pet_id=pet.id))
    assert str(raised.value) == "쉬는 아이에게는 보낼 수 없습니다. 먼저 되돌려 주세요."
