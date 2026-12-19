#!/usr/bin/env bash
# 시뮬레이터 흐름(integration_test/*_flow_test.dart)을 iOS 시뮬레이터에서 차례로 돌리고
# 결과 표(integration_test/flow_results.md)를 고쳐 쓴다.
#
#   tool/run_flows.sh                 # 저절로 도는 흐름 전부(demo 는 빼고)
#   tool/run_flows.sh record forms    # 이름을 준 것만(이름은 파일 이름에서 _flow_test.dart 를 뗀 것)
#   DEVICE=<시뮬레이터 UDID> tool/run_flows.sh   # 기기를 고른다(기본은 켜져 있는 첫 시뮬레이터)
#   FLOW_DEFINES='--dart-define=ONLY=1,2' tool/run_flows.sh visit   # 흐름에 인자를 더 준다(고칠 때 — 결과 표에는
#                                                                 # 그 실행도 적히니 끝나면 인자 없이 한 번 더 돌린다)
#
# 미리 있어야 하는 것: 개발 스택(infra/ 에서 docker compose up -d — 게이트웨이 8080, 보호자 웹 3010),
# 켜져 있는 iOS 시뮬레이터. 흐름마다 준비 스크립트(tool/prepare_*.sh)가 개발 DB 에 새 매장을 만든다
# (지우지 않는다 — 확인용 매장·고객·방문이 남는다).
#
# 통과의 뜻: flutter drive 가 0 으로 끝나고, 찍힌 줄에 `FAIL` 도 `STEP … 실패` 도 없다
# (옛 흐름은 단계가 실패해도 테스트는 통과로 끝난다 — 그래서 줄도 본다. `STEP <번호> 실패:` 꼴만 —
# 단계의 이름에 '실패'라는 낱말이 든 흐름이 있다).
#
# 흐름마다 다른 것(아래 FLOWS 표의 셋째 칸):
#   photos  실행 바로 앞에 앨범 저장 권한을 준다(flutter drive 가 끝나면 앱과 함께 권한도 지워진다)
#   video   표본 영상 폴더를 VIDEO_ASSETS 로 넘긴다
#   sales   오늘이 1일이면 BACK=1(지난 달을 본다)
#   web     보호자 웹(3010)이 떠 있어야 한다 — 받은 링크를 실제로 연다
#   demo    사장님께 보여 드리는 순서(.superpowers/demo/보여드릴-순서.md)를 따라간다 — 기능을 지키는 흐름이 아니라
#           보여 드리기 전에 다시 돌려 보는 것이다. 이름을 줄 때만 돈다(전체 실행은 건너뛰고 표의 줄은 그대로 둔다).
#           결과 표의 비고 앞에 [시연]이 붙는다. 보호자 웹(3010)이 떠 있어야 하고,
#           그림은 tool/demo_snaps.py 가 시뮬레이터 화면 그대로 .superpowers/demo/screens/ 에 찍는다(실행마다 비우고 다시)
#   manual  스크립트가 돌리지 않는다. 까닭은 표의 넷째 칸, 실행법은 그 흐름 파일의 머리
#   pending 사용자의 결정을 기다린다(되살릴지 걷어낼지) — 돌리지 않는다
#
# 손으로 돌린 흐름이 통과했으면 표에 적는다(다음 전체 실행은 상태만 '손으로 돌린다'로 되돌리고
# 마지막 통과·커밋·걸린 시간은 남긴다):
#   python3 tool/flow_results.py integration_test/flow_results.md <이름> 통과 <통과한 확인 수> <걸린 초> <커밋> ""
#
# 로그와 스크린샷은 build/flow-run/<이름>/ 에 남는다(git 이 보지 않는다). 링크·토큰·전화번호가
# 들 수 있으니 로그를 그대로 옮겨 적지 않는다.
set -uo pipefail

APP="$(cd "$(dirname "$0")/.." && pwd)"
INFRA="$APP/../infra"
OUT="$APP/build/flow-run"
RESULTS="$APP/integration_test/flow_results.md"
BUNDLE="com.chagocnote.app"
LIMIT_SECONDS="${LIMIT_SECONDS:-900}" # 흐름 하나가 이보다 오래 걸리면 멈춘 것으로 본다(멈춘 단계를 비고에 남긴다)

