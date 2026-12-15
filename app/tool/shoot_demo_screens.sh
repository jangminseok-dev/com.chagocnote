#!/usr/bin/env bash
# 시연용 매장을 새로 만들고(tool/seed_demo_shop.py) 시뮬레이터에서 주요 화면을 찍는다.
# app/ 에서 실행: tool/shoot_demo_screens.sh [기기 ID] [--photos <폴더>]
# 그림은 app/build/screens/demo/ 에 남는다(gitignore 안). 로컬에서만 돌린다 — CI 에 넣지 않는다.
set -euo pipefail
cd "$(dirname "$0")/.."
DEVICE="${1:-AC8420F3-7863-45AD-B110-47730C313850}"
[ $# -gt 0 ] && shift
OUT="$PWD/build/screens/demo"
rm -rf "$OUT"; mkdir -p "$OUT"
# 그림을 그리려면 Pillow 가 든 python 이 있어야 한다 — PATH 의 python3 에 없으면 맥의 기본 것을 쓴다.
PY=python3
"$PY" -c 'import PIL' 2>/dev/null || PY=/usr/bin/python3
seeded="$("$PY" tool/seed_demo_shop.py "$@")"
echo "$seeded" | sed '$d'
# shellcheck disable=SC2086
SHOTS_DIR="$OUT" flutter drive --no-pub --driver=test_driver/integration_test.dart \
  --target=integration_test/demo_screens_flow_test.dart -d "$DEVICE" \
  --dart-define=APP_ENV=dev --dart-define=API_BASE_URL=http://127.0.0.1:8080 \
  $(echo "$seeded" | tail -1) > "$OUT/drive.log" 2>&1 || { grep -E "flutter: (FAIL|STEP)" "$OUT/drive.log" | cut -c1-300; echo "실패 — $OUT/drive.log"; exit 1; }
echo "그림 $(ls "$OUT"/*.png | wc -l | tr -d ' ')장 — $OUT"
