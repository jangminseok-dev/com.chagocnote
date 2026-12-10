#!/usr/bin/env bash
# ⑰-3c 교육 기록 설정 시뮬레이터 흐름의 준비물 — 매장·사장·직원·고객(콩이)·기본 메뉴(목욕).
# 양식을 한 번 읽어(기본 항목이 생긴다) 한 것 `매트` 와 상황 `목욕` 의 ID 를 얻는다.
# 방문 A(콩이, 9시, 완료) — 사진·케어 메모 없이 교육 부분만(한 것 하나, 상황 목욕 2, 그날 전체 2 — 앱이 손대지 않은
# 그날 전체를 상황의 가장 큰 수로 보내는 것과 같게). 방문 B(같은 고객의 보호자만, 11시, 미용 중).
# infra/ 에서 실행(bash ../app/tool/prepare_training_settings_flow.sh). 마지막 줄에 flutter drive 의 --dart-define 들을 찍는다.
# 개발 DB 에 확인용 매장·유저·고객·방문이 남는다. 토큰·전화번호는 찍지 않는다.
set -euo pipefail
BASE="${BASE:-http://127.0.0.1:8080}"
STAMP="$(date +%s)"
PHONE="010$(printf '%08d' $((STAMP % 100000000)))"
at() { TZ=Asia/Seoul python3 -c "import datetime as d,sys; t=d.date.today()+d.timedelta(days=int(sys.argv[1])); print(f'{t}T{int(sys.argv[2]):02d}:00:00+09:00')" "$1" "$2"; }
field() { python3 -c "import json,sys; d=json.load(sys.stdin); print(d$1)"; }
# 본문은 변수로 만든다(맥의 bash 3.2 는 명령 치환 안의 {…,…} 를 쪼갠다).
login() { local body="{\"provider\":\"dev\",\"token\":\"$1\"}"; curl -s -X POST "$BASE/v1/auth/social" -H 'Content-Type: application/json' -d "$body"; }
call() { curl -s -X "$1" "$BASE$2" -H "Authorization: Bearer $3" -H 'Content-Type: application/json' ${4:+-d "$4"}; }
status() { curl -s -o /dev/null -w '%{http_code}' -X "$1" "$BASE$2" -H "Authorization: Bearer $3" -H 'Content-Type: application/json' ${4:+-d "$4"}; }

op=$(login "tsapp-op-$STAMP"); op_token=$(echo "$op" | field "['access_token']"); op_id=$(echo "$op" | field "['user_id']")
docker compose run --rm backend python scripts/grant_operator.py "$op_id" >/dev/null
shop_req="{\"name\":\"교육설정-$STAMP\"}"
shop=$(call POST /v1/platform/shops "$op_token" "$shop_req")
shop_id=$(echo "$shop" | field "['shop_id']"); owner_code=$(echo "$shop" | field "['owner_invite_code']")
owner_token=$(login "tsapp-owner-$STAMP" | field "['access_token']")
accept_req="{\"code\":\"$owner_code\"}"
call POST /v1/invites/accept "$owner_token" "$accept_req" >/dev/null
staff_code=$(call POST "/v1/shops/$shop_id/invites" "$owner_token" | field "['code']")
staff_token=$(login "tsapp-staff-$STAMP" | field "['access_token']")
staff_req="{\"code\":\"$staff_code\"}"
call POST /v1/invites/accept "$staff_token" "$staff_req" >/dev/null
S="/v1/shops/$shop_id"
# 매장을 열면 기본 메뉴(목욕)가 있다 — 새로 만들지 않고 그 메뉴를 쓴다.
menu=$(call GET "$S/menus" "$owner_token" | field "['items'][0]['menu_id']")
reg_req="{\"customer\":{\"name\":\"김설정\",\"phone\":\"$PHONE\",\"marketing_consent\":true},\"pet\":{\"name\":\"콩이\",\"species\":\"dog\",\"breed\":\"말티즈\",\"sex\":\"female\",\"neutered\":true,\"birth_year\":2021,\"weight_kg\":3.2,\"no_known_conditions\":true}}"
registered=$(call POST "$S/customers" "$owner_token" "$reg_req")
customer_id=$(echo "$registered" | field "['customer']['customer_id']"); kong=$(echo "$registered" | field "['pets'][0]['pet_id']")
# 양식을 읽으면 모자란 기본 항목이 들어간다 — 기록은 항목을 ID 로만 가리킨다.
FORM=$(call GET "$S/training-form" "$owner_token")
opt() { echo "$FORM" | python3 -c "import json,sys; d=json.load(sys.stdin); print([o['id'] for o in d['options']['$1'] if o['label']=='$2'][0])"; }
bath=$(opt situation 목욕); mat=$(opt activity 매트)
# 방문 하나를 잡는다 — $1 시각, $2 아이 ID 들(보호자만이면 빈 글).
visit() { local body="{\"customer_id\":$customer_id,\"pet_ids\":[$2],\"starts_at\":\"$(at 0 "$1")\",\"menu_ids\":[$menu]}"; call POST "$S/visits" "$owner_token" "$body" | field "['visits'][0]['visit_id']"; }
move() { local body="{\"visit_ids\":[$1],\"action\":\"$2\"}"; call POST "$S/visits/transitions" "$owner_token" "$body" >/dev/null; }
a=$(visit 9 "$kong"); b=$(visit 11 "")
move "$a" start; move "$b" start
# 방문 A — 프로그램 없이 교육 부분만. 기록이 없으니 버전을 보내지 않는다. 그다음 완료.
record_a="{\"training\":{\"activity_ids\":[$mat],\"reactions\":[{\"option_id\":$bath,\"level\":2}],\"tension\":2}}"
put_a=$(status PUT "$S/visits/$a/record" "$owner_token" "$record_a")
[ "$put_a" = "200" ] || { echo "방문 A 의 교육 부분을 저장하지 못했습니다($put_a)." >&2; exit 1; }
move "$a" complete
done_a=$(call GET "$S/visits/$a" "$owner_token" | field "['visit']['status']")
[ "$done_a" = "completed" ] || { echo "방문 A 를 완료하지 못했습니다." >&2; exit 1; }
echo "--dart-define=OWNER=tsapp-owner-$STAMP --dart-define=STAFF=tsapp-staff-$STAMP --dart-define=SHOP=$shop_id --dart-define=BATH=$bath --dart-define=ACT=$mat --dart-define=VISIT_A=$a --dart-define=VISIT_B=$b"
