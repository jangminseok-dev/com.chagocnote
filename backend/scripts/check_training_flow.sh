#!/usr/bin/env bash
# 개발 환경에서 ⑰ 교육 기록 흐름을 게이트웨이를 거쳐 확인한다 — 양식(기본 항목·칸·단계) → 교육 메뉴가 아닌 방문에 교육 부분 저장 →
# 프로그램 만들기(지난 교육 기록 잇기) → 둘째 방문의 초안 → 처음 → 지금을 손계산과 견준다 → 알림장의 교육 부분(내부 칸은 없다) →
# 긴장 정도 켜기·이름 바꾸기 → 사진·케어 메모 없이 보내기와 REPORT_EMPTY → 매장 칸 → 직원의 권한 → 검색 → 다른 매장 →
# 프로그램 지우기 → 익명화. 줄마다 ok/FAIL 을 찍고 끝에 통과한 줄 수를 N/14 로 센다.
# 사용: cd infra && docker compose up -d && bash ../backend/scripts/check_training_flow.sh
# infra/ 에서 실행해야 한다(운영자 지정을 docker compose 로 한다). 개발 DB 에 확인용 매장 둘·유저·고객·방문·기록·프로그램이 남는다.
# 단계 이름과 판정만 찍는다 — 검색어·교육 글·토큰·전화번호는 찍지 않는다(비교는 같다/다르다와 수·코드로만 한다).
set -uo pipefail
BASE="${BASE:-http://127.0.0.1:8080}"
STAMP="$(date +%s)"
PHONE_A="010$(printf '%08d' $((STAMP % 100000000)))"
PHONE_B="010$(printf '%08d' $(((STAMP + 1) % 100000000)))"
NOTE_MARK="교육메모표식$STAMP"       # 교육 메모·다음에 할 것에 넣는 표식. 보호자에게 나가는 응답 어디에도 없어야 한다
PLAN_MARK="다음계획표식$STAMP"
day() { TZ=Asia/Seoul python3 -c "import datetime as d,sys; print(d.date.today()+d.timedelta(days=int(sys.argv[1])))" "$1"; }
at() { echo "$(day "$1")T$(printf '%02d' "$2"):00:00+09:00"; }

