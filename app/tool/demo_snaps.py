#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""보여 드리기 흐름(integration_test/demo_walkthrough_flow_test.dart)의 스크린샷을 시뮬레이터 화면 그대로 찍는다.

run_flows.sh 가 flutter drive 옆에서 돌린다. 흐름이 찍은 줄을 따라간다:
  flutter: SNAP <이름>   → 그 자리에서 `xcrun simctl io <기기> screenshot <폴더>/<이름>.png`
                           (공유 시트처럼 앱 밖에서 그리는 것까지 찍힌다 — 흐름 안의 스크린샷은 앱의 그림뿐이다)
  flutter: WEB <이름>    → 흐름이 끝난 뒤 오늘 시작한 아이(초코)의 알림장을 시뮬레이터의 Safari 로 열어 찍는다
                           (보호자가 받는 모습. 흐름 도중에 Safari 로 넘어가면 앱이 뒤로 가 흐름이 멈춘다)
<끝 표시 파일>이 생기면 남은 줄을 마저 읽고 웹을 찍은 뒤 끝난다.

    python3 tool/demo_snaps.py <drive.log> <그림 폴더> <기기 UDID> <demo-shop.json> <끝 표시 파일>

알림장 주소(토큰)는 화면에 찍지 않는다 — demo-shop.json 의 사장 로그인으로 방문 상세를 읽어 그 자리에서 연다.
"""
import json
import os
import re
import subprocess
import sys
import time
import urllib.request

BASE = "http://127.0.0.1:8080"


def call(method, path, token=None, body=None):
    headers = {"Content-Type": "application/json"}
    if token:
        headers["Authorization"] = "Bearer " + token
    data = json.dumps(body).encode() if body is not None else None
    req = urllib.request.Request(BASE + path, data=data, method=method, headers=headers)
    with urllib.request.urlopen(req, timeout=20) as res:
        return json.loads(res.read() or b"null")


def screenshot(device, path):
    subprocess.run(["xcrun", "simctl", "io", device, "screenshot", path],
                   stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, check=False)


def main():
    log, out, device, demo_json, done = sys.argv[1:6]
    os.makedirs(out, exist_ok=True)
    for name in os.listdir(out):
        if name.endswith(".png"):
            os.remove(os.path.join(out, name))
    webs, taken, pos = [], 0, 0
    while True:
        finished = os.path.exists(done)
        if os.path.exists(log):
            with open(log, encoding="utf-8", errors="replace") as f:
                f.seek(pos)
                chunk = f.read()
                pos = f.tell()
            for m in re.finditer(r"flutter: (SNAP|WEB) ([\w-]+)", chunk):
                if m.group(1) == "SNAP":
                    screenshot(device, os.path.join(out, m.group(2) + ".png"))
                    taken += 1
                else:
                    webs.append(m.group(2))
        if finished:
            break
        time.sleep(0.3)
    if webs:
        demo = json.load(open(demo_json, encoding="utf-8"))
        token = call("POST", "/v1/auth/social", None, {"provider": "dev", "token": demo["ownerLogin"]})["access_token"]
        detail = call("GET", "/v1/shops/%d/visits/%d" % (demo["shopId"], demo["seniorVisit"]), token)
        url = (detail.get("report") or {}).get("url")
        for name in webs:
            if not url:
                print("웹 %s — 보낸 알림장이 없어 찍지 않았다" % name)
                continue
            subprocess.run(["xcrun", "simctl", "openurl", device, url], check=False,
                           stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
            time.sleep(7)
            screenshot(device, os.path.join(out, name + ".png"))
            taken += 1
        subprocess.run(["xcrun", "simctl", "terminate", device, "com.apple.mobilesafari"],
                       stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, check=False)
    print("시뮬레이터 화면 %d장 — %s" % (taken, out))


if __name__ == "__main__":
    main()
