#!/usr/bin/env bash
# 사장님께 보여 드리기 — 개발 스택(보호자 웹 포함)과 아이폰 시뮬레이터를 띄우고, 시연 매장을 새로 만들어
# 그 사장으로 로그인한 앱을 연다. 끌 때는 tool/demo_stop.sh.
#
#   app/tool/demo_start.sh                      # 그린 그림으로
#   app/tool/demo_start.sh --photos <폴더>      # 그 폴더의 사진으로(저장소 밖에 둔다 — seed_demo_shop.py 의 머리)
#   DEVICE=<시뮬레이터 UDID> app/tool/demo_start.sh
#
# 하는 일: ① infra 의 docker compose up -d 와 게이트웨이(8080)·보호자 웹(3010)이 답할 때까지 기다리기
# ② 시뮬레이터 켜기와 Device Hub 열기 ③ 시연 매장 만들기(tool/seed_demo_shop.py — 실행마다 새 매장)와
# 오늘 시작할 아이의 전·후 사진 두 장을 시뮬레이터 앨범에 넣기 ④ 앱 빌드 ⑤ 로그인(integration_test/demo_login_test.dart
# — 세션이 키체인에 남는다) ⑥ 빌드한 앱을 깔고 마이크·사진 권한을 준 뒤 열기.
# 띄우기 전에 떠 있지 않던 것만 build/demo/started 에 적는다 — demo_stop.sh 는 그것만 끈다.
# 알림장·서류 주소(토큰)는 화면에 찍지 않고 web/test-results/demo-shop.json 에만 있다.
set -euo pipefail
APP="$(cd "$(dirname "$0")/.." && pwd)"
ROOT="$(cd "$APP/.." && pwd)"
INFRA="$ROOT/infra"
STATE="$APP/build/demo"
DEVICE="${DEVICE:-AC8420F3-7863-45AD-B110-47730C313850}" # iPhone 17
BUNDLE="com.chagocnote.app"
DEFINES=(--dart-define=APP_ENV=dev --dart-define=API_BASE_URL=http://127.0.0.1:8080)
started=$SECONDS
mkdir -p "$STATE"; : > "$STATE/started"
say() { printf '%3d초  %s\n' $((SECONDS - started)) "$1"; }
wait_http() { # 주소 초
  local end=$((SECONDS + $2))
  until curl -s -o /dev/null --max-time 3 -f "$1"; do
    [ $SECONDS -gt $end ] && { echo "$1 이 ${2}초 안에 답하지 않았다 — docker compose logs 로 본다" >&2; exit 1; }
    sleep 2
  done
}

# ① 개발 스택
if [ -z "$(cd "$INFRA" && docker compose ps --status running -q gateway web 2>/dev/null)" ]; then echo compose >> "$STATE/started"; fi
(cd "$INFRA" && docker compose up -d >/dev/null 2>&1)
wait_http http://127.0.0.1:8080/health 180
wait_http http://127.0.0.1:3010/login 180
say "개발 서버(8080)와 보호자 웹(3010)이 떴다"

# ② 시뮬레이터
if ! xcrun simctl list devices | grep "$DEVICE" | grep -q Booted; then
  xcrun simctl boot "$DEVICE"; echo simulator >> "$STATE/started"
fi
xcrun simctl bootstatus "$DEVICE" >/dev/null
pgrep -q -x DeviceHub || echo devicehub >> "$STATE/started"
open -a /Applications/Xcode.app/Contents/Applications/DeviceHub.app
say "시뮬레이터가 켜졌다"

# ③ 시연 매장 — 그림을 그리려면 Pillow 가 든 python 이 있어야 한다(맥의 기본 것에는 있다)
PY=python3; "$PY" -c 'import PIL' 2>/dev/null || PY=/usr/bin/python3
rm -rf "$STATE/album"
seeded="$(cd "$ROOT" && "$PY" app/tool/seed_demo_shop.py --album "$STATE/album" "$@")"
echo "$seeded" | sed '$d' | grep -v '^링크 파일'
echo "$seeded" | tail -1 > "$STATE/defines"
xcrun simctl addmedia "$DEVICE" "$STATE"/album/*.jpg
say "시연 매장을 만들고 사진 두 장을 앨범에 넣었다"

# ④ 앱 빌드 — 로그인 뒤에 깔 것
cd "$APP"
flutter build ios --simulator --debug --no-pub "${DEFINES[@]}" > "$STATE/build.log" 2>&1 \
  || { tail -20 "$STATE/build.log"; echo "앱 빌드 실패 — $STATE/build.log" >&2; exit 1; }
# 다음의 flutter drive 가 같은 자리(build/ios/iphonesimulator)에 흐름용 앱을 빌드해 덮는다 — 따로 옮겨 둔다.
rm -rf "$STATE/Runner.app"; cp -R build/ios/iphonesimulator/Runner.app "$STATE/Runner.app"
say "앱을 빌드했다"

# ⑤ 로그인 — 흐름으로 개발용 로그인을 한 번 한다. 세션은 키체인에 남는다.
# shellcheck disable=SC2046
flutter drive --no-pub --driver=test_driver/integration_test.dart --target=integration_test/demo_login_test.dart \
  -d "$DEVICE" "${DEFINES[@]}" $(cat "$STATE/defines") > "$STATE/login.log" 2>&1 \
  || { grep -E "flutter: |Error" "$STATE/login.log" | tail -10; echo "로그인 실패 — $STATE/login.log" >&2; exit 1; }
say "시연 매장의 사장으로 로그인했다"

# ⑥ 앱을 깔고 권한을 준 뒤 연다(권한은 앱이 돌기 전에 준다 — 도는 중에 주면 시뮬레이터가 앱을 끈다)
xcrun simctl install "$DEVICE" "$STATE/Runner.app"
xcrun simctl privacy "$DEVICE" grant microphone "$BUNDLE"
xcrun simctl privacy "$DEVICE" grant photos "$BUNDLE"
xcrun simctl launch "$DEVICE" "$BUNDLE" >/dev/null
say "앱을 열었다 — 끝. 끌 때는 app/tool/demo_stop.sh"
