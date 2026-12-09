from visit.adapter.inbound.api.schemas.revisit_settings_schema import UpdateRevisitSettingsRequestSchema


def test_개월_수만_보내면_그_칸_하나만_바뀐다():
    assert UpdateRevisitSettingsRequestSchema.model_validate({"rest_after_months": 3}).changes() == {
        "rest_after_months": 3}


def test_자동_전환을_끄는_것도_그_칸_하나만_바뀐다():
    assert UpdateRevisitSettingsRequestSchema.model_validate({"auto_rest": False}).changes() == {"auto_rest": False}