field() { python3 -c "
import json,sys
try:
    d=json.load(sys.stdin); print(d$1)
except Exception:
    print('ERR')"; }
calc() { python3 -c "
import json,sys
try:
    d=json.load(sys.stdin); print($1)
except Exception:
    print('ERR')"; }
# has <글자열> — JSON 응답 전체(키·값)에 그 글자열이 있는지.
has() { python3 -c "import json,sys; print(sys.argv[1] in json.dumps(json.load(sys.stdin), ensure_ascii=False))" "$1"; }
PASS=0; TOTAL=0
# ok <이름> <기대> <실제> — 줄마다 판정을 찍고 센다. 실패해도 멈추지 않는다.
ok() {
  TOTAL=$((TOTAL + 1))
  if [ "$3" = "$2" ]; then PASS=$((PASS + 1)); echo "ok    $1"; else echo "FAIL  $1 (기대 $2, 실제 $3)"; fi
}
# 본문은 변수로 만든다(맥의 bash 3.2 는 명령 치환 안의 {…,…} 를 쪼갠다).
login() { local body="{\"provider\":\"dev\",\"token\":\"$1\"}"; curl -s -X POST "$BASE/v1/auth/social" -H 'Content-Type: application/json' -d "$body"; }
call() { curl -s -X "$1" "$BASE$2" -H "Authorization: Bearer $3" -H 'Content-Type: application/json' ${4:+-d "$4"}; }
status() { curl -s -o /dev/null -w '%{http_code}' -X "$1" "$BASE$2" -H "Authorization: Bearer $3" -H 'Content-Type: application/json' ${4:+-d "$4"}; }
# 공개 알림장 — 로그인이 없고 토큰은 헤더로 간다. 토큰은 변수에만 둔다.
open_report() { curl -s "$BASE/v1/public/report" -H "X-Report-Token: $1"; }
token_of() { local url; url=$(field "['link']['url']"); echo "${url##*/}"; }
search() { curl -s -G "$BASE$1/search" -H "Authorization: Bearer $2" --data-urlencode "q=$3"; }
of_visit() { python3 -c "import json,sys; print(sum(1 for i in json.load(sys.stdin)['items'] if i['visit_id'] == $1 and i['kind'] == '$2'))"; }
of_pet_program() { python3 -c "import json,sys; print(sum(1 for i in json.load(sys.stdin)['items'] if i['kind'] == 'program_note' and ((i['pet'] or {}).get('pet_id') == $1 or i['open_pet_id'] == $1)))"; }
# until_visit <매장 경로> <토큰> <검색어> <방문ID> <kind> <기대 줄 수> — 색인기를 기다린다(15초까지). 마지막 줄 수를 찍는다.
until_visit() {
  local n=""
  for _ in $(seq 1 30); do
    n=$(search "$1" "$2" "$3" | of_visit "$4" "$5")
    [ "$n" = "$6" ] && break
    sleep 0.5
  done
  echo "$n"
}
until_program() {   # <매장 경로> <토큰> <검색어> <아이ID> <기대 줄 수>
  local n=""
  for _ in $(seq 1 30); do
    n=$(search "$1" "$2" "$3" | of_pet_program "$4")
    [ "$n" = "$5" ] && break
    sleep 0.5
  done
  echo "$n"
}

# 준비. 매장 둘(둘째는 다른 매장 확인용), 사장·직원, 고객·아이
op=$(login "tflow-op-$STAMP"); op_token=$(echo "$op" | field "['access_token']"); op_id=$(echo "$op" | field "['user_id']")
docker compose run --rm backend python scripts/grant_operator.py "$op_id" >/dev/null
open_shop() {   # <이름> <사장 로그인 이름> — "매장ID 사장토큰 초대코드"
  local req="{\"name\":\"$1\"}" shop code owner accept
  shop=$(call POST /v1/platform/shops "$op_token" "$req")
  code=$(echo "$shop" | field "['owner_invite_code']")
  owner=$(login "$2" | field "['access_token']")
  accept="{\"code\":\"$code\"}"
  call POST /v1/invites/accept "$owner" "$accept" >/dev/null
  echo "$(echo "$shop" | field "['shop_id']") $owner"
}
read -r shop_id owner <<<"$(open_shop "교육흐름-$STAMP" "tflow-owner-$STAMP")"
read -r other_shop other_owner <<<"$(open_shop "교육흐름B-$STAMP" "tflow-other-$STAMP")"
S="/v1/shops/$shop_id"; B="/v1/shops/$other_shop"
staff_code=$(call POST "$S/invites" "$owner" | field "['code']")
staff=$(login "tflow-staff-$STAMP" | field "['access_token']")
staff_req="{\"code\":\"$staff_code\"}"
call POST /v1/invites/accept "$staff" "$staff_req" >/dev/null

# family <매장 경로> <토큰> <이름> <번호> <아이 이름> — "고객ID 아이ID"
family() {
  local body="{\"customer\":{\"name\":\"$3\",\"phone\":\"$4\",\"marketing_consent\":false},\"pet\":{\"name\":\"$5\",\"species\":\"dog\",\"breed\":\"말티즈\",\"sex\":\"female\",\"neutered\":true,\"birth_year\":2021,\"weight_kg\":3.2,\"no_known_conditions\":true}}"
  call POST "$1/customers" "$2" "$body" | python3 -c "import json,sys; d=json.load(sys.stdin); print(d['customer']['customer_id'], d['pets'][0]['pet_id'])"
}
read -r cust pet <<<"$(family "$S" "$owner" 김민지 "$PHONE_A" 콩이)"
read -r b_cust b_pet <<<"$(family "$B" "$other_owner" 이수진 "$PHONE_B" 두부)"
# visit <고객> <아이> <시각> — 예약하고 방문 ID 를 낸다. move <방문> <행동>. version <방문> — 기록의 버전.
visit() { local body="{\"customer_id\":$1,\"pet_ids\":[$2],\"starts_at\":\"$3\"}"; call POST "$S/visits" "$owner" "$body" | field "['visits'][0]['visit_id']"; }
move() { local body="{\"visit_ids\":[$1],\"action\":\"$2\"}"; call POST "$S/visits/transitions" "$owner" "$body" >/dev/null; }
version() { call GET "$S/visits/$1" "$owner" | field "['record']['version']"; }
rec() { call GET "$S/visits/$1" "$owner" | calc "$2"; }

# 1. 양식 — 기본 항목 17개(한 것 7 + 상황 10)·기본 칸 9개·단계 6개
FORM=$(call GET "$S/training-form" "$owner")
ok "1 양식을 읽으면 기본 항목 17개·기본 칸 9개·단계 6개" "17 9 6" \
  "$(echo "$FORM" | calc "len(d['options']['activity']) + len(d['options']['situation']), len(d['fields']), len(d['levels'])" | tr -d '(),' )"
# opt <activity|situation> <이름> — 기본 항목의 ID
opt() { echo "$FORM" | python3 -c "import json,sys; d=json.load(sys.stdin); print([o['id'] for o in d['options']['$1'] if o['label']=='$2'][0])"; }
mat=$(opt activity 매트); bath=$(opt situation 목욕); towel=$(opt situation 수건); dryer=$(opt situation 드라이)

# 2. 교육 메뉴가 아닌 방문(메뉴 없는 방문)에 교육 부분을 실어 저장한다 — 열려 있으면 저장되고 읽힌다
v1=$(visit "$cust" "$pet" "$(at -14 11)")
move "$v1" start
t1="{\"goal\":\"매트 위에서 기다리기\",\"activity_ids\":[$mat],\"reactions\":[{\"option_id\":$bath,\"level\":5},{\"option_id\":$towel,\"level\":4}],\"tension\":5,\"note\":\"첫 회차 메모\",\"next_plan\":\"드라이 30초 버티기\"}"
r1="{\"care_note\":\"첫날은 천천히 했어요.\",\"training\":$t1}"
put1=$(status PUT "$S/visits/$v1/record" "$owner" "$r1")
move "$v1" complete
ok "2 교육 메뉴가 아닌 방문에 교육 부분을 저장하면 읽힌다" "200 ('매트 위에서 기다리기', ['매트'], 5)" \
  "$put1 $(rec "$v1" "(d['record']['training']['goal'], [a['label'] for a in d['record']['training']['activities']], d['record']['training']['tension'])")"

# 3. 프로그램을 이름 없이 만든다 — 이름은 교육 1, 지난 교육 기록 1개가 이어져 1회차
prog=$(call POST "$S/pets/$pet/training-programs" "$owner" '{}')
prog_id=$(echo "$prog" | field "['id']")
ok "3 이름 없는 프로그램은 교육 1 이고 지난 교육 기록 1개가 1회차로 이어진다" "교육 1 1 1" \
  "$(echo "$prog" | calc "' '.join(str(x) for x in (d['title'], len(d['sessions']), d['sessions'][0]['session_no']))")"

# 4. 둘째 방문에 초안을 읽는다 — 목표가 지난 다음에 할 것, 프로그램이 이어져 있다
v2=$(visit "$cust" "$pet" "$(at -7 11)")
move "$v2" start
draft=$(call GET "$S/visits/$v2/training-draft" "$owner")
ok "4 초안의 목표는 지난 다음에 할 것이고 진행 중인 프로그램이 이어진다" "드라이 30초 버티기 $prog_id 2" \
  "$(echo "$draft" | calc "' '.join(str(x) for x in (d['goal'], d['program_id'], d['programs'][0]['next_session_no']))")"

# 5. 회차 둘 뒤의 처음 → 지금 — 목욕 5 → 3(손계산: 첫 회차 5, 둘째 회차 3), 수건은 4 → 4
v2_goal=$(echo "$draft" | field "['goal']")
t2="{\"program_id\":$prog_id,\"goal\":\"$v2_goal\",\"activity_ids\":[$mat],\"reactions\":[{\"option_id\":$bath,\"level\":3},{\"option_id\":$towel,\"level\":4},{\"option_id\":$dryer,\"level\":3}],\"tension\":3,\"note\":\"앞다리를 만지면 몸을 빼지만 간식으로 풀렸다 $NOTE_MARK\",\"next_plan\":\"클리퍼 소리부터 $PLAN_MARK\",\"homework\":\"저녁마다 발 만지기 연습\"}"
save_v2() {   # <매장 칸 값 JSON 배열> — 둘째 방문의 기록을 통째로 다시 저장한다(버전은 읽어 온다)
  local ver body; ver=$(version "$v2")
  local vers=""; [ "$ver" != "None" ] && [ "$ver" != "ERR" ] && vers=",\"version\":$ver"
  body="{\"training\":$t2,\"field_values\":$1$vers}"
  call PUT "$S/visits/$v2/record" "$owner" "$body" >/dev/null
}
save_v2 '[]'
move "$v2" complete
ok "5 회차 둘 뒤 목욕은 처음 5 → 지금 3, 회차는 2개" "5 3 2" \
  "$(call GET "$S/training-programs/$prog_id" "$owner" | calc "' '.join(str(x) for x in ([(p['first'], p['now']) for p in d['progress'] if p['label']=='목욕'][0] + (len(d['sessions']),)))")"

# 6. 알림장 — 사진·케어 메모 없이 교육 부분만 있는 둘째 방문을 보낸다. 교육 부분이 있고 교육 메모·다음에 할 것은 없다
sent=$(call PUT "$S/visits/$v2/report" "$owner" '{"hidden_media_ids":[]}')
token=$(echo "$sent" | token_of)
opened=$(open_report "$token")
ok "6 알림장에 교육 부분(프로그램·목표)이 있고 교육 메모·다음에 할 것은 없다" "교육 1 · 2회차 True False False" \
  "$(echo "$opened" | calc "' '.join(str(x) for x in (d['training']['program'], d['training']['goal']['text'] == '$v2_goal', '$NOTE_MARK' in json.dumps(d, ensure_ascii=False), '$PLAN_MARK' in json.dumps(d, ensure_ascii=False)))")"

# 7. 긴장 정도 — 기본은 알림장에 안 나간다. 켜면 줄이 생기고, 이름을 FAS 로 바꾸면 그 이름으로 나간다
before=$(open_report "$token" | calc "'tension' in d['training']")
fields_on='{"fields":[{"code":"tension","label":null,"hidden":false,"report_visible":true}]}'
call PUT "$S/training-form/fields" "$owner" "$fields_on" >/dev/null
shown=$(open_report "$token" | calc "(d['training']['tension']['label'], d['training']['tension']['level'])")
fields_fas='{"fields":[{"code":"tension","label":"FAS","hidden":false,"report_visible":true}]}'
call PUT "$S/training-form/fields" "$owner" "$fields_fas" >/dev/null
ok "7 긴장 정도는 처음엔 없고, 켜면 생기고, FAS 로 바꾸면 그 이름으로 나간다" "False ('긴장 정도', 3) ('FAS', 3)" \
  "$before $shown $(open_report "$token" | calc "(d['training']['tension']['label'], d['training']['tension']['level'])")"

# 8. 사진·케어 메모가 없는 교육 방문 — 보이는 교육 줄이 있으면 보낼 수 있고, 교육 줄을 다 끄면 REPORT_EMPTY
v3=$(visit "$cust" "$pet" "$(at -3 11)")
move "$v3" start
r3="{\"training\":{\"program_id\":$prog_id,\"goal\":\"드라이 소리에 익숙해지기\",\"activity_ids\":[$mat]}}"
call PUT "$S/visits/$v3/record" "$owner" "$r3" >/dev/null
move "$v3" complete
all_off='{"fields":[{"code":"program","label":null,"hidden":false,"report_visible":false},{"code":"goal","label":null,"hidden":false,"report_visible":false},{"code":"activities","label":null,"hidden":false,"report_visible":false},{"code":"reactions","label":null,"hidden":false,"report_visible":false},{"code":"tension","label":null,"hidden":false,"report_visible":false},{"code":"stopped","label":null,"hidden":false,"report_visible":false},{"code":"homework","label":null,"hidden":false,"report_visible":false}]}'
off_status=$(status PUT "$S/training-form/fields" "$owner" "$all_off")
empty=$(call PUT "$S/visits/$v3/report" "$owner" '{"hidden_media_ids":[]}' | calc "(d['code'])")
call PUT "$S/training-form/fields" "$owner" '{"fields":[]}' >/dev/null     # 기본으로 되돌린다
ok "8 교육 줄을 다 끄면 REPORT_EMPTY, 켜면 200 으로 보낼 수 있다" "200 REPORT_EMPTY 200" \
  "$off_status $empty $(status PUT "$S/visits/$v3/report" "$owner" '{"hidden_media_ids":[]}')"
# (앞의 200 은 줄을 끄는 설정 저장, 끝의 200 은 줄을 되돌린 뒤의 보내기다)

# 9. 수 칸 "쉬는 시간"(단위 분)을 교육 부분에 만들고 값을 적는다 — 알림장에 보이기를 켜면 "쉬는 시간 10분"
field_req='{"section":"training","kind":"number","label":"쉬는 시간","unit":"분","report_visible":true}'
field_id=$(call POST "$S/record-fields" "$owner" "$field_req" | field "['id']")
save_v2 "[{\"field_id\":$field_id,\"number\":10}]"
ok "9 수 칸을 알림장에 보이면 \"쉬는 시간 10분\" 으로 나간다" "['쉬는 시간 10분']" \
  "$(open_report "$token" | calc "[e['label'] + ' ' + e['value'] for e in d['training']['extras']]")"

# 10. 직원 — 현장에서 항목을 더할 수 있고(record:write), 끄는 것은 사장의 일이다(shop:update)
add_status=$(status POST "$S/training-options" "$staff" '{"list":"activity","label":"산책 연습"}')
staff_opt=$(call POST "$S/training-options" "$staff" '{"list":"activity","label":"냄새 맡기"}' | field "['id']")
hide_req='{"label":"냄새 맡기","position":0,"hidden":true}'
ok "10 직원이 항목을 더하면 201, 끄면 403" "201 403" "$add_status $(status PUT "$S/training-options/$staff_opt" "$staff" "$hide_req")"

# 11. 검색 — 교육 메모의 낱말로 그 방문이, 프로그램의 시작할 때의 상태로 그 아이가 걸린다
bg_req="{\"version\":$(call GET "$S/training-programs/$prog_id" "$owner" | field "['version']"),\"name\":null,\"goal\":\"입질 없이 전체 미용\",\"background\":\"목욕할 때 앞다리를 잡으면 입질하려 했던 적이 있다\",\"started_on\":\"$(day -14)\",\"baseline\":[],\"ended\":false}"
call PUT "$S/training-programs/$prog_id" "$owner" "$bg_req" >/dev/null
ok "11 교육 메모의 낱말로 그 방문이, 시작할 때의 상태로 그 아이가 걸린다" "1 1" \
  "$(until_visit "$S" "$owner" "앞다리를 만지면" "$v2" training_note 1) $(until_program "$S" "$owner" "입질하려 했던" "$pet" 1)"

# 12. 다른 매장 — 다른 매장의 프로그램 ID 로 저장하면 422, 다른 매장에서 프로그램을 읽으면 404
b_prog=$(call POST "$B/pets/$b_pet/training-programs" "$other_owner" '{}' | field "['id']")
v4=$(visit "$cust" "$pet" "$(at -2 11)")
move "$v4" start
r4="{\"training\":{\"program_id\":$b_prog}}"
ref_code=$(call PUT "$S/visits/$v4/record" "$owner" "$r4" | field "['code']")
ok "12 다른 매장의 프로그램 ID 는 TRAINING_REF_INVALID, 다른 매장에서 읽으면 404" "TRAINING_REF_INVALID 404" \
  "$ref_code $(status GET "$B/training-programs/$prog_id" "$other_owner")"

# 13. 프로그램을 지운다 — 기록은 남고 이음(회차)만 풀린다
del_status=$(status DELETE "$S/training-programs/$prog_id" "$owner")
ok "13 프로그램을 지우면 기록은 남고 회차가 없다" "204 (True, None, None)" \
  "$del_status $(rec "$v2" "(d['record']['training'] is not None, d['record']['training']['session_no'], d['record']['training']['program_id'])")"

# 14. 고객을 익명화 — 교육 글은 검색되지 않고 글은 비워지며, 긴장 정도의 수는 남는다
move "$v4" complete   # 미용 중인 방문이 남아 있으면 고객을 지울 수 없다
anon_status=$(status DELETE "$S/customers/$cust" "$owner")
ok "14 익명화하면 교육 글이 검색되지 않고 글은 비워지며 긴장 정도는 남는다" "204 0 (3, None)" \
  "$anon_status $(until_visit "$S" "$owner" "앞다리를 만지면" "$v2" training_note 0) $(rec "$v2" "(d['record']['training']['tension'], d['record']['training']['note'])")"

echo "교육 기록 흐름 확인 끝 (매장 ${shop_id}·${other_shop} 에 확인용 고객·방문이 남는다)"
echo "$PASS/14"
[ "$PASS" = 14 ] && [ "$TOTAL" = 14 ]