# 이름 | 준비 스크립트(tool/prepare_<이것>_flow.sh) | 종류 | manual·pending 의 까닭
FLOWS="
archive|archive|auto|
consent|consent|auto|
demo_walkthrough|demo|demo|
dictation|record|manual|음성 인식 권한을 시뮬레이터의 권한 DB(TCC.db)에 직접 넣어야 한다
draft|visit|auto|
error|record|auto|
forms|forms|auto|
guardian_link|guardian|auto|
intake|intake|auto|
notification|notification|auto|
photo|record|photos|
program|program|auto|
record|record|auto|
repeat|repeat|auto|
report|report|web|
resting|resting|auto|
revisit|revisit|auto|
sales_tab|sales|sales|
search|search|auto|
training|training|auto|
training_settings|training_settings|auto|
video|record|video|
visit_checks|visit_checks|auto|
visit|visit|auto|
"

DEVICE="${DEVICE:-$(xcrun simctl list devices booted | grep -oE '[0-9A-F]{8}-[0-9A-F-]{27}' | head -1)}"
if [ -z "$DEVICE" ]; then echo "켜져 있는 iOS 시뮬레이터가 없다" >&2; exit 2; fi
if ! curl -s -o /dev/null --max-time 5 http://127.0.0.1:8080/; then
  echo "게이트웨이(8080)가 답하지 않는다 — infra/ 에서 docker compose up -d" >&2; exit 2
fi

commit="$(git -C "$APP" rev-parse --short=8 HEAD)"
if [ -n "$(git -C "$APP" status --porcelain -- . ':!integration_test/flow_results.md')" ]; then commit="$commit+고침"; fi

record() { # 이름 상태 확인수 초 비고
  python3 "$APP/tool/flow_results.py" "$RESULTS" "$1" "$2" "$3" "$4" "$commit" "$5"
}

