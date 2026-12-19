#!/usr/bin/env bash
# 사장님께 보여 드리기를 끝낸다 — tool/demo_start.sh 가 띄운 것만 끈다(띄우기 전에 떠 있던 것은 그대로 둔다).
# 앱을 닫고, build/demo/started 에 적힌 것(시뮬레이터·Device Hub·개발 스택)을 끈다.
# 개발 스택은 docker compose stop 이다 — 컨테이너와 볼륨(개발 DB)은 그대로 남는다. 시연 매장도 지우지 않는다.
set -uo pipefail
APP="$(cd "$(dirname "$0")/.." && pwd)"
INFRA="$APP/../infra"
STATE="$APP/build/demo"
DEVICE="${DEVICE:-AC8420F3-7863-45AD-B110-47730C313850}"
started="$(cat "$STATE/started" 2>/dev/null || true)"

xcrun simctl terminate "$DEVICE" com.chagocnote.app 2>/dev/null && echo "앱을 닫았다"
case "$started" in *simulator*) xcrun simctl shutdown "$DEVICE" && echo "시뮬레이터를 껐다" ;; esac
case "$started" in *devicehub*) pkill -x DeviceHub && echo "Device Hub 를 닫았다" ;; esac
case "$started" in
  *compose*) (cd "$INFRA" && docker compose stop >/dev/null 2>&1) && echo "개발 스택을 멈췄다(docker compose stop)" ;;
  *) echo "개발 스택은 띄우기 전부터 떠 있어서 그대로 둔다" ;;
esac
rm -f "$STATE/started"
