#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""찍어 둔 그림을 화면별로 묶어 모음 그림으로 만든다 — 다른 곳에 붙여 검토받기 쉽게.

  사용(app/ 에서): python3 tool/make_screen_sheets.py

읽는 곳(있는 것만):
  web/test-results/screens/{pixel7,iphone}/   pnpm screens (보호자 웹의 화면 여덟, 두 기기)
  app/build/screens/scale/                    tool/shoot_text_scales.sh (다섯 화면, 글자 배율 셋)
  app/build/screens/demo/                     tool/shoot_demo_screens.sh (시연용 매장의 앱 화면)
쓰는 곳: app/build/screens/sheets/ (gitignore 안). 저장소에 넣지 않는다.
"""
import glob
import os
import sys

try:
    from PIL import Image, ImageDraw, ImageFont
except ImportError:
    sys.exit("Pillow 가 없다(python3 -m pip install --user Pillow).")

APP = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
WEB = os.path.join(os.path.dirname(APP), "web", "test-results", "screens")
OUT = os.path.join(APP, "build", "screens", "sheets")
TILE, GAP, PAD, CAPTION, TITLE = 420, 24, 32, 44, 72


def font(size):
    for path in ("/System/Library/Fonts/AppleSDGothicNeo.ttc", "/System/Library/Fonts/Supplemental/AppleGothic.ttf"):
        if os.path.exists(path):
            return ImageFont.truetype(path, size)
    return ImageFont.load_default()


def sheet(name, title, tiles):
    """tiles: [(설명, 파일)] — 없는 파일은 뺀다. 하나도 없으면 만들지 않는다."""
    tiles = [(c, f) for c, f in tiles if os.path.exists(f)]
    if not tiles:
        return None
    images = []
    for caption, path in tiles:
        img = Image.open(path).convert("RGB")
        images.append((caption, img.resize((TILE, max(1, round(img.height * TILE / img.width))), Image.LANCZOS)))
    height = max(img.height for _, img in images)
    width = PAD * 2 + TILE * len(images) + GAP * (len(images) - 1)
    out = Image.new("RGB", (width, TITLE + CAPTION + height + PAD), "white")
    draw = ImageDraw.Draw(out)
    draw.text((PAD, 22), title, fill=(20, 20, 20), font=font(30))
    for i, (caption, img) in enumerate(images):
        x = PAD + i * (TILE + GAP)
        draw.text((x, TITLE + 6), caption, fill=(90, 90, 90), font=font(22))
        out.paste(img, (x, TITLE + CAPTION))
        draw.rectangle([x - 1, TITLE + CAPTION - 1, x + TILE, TITLE + CAPTION + img.height], outline=(210, 210, 210))
    os.makedirs(OUT, exist_ok=True)
    path = os.path.join(OUT, name + ".png")
    out.save(path)
    return path


WEB_SCREENS = [
    ("1-report", "알림장"), ("2-form-consent", "서류(동의서)"), ("3-login", "로그인"), ("4-me", "내 기록"),
    ("5-me-list", "지난 알림장 목록"), ("6-me-report", "지난 알림장 한 장"), ("7-me-photos", "사진 모아 보기"),
    ("8-family-invite", "가족 초대"),
]
SCALE_SCREENS = [
    ("1-day", "하루 목록"), ("2-visit-detail", "방문 상세"), ("3-record", "기록"),
    ("4-register-visit", "예약 등록 ②"), ("5-pet-detail", "반려동물 상세"),
]
DEMO_GROUPS = [
    ("1-home", "홈 — 피드와 달력", ["01", "02", "03"]),
    ("2-day-visit", "하루 목록과 방문 상세", ["04", "05", "06", "07", "08"]),
    ("3-record-report", "기록 화면과 알림장 미리 보기", ["09", "10", "11"]),
    ("4-customers-pet", "고객 목록과 반려동물 상세", ["12", "13", "14", "15", "16"]),
    ("5-program-sales-revisits", "교육 프로그램 · 매출 탭 · 다시 올 때가 된 아이", ["17", "18", "19", "20"]),
    ("6-ends", "끝까지 굴렸을 때 — + 버튼과 아래 탭 띠", ["21", "22", "23", "24", "25"]),
    ("7-amounts", "금액을 적는 칸", ["26", "27"]),
]


def main():
    made = []
    for key, label in WEB_SCREENS:
        made.append(sheet("web-" + key, "보호자 웹 — " + label, [
            ("Pixel 7 (Chromium)", os.path.join(WEB, "pixel7", key + ".png")),
            ("iPhone 15 (WebKit)", os.path.join(WEB, "iphone", key + ".png")),
        ]))
    for key, label in SCALE_SCREENS:
        made.append(sheet("scale-" + key, "앱 큰 글자 — " + label + " (가짜 서버 · 폰 한 화면)", [
            ("글자 배율 %s" % s, os.path.join(APP, "build", "screens", "scale", "%s-x%s.png" % (key, s)))
            for s in ("1.0", "1.3", "2.0")
        ]))
    demo = os.path.join(APP, "build", "screens", "demo")
    for key, label, numbers in DEMO_GROUPS:
        tiles = []
        for n in numbers:
            for path in sorted(glob.glob(os.path.join(demo, n + "-*.png"))):
                tiles.append((os.path.basename(path)[:-4], path))
        made.append(sheet("demo-" + key, "앱 시연 매장 — " + label + " (시뮬레이터 · 실제 글꼴)", tiles))
    made = [m for m in made if m]
    print("모음 그림 %d장 — %s" % (len(made), OUT))
    for m in made:
        print("  " + os.path.basename(m))


if __name__ == "__main__":
    main()
