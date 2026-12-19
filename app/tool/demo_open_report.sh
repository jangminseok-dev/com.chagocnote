#!/usr/bin/env bash
# 보여 드리는 자리에서 — 오늘 시작한 아이(초코)의 알림장을 시뮬레이터의 Safari 로 연다(보호자가 받는 모습).
# 알림장을 보낸 뒤에 쓴다. 주소(토큰)는 화면에 찍지 않는다 — demo-shop.json 의 사장 로그인으로 방문을 읽어 바로 연다.
#   app/tool/demo_open_report.sh            # 초코
#   app/tool/demo_open_report.sh 콩이       # 오늘 끝낸 콩이(시연 매장이 미리 보내 둔 것)
set -euo pipefail
APP="$(cd "$(dirname "$0")/.." && pwd)"
DEVICE="${DEVICE:-AC8420F3-7863-45AD-B110-47730C313850}"
python3 - "$APP/../web/test-results/demo-shop.json" "$DEVICE" "${1:-초코}" <<'EOF'
import json, subprocess, sys, urllib.request
demo, device, who = json.load(open(sys.argv[1], encoding="utf-8")), sys.argv[2], sys.argv[3]
def call(method, path, token=None, body=None):
    headers = {"Content-Type": "application/json"}
    if token:
        headers["Authorization"] = "Bearer " + token
    req = urllib.request.Request("http://127.0.0.1:8080" + path, method=method, headers=headers,
                                 data=json.dumps(body).encode() if body is not None else None)
    with urllib.request.urlopen(req, timeout=20) as res:
        return json.loads(res.read() or b"null")
if who == "콩이":
    url = demo["report"]
else:
    token = call("POST", "/v1/auth/social", None, {"provider": "dev", "token": demo["ownerLogin"]})["access_token"]
    url = (call("GET", "/v1/shops/%d/visits/%d" % (demo["shopId"], demo["seniorVisit"]), token).get("report") or {}).get("url")
if not url:
    sys.exit("%s의 알림장이 아직 없다 — 앱에서 [알림장 보내기]를 먼저 누른다" % who)
subprocess.run(["xcrun", "simctl", "openurl", device, url], check=True)
print("%s의 알림장을 시뮬레이터 Safari 로 열었다" % who)
EOF
