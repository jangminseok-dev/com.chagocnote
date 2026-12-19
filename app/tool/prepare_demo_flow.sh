#!/usr/bin/env bash
# 보여 드리기 흐름(demo_walkthrough)의 준비물 — 시연 매장을 새로 만든다(tool/seed_demo_shop.py, 7초 안).
# infra/ 에서 실행(bash ../app/tool/prepare_demo_flow.sh). 개발 스택이 떠 있어야 한다.
# 마지막 줄에 flutter drive 의 --dart-define 들을 찍는다. 알림장 주소(토큰)는 web/test-results/demo-shop.json 에만 있다.
set -euo pipefail
APP="$(cd "$(dirname "$0")/.." && pwd)"
PY=python3; "$PY" -c 'import PIL' 2>/dev/null || PY=/usr/bin/python3
"$PY" "$APP/tool/seed_demo_shop.py" | grep -v '^링크 파일'
