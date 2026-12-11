#!/usr/bin/env bash
# ③-A2·③-A3 시뮬레이터 흐름(visit_flow_test.dart·draft_flow_test.dart)의 준비물 — 백엔드의 방문 흐름 확인
# (backend/scripts/check_visit_flow.sh)이 만드는 매장을 그대로 쓴다: 김민지(콩이·두부), 오늘 13:00 두 마리 완료,
# 어제 두부 노쇼, 월요일 휴무, 10–19시, 사장과 직원.
# infra/ 에서 실행(bash ../app/tool/prepare_visit_flow.sh). 마지막 줄에 flutter drive 의 --dart-define 들을 찍는다.
# 개발 DB 에 확인용 매장·유저·고객·방문이 남는다. 실행마다 새 매장이다.
set -euo pipefail
STAMP="$(date +%s)"
out="$(STAMP="$STAMP" bash ../backend/scripts/check_visit_flow.sh)"
echo "$out" | tail -1 | grep -q "전체 흐름 확인 완료" || { echo "$out" | tail -3 >&2; exit 1; }
shop_id="$(echo "$out" | sed -n 's/^통과  매장 \([0-9]*\) 에.*/\1/p' | head -1)"
[ -n "$shop_id" ] || { echo "매장 번호를 읽지 못했다" >&2; exit 1; }
# 김민지의 번호는 010 + 도장의 끝 여덟 자리다(check_visit_flow.sh 의 PHONE) — 뒷자리 네 글자를 넘긴다.
echo "--dart-define=SHOP_ID=$shop_id --dart-define=OWNER=vflow-owner-$STAMP --dart-define=STAFF=vflow-staff-$STAMP --dart-define=TAIL=${STAMP: -4}"
