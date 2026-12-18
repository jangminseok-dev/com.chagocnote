#!/usr/bin/env bash
# ⑭-2 시뮬레이터 흐름의 준비물 — 매장·사장·가족 둘: 김민지(콩이)와 이보리(보리).
# - 콩이: 앱이 사흘 뒤 11시부터 1주마다 반복으로 잡는다. 그 넷째 주 13시에 콩이의 예약 하나를 따로 둔다 — 앱이 둘째 회차부터
#   13시로 옮기면 넷째 회차가 걸린다.
# - 보리: 지난 회차로 시작한 짧은 묶음(2주 전·1주 전·오늘 11시, 1주마다 3번) — 앱이 마지막 회차(오늘)를 시작하고 완료해 이어 잡는다.
# infra/ 에서 실행(bash ../app/tool/prepare_repeat_flow.sh). 개발 스택이 떠 있어야 한다. 마지막 줄에 flutter drive 의
# --dart-define 들을 찍는다. 토큰은 찍지 않는다. 개발 DB 에 확인용 매장·유저·고객·방문이 남는다. zsh 에서는 ${=D} 로 펼친다.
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

op=$(login "repapp-op-$STAMP"); op_token=$(echo "$op" | field "['access_token']"); op_id=$(echo "$op" | field "['user_id']")
docker compose exec -T backend python scripts/grant_operator.py "$op_id" >/dev/null
shop_req="{\"name\":\"반복앱-$STAMP\"}"
shop=$(call POST /v1/platform/shops "$op_token" "$shop_req")
shop_id=$(echo "$shop" | field "['shop_id']"); owner_code=$(echo "$shop" | field "['owner_invite_code']")
owner=$(login "repapp-owner-$STAMP" | field "['access_token']")
accept_req="{\"code\":\"$owner_code\"}"
call POST /v1/invites/accept "$owner" "$accept_req" >/dev/null
S="/v1/shops/$shop_id"

family() {
  local body="{\"customer\":{\"name\":\"$1\",\"phone\":\"$2\",\"marketing_consent\":true},\"pet\":{\"name\":\"$3\",\"species\":\"dog\",\"breed\":\"말티즈\",\"sex\":\"female\",\"neutered\":true,\"birth_year\":2021,\"weight_kg\":3.2,\"no_known_conditions\":true}}"
  call POST "$S/customers" "$owner" "$body" | python3 -c "import json,sys; d=json.load(sys.stdin); print(d['customer']['customer_id'], d['pets'][0]['pet_id'])"
}
read -r kim kong <<<"$(family 김민지 "$(phone 0)" 콩이)"
read -r lee bori <<<"$(family 이보리 "$(phone 1)" 보리)"

# 콩이의 따로 잡은 예약 — 첫 회차(사흘 뒤)에서 3주 뒤 13시. 묶음 밖이다.
lone_req="{\"customer_id\":$kim,\"pet_ids\":[$kong],\"starts_at\":\"$(at 24 13)\",\"duration_minutes\":60}"
call POST "$S/visits" "$owner" "$lone_req" | field "['visits'][0]['visit_id']" >/dev/null

# 보리의 지난 회차로 시작한 묶음 — 마지막 회차는 오늘 11시.
past_req="{\"customer_id\":$lee,\"pet_ids\":[$bori],\"starts_at\":\"$(at -14 11)\",\"duration_minutes\":60,\"repeat\":{\"interval_weeks\":1,\"count\":3}}"
past=$(call POST "$S/visits" "$owner" "$past_req")
last=$(echo "$past" | field "['visits'][-1]['visit_id']")
[ "$(echo "$past" | field "['visits'][-1]['starts_at'][:10]")" = "$(day 0)" ]

echo "--dart-define=OWNER=repapp-owner-$STAMP --dart-define=KIM=$kim --dart-define=KONG=$kong --dart-define=FIRST=$(day 3) --dart-define=BORI_LAST=$last"
