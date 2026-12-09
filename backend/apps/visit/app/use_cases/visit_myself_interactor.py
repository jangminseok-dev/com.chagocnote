from __future__ import annotations

from visit.app.dtos.visit_myself_dto import VisitMyselfQuery, VisitMyselfResponse
from visit.app.ports.input.visit_myself_use_case import VisitMyselfUseCase
from visit.app.ports.output.visit_myself_record_port import VisitMyselfRecordPort


class VisitMyselfInteractor(VisitMyselfUseCase):
    def __init__(self, record: VisitMyselfRecordPort) -> None:
        self._record = record

    async def introduce_myself(self, query: VisitMyselfQuery) -> VisitMyselfResponse:
        await self._record.record(subject="introduce_myself", note=f"{query.name} 자기소개 조회")
        return VisitMyselfResponse(
            id=query.id,
            name=query.name,
            introduction=(
                "매장의 방문(예약부터 완료까지)과 매장 일정·메뉴표를 관리합니다. "
                "경로는 모두 /v1/shops/{shop_id} 아래이고 매 요청마다 매장 소속을 확인합니다. "
                "방문 하나는 반려동물 한 마리의 방문이고, 반려동물 없이 보호자만의 방문도 있습니다. "
                "상태는 reserved → in_progress → completed 이고 canceled·no_show 로 끝날 수 있습니다. "
                "GET /visits?date= 는 하루 목록(가족 묶음 group_key, 겹침, 정리 안 된 예약), "
                "GET /visits/calendar?month=YYYY-MM 은 월 달력, GET /visits/slots?date=&duration=&at=&exclude= 는 "
                "시간 칸의 경고(overlap·closed_day·outside_hours — 막지 않음)입니다. "
                "GET /visits/defaults?pet_id= 는 그 아이의 지난 완료 방문으로 채운 메뉴·소요입니다. "
                "POST /visits 는 예약 등록(pet_ids 마다 방문 하나, 빈 목록이면 보호자만, walk_in 이면 지금 시작), "
                "GET·PUT /visits/{visit_id} 는 상세·수정, POST /visits/reschedule 는 같은 보호자의 예약을 함께 옮기기, "
                "POST /visits/transitions 는 start·complete·cancel·no_show·revert(같은 보호자의 방문만, 전부 되거나 "
                "전부 안 됨), GET /visits/{visit_id}/next-draft 는 다음 예약 초안입니다(취소·노쇼한 방문은 409). "
                "POST /visit-drafts 는 카톡 글을 규칙으로 읽어 날짜·시각·보호자 후보·메뉴를 짐작한 초안입니다"
                "(저장하지 않고, 글을 남기지 않습니다). "
                "PUT /visits/{visit_id}/record 는 미용 기록의 전체 교체입니다(미용 중·완료 방문만, record:write). "
                "몸무게·케어 메모(공개)·내부 메모·결제 수단·총액(받은 돈)·실제 메뉴와 금액·사진영상(media 에서 확인한 "
                "것, 전/후와 순서)을 담고, 돈 칸은 sales:write 가 필요합니다. 기록이 있으면 읽은 version 을 보내야 하고 "
                "다르면 409 RECORD_VERSION_CONFLICT 입니다. 몸무게는 그 아이의 가장 최근 방문이면 현재 몸무게가 됩니다. "
                "POST /visits/{visit_id}/record/media {media_id, phase} 는 사진·영상 하나를 그 칸 맨 뒤에 덧붙입니다"
                "(기록이 없으면 만들고, 같은 미디어를 다시 보내도 한 번이며, 버전이 오릅니다). "
                "DELETE /visits/{visit_id}/record 는 기록 삭제입니다(record:delete, 방문은 남습니다). "
                "방문 상세는 record(기록 전체, 사진 URL 포함)와 cover(대표 사진 썸네일 — 후 → 전 → 영상 포스터), "
                "하루 목록은 항목마다 has_record·cover, 달력은 날마다 완료 방문의 cover·covers(최대 4장)를 줍니다. "
                "GET /visits/feed?cursor=&limit=&pet_id= 는 완료 방문을 완료 시각 역순으로 이어 읽는 피드입니다"
                "(카드마다 보호자·아이 요약, cover, 메뉴, 케어 메모 앞 80자, 사진 수, next_cursor 로 다음 쪽). "
                "GET·PUT /visit-settings(영업시간·기본 소요·쉬는 요일), GET·POST /closed-dates, "
                "DELETE /closed-dates/{date}(임시 휴무), GET·POST /menus, PUT /menus/{menu_id}(이름·기본 소요·순서·정가 price, "
                "원 단위, 비우면 가격 미정), "
                "POST /menus/{menu_id}/archive(메뉴표 — 지우지 않고 보관)도 있습니다. "
                "GET·PUT /report-settings 는 알림장 설정입니다(링크 기간 link_days 7·30·null(계속), 보호자에게 보여 줄 "
                "항목 show_menus·show_shop_info·show_weight·show_amount — PUT 은 다섯 칸 전체 교체). "
                "GET /visits/{visit_id}/report 는 알림장 미리보기입니다(보호자가 볼 내용 report — 끈 항목은 null, "
                "사진영상마다 뺀 것인지 hidden — 과 링크 상태 link, 설정 settings. 기록이 없으면 409). "
                "PUT /visits/{visit_id}/report {hidden_media_ids} 는 알림장 보내기입니다(완료 방문만, record:write). "
                "뺄 사진영상 전부를 받아 저장하고 살아 있는 링크가 없으면 만들며, 다시 불러도 같은 링크입니다"
                "(응답은 미리보기와 같은 모양, 보낼 것이 없으면 422 REPORT_EMPTY). "
                "DELETE /visits/{visit_id}/report 는 링크 끊기입니다(record:write, 없으면 404 REPORT_NOT_FOUND). "
                "기록을 고치거나 사진을 덧붙여도 뺀 사진은 빠져 있습니다. "
                "알림장을 보낸 방문은 되돌리거나 기록을 지울 수 없습니다(409 VISIT_REPORT_SENT — 링크를 먼저 끊습니다). "
                "방문 상세는 report(링크 상태), 하루 목록과 피드는 항목마다 report_sent 를 주고, 고객을 삭제하면 "
                "그 고객의 링크가 끊깁니다. "
                "보호자는 로그인 없이 GET /v1/public/report 로 알림장을 읽고 POST /v1/public/report/viewed 로 처음 연 "
                "시각을 남깁니다(토큰은 X-Report-Token 헤더, 끈 항목은 칸이 없음, 틀린 토큰 404 REPORT_NOT_FOUND, "
                "닫힌 링크 410 REPORT_CLOSED, 너무 잦으면 429 TOO_MANY_ATTEMPTS). "
                "교육 기록(⑰): 열려 있으면 저장되고 닫혀 있으면 없습니다 — 기록 PUT 에 training 이 있으면(칸이 다 비어도) "
                "교육 부분이 있는 것이고 회차로 세며, training 키가 없으면 지금 값을 두고(예전 앱의 저장이 교육 부분을 지우지 "
                "않게) null 이면 지웁니다. field_values 는 매장 칸의 값이고 같습니다(없으면 둠, [] 면 비움). "
                "회차는 저장하지 않고 프로그램에 이어진 교육 부분을 가진 방문을 시작 시각 순으로 센 차례입니다. "
                "GET /training-form 은 단계 여섯·기본 칸 아홉·한 것과 상황 목록·매장 칸을, "
                "PUT /training-form/fields 는 기본 칸의 이름·끄기·알림장에 보이기(통째 교체)를 줍니다. "
                "POST /training-options 로 항목을 더하고(record:write) PUT /training-options/{option_id}·"
                "DELETE /training-options/{option_id} 로 이름·순서·끄기·지우기를 합니다(shop:update). "
                "POST /record-fields·PUT /record-fields/{field_id}·DELETE /record-fields/{field_id} 는 매장 칸"
                "(글·수·체크, 부분마다 20개, shop:update)입니다. "
                "GET /pets/{pet_id}/training-programs·POST /pets/{pet_id}/training-programs 는 아이의 프로그램 목록과 "
                "만들기(지난 교육 기록 잇기, 직접 쉬게 둔 아이면 422 PET_PASSED_AWAY), GET /training-programs/{program_id}·PUT /training-programs/{program_id}"
                "(버전, ended 로 끝내기·다시 열기)·DELETE /training-programs/{program_id}(record:delete, 이어진 기록은 "
                "남고 이음만 풀림)가 있고 처음 → 지금과 회차 목록을 담습니다. "
                "GET /visits/{visit_id}/training-draft 는 교육 부분을 열 때 미리 채울 프로그램·목표·한 것입니다. "
                "교육 메모·다음에 할 것·프로그램의 목표·시작할 때의 상태는 어떤 설정으로도 알림장에 나가지 않고, "
                "알림장의 교육 줄은 기본 칸의 알림장에 보이기로 켜고 끄며 보이는 교육 줄이 하나라도 있으면 사진·케어 "
                "메모가 없어도 보낼 수 있습니다. 메뉴의 is_training 은 그 메뉴가 든 방문의 교육 부분을 처음부터 "
                "열어 둡니다. 교육 부분·프로그램 쓰기는 record:write, 다른 매장의 프로그램·항목·칸 ID 를 본문에 "
                "실으면 422 TRAINING_REF_INVALID(경로면 404)입니다. "
                "방문 쓰기와 상태 전이는 reservation:write(사장·직원), 일정·메뉴·알림장 설정 수정은 shop:update(사장)가 필요합니다. "
                "시각은 시간대를 붙여 받고 매장 시간대로 돌려줍니다. 예약 시각은 10분 단위, 오늘 기준 앞뒤 1년, "
                "끝나는 시각이 그날 자정을 넘으면 안 됩니다. 같은 아이의 같은 시각에 살아 있는 예약은 하나입니다(409). "
                "다시 올 때 설정(/revisit-settings)의 auto_rest·rest_after_months 는 오래 오지 않은 아이를 저절로 쉬는 아이로 보는 "
                "여부와 개월 수(기본 켜짐·6, 1~12)이고, 쉬는 아이는 다시 올 때가 된 아이에서 빠집니다. "
                "다른 매장의 방문·메뉴 ID 는 404 입니다."
            ),
        )
