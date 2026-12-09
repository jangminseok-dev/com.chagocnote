#!/usr/bin/env bash
# 쉬는 아이 시뮬레이터 흐름의 준비물 — 매장·사장·가족 셋: 콩이(215일 전 완료 방문 한 번 + 등록한 날을 8개월 전으로 돌림 →
# 저절로 쉬는 아이), 두부(10일 전 완료 방문 → 쉬지 않음), 보리(215일 전 완료 방문, 등록한 날은 그대로 → 갓 등록한 아이라 쉬지
# 않음). API 로는 등록한 날을 돌릴 수 없어, 개발 DB 에서 콩이 한 마리의 pets.created_at 만 고친다(WHERE id = 콩이). 다른 표·행은
# 건드리지 않는다. infra/ 에서 실행(bash ../app/tool/prepare_resting_flow.sh). 개발 스택이 떠 있어야 한다. 마지막 줄에
# flutter drive 의 --dart-define 들을 찍는다. 토큰·전화번호는 찍지 않는다. 개발 DB 에 확인용 매장·유저·고객·방문이 남는다.
set -euo pipefail
BASE="${BASE:-http://127.0.0.1:8080}"
STAMP="$(date +%s)"
phone() { echo "010$(printf '%08d' $(((STAMP + $1) % 100000000)))"; }
day() { TZ=Asia/Seoul python3 -c "import datetime as d,sys; print(d.date.today()+d.timedelta(days=int(sys.argv[1])))" "$1"; }
at() { echo "$(day "$1")T$(printf '%02d' "$2"):00:00+09:00"; }
field() { python3 -c "import json,sys; d=json.load(sys.stdin); print(d$1)"; }
# 본문은 변수로 만든다(맥의 bash 3.2 는 명령 치환 안의 {…,…} 를 쪼갠다).
login() { local body="{\"provider\":\"dev\",\"token\":\"$1\"}"; curl -s -X POST "$BASE/v1/auth/social" -H 'Content-Type: application/json' -d "$body"; }
call() { curl -s -X "$1" "$BASE$2" -H "Authorization: Bearer $3" -H 'Content-Type: application/json' ${4:+-d "$4"}; }

op=$(login "rest-op-$STAMP"); op_token=$(echo "$op" | field "['access_token']"); op_id=$(echo "$op" | field "['user_id']")
docker compose exec -T backend python scripts/grant_operator.py "$op_id" >/dev/null
shop_req="{\"name\":\"쉬는아이-$STAMP\"}"
shop=$(call POST /v1/platform/shops "$op_token" "$shop_req")
shop_id=$(echo "$shop" | field "['shop_id']"); owner_code=$(echo "$shop" | field "['owner_invite_code']")
owner=$(login "rest-owner-$STAMP" | field "['access_token']")
accept_req="{\"code\":\"$owner_code\"}"
call POST /v1/invites/accept "$owner" "$accept_req" >/dev/null
S="/v1/shops/$shop_id"
family() {
  local body="{\"customer\":{\"name\":\"$1\",\"phone\":\"$2\",\"marketing_consent\":true},\"pet\":{\"name\":\"$3\",\"species\":\"dog\",\"breed\":\"말티즈\",\"sex\":\"female\",\"neutered\":true,\"birth_year\":2021,\"weight_kg\":3.2,\"no_known_conditions\":true}}"
  call POST "$S/customers" "$owner" "$body" | python3 -c "import json,sys; d=json.load(sys.stdin); print(d['customer']['customer_id'], d['pets'][0]['pet_id'])"
}
read -r kong_owner kong <<<"$(family 김민지 "$(phone 0)" 콩이)"
read -r dubu_owner dubu <<<"$(family 박두부 "$(phone 1)" 두부)"
read -r bori_owner bori <<<"$(family 이보리 "$(phone 2)" 보리)"

visit() { local body="{\"customer_id\":$1,\"pet_ids\":[$2],\"starts_at\":\"$3\"${4:+,\"menu_ids\":[$4]}}"; call POST "$S/visits" "$owner" "$body" | field "['visits'][0]['visit_id']"; }
move() { local body="{\"visit_ids\":[$1],\"action\":\"$2\"}"; call POST "$S/visits/transitions" "$owner" "$body" >/dev/null; }
# done_visit <고객> <아이> <며칠 뒤> <기록 본문 또는 빈 글> [메뉴] — 그날 11시에 완료까지
done_visit() { local id; id=$(visit "$1" "$2" "$(at "$3" 11)" "${5:-}"); move "$id" start; [ -n "$4" ] && call PUT "$S/visits/$id/record" "$owner" "$4" >/dev/null; move "$id" complete; echo "$id"; }

done_visit "$kong_owner" "$kong" -215 "" >/dev/null
done_visit "$dubu_owner" "$dubu" -10 "" >/dev/null
done_visit "$bori_owner" "$bori" -215 "" >/dev/null

# 개발 DB 에서 콩이 한 마리의 등록한 날만 8개월 전으로 돌린다 — 저절로 쉬는 아이가 되게.
docker compose exec -T pgvector psql -U chagoc -d chagocnote -c "UPDATE pets SET created_at = now() - interval '8 months' WHERE id = $kong" >/dev/null

# 서버의 판단을 먼저 확인한다 — 쉬는 아이를 숨긴 고객 목록에는 두부·보리만, 콩이의 상세는 resting 참·6개월.
list=$(call GET "$S/customers?hide_resting=true" "$owner")
[ "$(echo "$list" | field "['pet_count']")" = "2" ]
pet=$(call GET "$S/pets/$kong" "$owner")
[ "$(echo "$pet" | field "['resting']") $(echo "$pet" | field "['rest_after_months']")" = "True 6" ]
echo "--dart-define=OWNER=rest-owner-$STAMP --dart-define=KONG=$kong --dart-define=DUBU=$dubu"