run_one() { # 이름 준비 종류
  local name="$1" prep="$2" kind="$3" dir="$OUT/$1" defines extra="" started=$SECONDS watcher="" tag=""
  mkdir -p "$dir"; rm -f "$dir"/*.log "$dir/drive.done"
  [ "$kind" = demo ] && tag="[시연] "
  if { [ "$kind" = web ] || [ "$kind" = demo ]; } && ! curl -s -o /dev/null --max-time 5 http://127.0.0.1:3010/; then
    record "$name" "실패" "-" 0 "${tag}보호자 웹(3010)이 떠 있지 않다"; return 1
  fi
  defines="$(cd "$INFRA" && bash "$APP/tool/prepare_${prep}_flow.sh" 2>"$dir/prepare.log" | tail -1)"
  case "$defines" in
    --dart-define=*) ;;
    *) record "$name" "실패" "-" $((SECONDS - started)) "${tag}준비 스크립트가 끝나지 않았다"; return 1 ;;
  esac
  if [ "$kind" = demo ]; then # 흐름이 찍는 SNAP 줄을 따라 시뮬레이터 화면을 찍는다(끝나면 보호자 웹도)
    python3 "$APP/tool/demo_snaps.py" "$dir/drive.log" "$APP/../.superpowers/demo/screens" "$DEVICE" \
      "$APP/../web/test-results/demo-shop.json" "$dir/drive.done" >"$dir/snaps.log" 2>&1 &
    watcher=$!
  fi
  case "$kind" in
    photos) xcrun simctl privacy "$DEVICE" grant photos-add "$BUNDLE" ;;
    video) extra="--dart-define=VIDEO_ASSETS=$APP/integration_test/assets" ;;
    sales) [ "$(date +%d)" = "01" ] && extra="--dart-define=BACK=1" ;;
  esac
  # shellcheck disable=SC2086 — 준비의 --dart-define 들은 낱말로 갈라 넘긴다.
  # --no-pub: 흐름은 로컬 서버만 쓴다. 패키지 확인(pub.dev)은 인터넷이 끊기면 실패해 흐름을 돌리지도 못한다.
  (cd "$APP" && SHOTS_DIR="$dir/shots" flutter drive --no-pub --driver=test_driver/integration_test.dart \
    --target="integration_test/${name}_flow_test.dart" -d "$DEVICE" \
    --dart-define=APP_ENV=dev --dart-define=API_BASE_URL=http://127.0.0.1:8080 \
    $defines $extra ${FLOW_DEFINES:-} >"$dir/drive.log" 2>&1) &
  local pid=$! code
  while kill -0 "$pid" 2>/dev/null; do
    if [ $((SECONDS - started)) -gt "$LIMIT_SECONDS" ]; then
      pkill -P "$pid" 2>/dev/null; kill "$pid" 2>/dev/null
      [ -n "$watcher" ] && { touch "$dir/drive.done"; wait "$watcher"; }
      # 어느 단계에서 멈췄는지 남긴다 — 단계의 번호·이름과 NOTE 의 수뿐이다(tool/flow_stall.py).
      record "$name" "실패" "-" $((SECONDS - started)) "${tag}${LIMIT_SECONDS}초 안에 끝나지 않았다 — $(python3 "$APP/tool/flow_stall.py" "$dir/drive.log")"; return 1
    fi
    sleep 2
  done
  wait "$pid"; code=$?
  [ -n "$watcher" ] && { touch "$dir/drive.done"; wait "$watcher"; }
  local took=$((SECONDS - started)) pass fail
  pass="$(grep -cE 'flutter: (RESULT )?PASS ' "$dir/drive.log")"
  fail="$(grep -cE 'flutter: ((RESULT )?FAIL |STEP [^ ]+ 실패:)' "$dir/drive.log")"
  if [ "$code" -eq 0 ] && [ "$fail" -eq 0 ] && [ "$pass" -gt 0 ]; then
    record "$name" "통과" "$pass" "$took" "${tag:+${tag}보여 드릴 순서를 따라간다, 그림은 .superpowers/demo/screens/}"; return 0
  fi
  # 실패한 단계의 번호만 적는다(문구에는 화면의 글이 들 수 있다).
  local steps
  steps="$(grep -oE 'flutter: (RESULT )?FAIL [^ ]+' "$dir/drive.log" | awk '{print $NF}' | tr -d '\r' | sort -u | tr '\n' ' ')"
  if [ -n "$steps" ]; then
    record "$name" "실패" "$pass" "$took" "${tag}실패한 확인: $steps"
  else
    record "$name" "실패" "$pass" "$took" "${tag}끝까지 돌지 못했다(로그 build/flow-run/$name/drive.log)"
  fi
  return 1
}

wanted=" $* "
total_started=$SECONDS; failed=0; ran=0
while IFS="|" read -r name prep kind why <&3; do # 목록은 3번으로 읽는다 — 안에서 부르는 명령(docker·flutter)이 표준 입력을 먹는다
  [ -z "$name" ] && continue
  if [ $# -gt 0 ]; then case "$wanted" in *" $name "*) ;; *) continue ;; esac; fi
  case "$kind" in
    manual) [ $# -eq 0 ] && { record "$name" "손으로 돌린다" "" "" "$why"; echo "· $name — 손으로 돌린다"; continue; }
            echo "· $name — 손으로 돌린다($why)"; continue ;;
    demo) [ $# -eq 0 ] && continue ;;
    pending) record "$name" "결정을 기다린다" "" "" "$why"; echo "· $name — 결정을 기다린다"; continue ;;
  esac
  printf '· %s … ' "$name"
  if run_one "$name" "$prep" "$kind"; then echo "통과"; else echo "실패"; failed=$((failed + 1)); fi
  ran=$((ran + 1))
done 3<<<"$FLOWS"

echo "돌린 흐름 ${ran}개, 실패 ${failed}개, 걸린 시간 $(( (SECONDS - total_started) / 60 ))분 $(( (SECONDS - total_started) % 60 ))초 — 결과 표 integration_test/flow_results.md"
[ "$failed" -eq 0 ]
