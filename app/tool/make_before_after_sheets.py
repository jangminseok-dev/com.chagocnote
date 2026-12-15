#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""고치기 전·후의 그림을 항목마다 나란히 놓은 모음 그림을 만든다 — 그림을 보고 병합을 정하기 쉽게.

  사용(app/ 에서): /usr/bin/python3 tool/make_before_after_sheets.py   (Pillow 가 든 python 으로)

읽는 곳(있는 것만 — 없는 짝은 빼고 만든다):
  app/build/screens/before/…   고치기 전에 찍어 옮겨 둔 그림(demo·scale·web)
  app/build/screens/after/…    고친 뒤에 찍어 옮겨 둔 그림
  git:<커밋>:<저장소 경로>       그 커밋의 화면 비교 이미지(골든) — 커밋마다 다시 만들어 변화가 섞이지 않는다
쓰는 곳: app/build/screens/sheets/fix-<번호>-<이름>.png (gitignore 안). 저장소에 넣지 않는다.

묶음이 바뀌면 아래 FIXES 표만 고친다. 자르기(crop)는 (왼쪽, 위, 오른쪽, 아래) 픽셀이고 음수는 끝에서 센다.
전과 후의 굴린 자리가 다르면 자르기를 [전의 자르기, 후의 자르기] 로 따로 준다.
"""
import io
import os
import subprocess
import sys

try:
    from PIL import Image, ImageDraw, ImageFont
except ImportError:
    sys.exit("Pillow 가 없다 — /usr/bin/python3 로 돌리거나 python3 -m pip install --user Pillow.")

APP = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ROOT = os.path.dirname(APP)
SCREENS = os.path.join(APP, "build", "screens")
OUT = os.path.join(SCREENS, "sheets")
TILE, GAP, PAIR_GAP, PAD, CAPTION, LABEL, TITLE, PER_ROW = 380, 8, 36, 32, 40, 30, 110, 3
GOLDENS = "app/test/features/visit/screens/goldens/"


def font(size):
    for path in ("/System/Library/Fonts/AppleSDGothicNeo.ttc", "/System/Library/Fonts/Supplemental/AppleGothic.ttf"):
        if os.path.exists(path):
            return ImageFont.truetype(path, size)
    return ImageFont.load_default()


def load(source):
    """`git:<커밋>:<경로>` 또는 build/screens 아래의 경로. 없으면 None."""
    if source.startswith("git:"):
        _, ref, path = source.split(":", 2)
        shown = subprocess.run(["git", "show", f"{ref}:{path}"], cwd=ROOT, capture_output=True)
        return Image.open(io.BytesIO(shown.stdout)).convert("RGB") if shown.returncode == 0 else None
    path = os.path.join(SCREENS, source)
    return Image.open(path).convert("RGB") if os.path.exists(path) else None


def tile(image, crop):
    if crop is not None:
        left, top, right, bottom = crop
        width, height = image.size
        box = [left, top, right, bottom]
        for i, limit in enumerate((width, height, width, height)):
            if box[i] < 0 or (box[i] == 0 and i >= 2):
                box[i] += limit
        image = image.crop(tuple(box))
    return image.resize((TILE, max(1, round(image.height * TILE / image.width))), Image.LANCZOS)


def sheet(name, title, note, pairs):
    """pairs: [(설명, 전, 후, 자르기 또는 None 또는 [전의 자르기, 후의 자르기])]."""
    rows, made = [], []
    for caption, before, after, crop in pairs:
        a, b = load(before), load(after)
        if a is None or b is None:
            print(f"  빠짐 — {caption} ({'전' if a is None else '후'} 그림이 없다)")
            continue
        crop_a, crop_b = crop if isinstance(crop, list) else (crop, crop)
        made.append((caption, tile(a, crop_a), tile(b, crop_b)))
    if not made:
        return None
    for i in range(0, len(made), PER_ROW):
        rows.append(made[i:i + PER_ROW])
    pair_width = TILE * 2 + GAP
    width = PAD * 2 + pair_width * min(PER_ROW, len(made)) + PAIR_GAP * (min(PER_ROW, len(made)) - 1)
    heights = [max(max(a.height, b.height) for _, a, b in row) for row in rows]
    height = TITLE + sum(CAPTION + LABEL + h + PAD for h in heights)
    out = Image.new("RGB", (width, height), "white")
    draw = ImageDraw.Draw(out)
    draw.text((PAD, 20), title, fill=(20, 20, 20), font=font(30))
    draw.text((PAD, 64), note, fill=(90, 90, 90), font=font(20))
    y = TITLE
    for row, row_height in zip(rows, heights):
        for i, (caption, a, b) in enumerate(row):
            x = PAD + i * (pair_width + PAIR_GAP)
            draw.text((x, y + 6), caption, fill=(20, 20, 20), font=font(22))
            for j, (label, image) in enumerate((("전", a), ("후", b))):
                tx = x + j * (TILE + GAP)
                draw.text((tx, y + CAPTION + 2), label, fill=(150, 30, 30) if j == 0 else (20, 110, 60), font=font(20))
                out.paste(image, (tx, y + CAPTION + LABEL))
                draw.rectangle(
                    [tx - 1, y + CAPTION + LABEL - 1, tx + TILE, y + CAPTION + LABEL + image.height],
                    outline=(205, 205, 205),
                )
        y += CAPTION + LABEL + row_height + PAD
    os.makedirs(OUT, exist_ok=True)
    path = os.path.join(OUT, name + ".png")
    out.save(path)
    return path


SCALE = [("1-day", "하루 목록"), ("2-visit-detail", "방문 상세"), ("3-record", "기록"),
         ("4-register-visit", "예약 등록 ②"), ("5-pet-detail", "반려동물 상세")]
# 시뮬레이터 그림(1206×2622)의 아래쪽 절반.
BOTTOM = (0, 1180, 0, 0)

FIXES = [
    ("fix-1-text-color", "1. 작은 글자의 회색 — #8D8D8D → #6B6B6B",
     "같은 다섯 화면을 색만 바꾼 커밋 앞뒤로 찍었다(글자 배율 1.0). 자리·줄바꿈은 그대로다.",
     [(label, f"before/scale/{key}-x1.0.png", f"after/1-scale/{key}-x1.0.png", None) for key, label in SCALE]),
    ("fix-2-amounts", "2. 금액을 적는 칸의 천 단위 쉼표",
     "위 둘은 화면 비교 이미지(이 커밋의 앞뒤), 아래 둘은 시뮬레이터(뒤 그림에는 다른 항목의 변화도 들어 있다).",
     [("기록 화면 — 메뉴별 금액·총액", f"git:8b0d84e5:{GOLDENS}record_screen.png", f"git:144921a5:{GOLDENS}record_screen.png", (0, 420, 0, 640)),
      ("하루 마무리 — 총액", f"git:8b0d84e5:{GOLDENS}wrap_up_unpaid.png", f"git:144921a5:{GOLDENS}wrap_up_unpaid.png", (0, 130, 0, 420)),
      ("시뮬레이터 — 기록 화면", "before/demo/26-record-amounts.png", "after/demo/26-record-amounts.png", [(0, 1280, 0, 2480), (0, 440, 0, 1640)]),
      ("시뮬레이터 — 하루 마무리에 1234567 을 적음", "before/demo/27-wrap-up-total.png", "after/demo/27-wrap-up-total.png", (0, 300, 0, 1500))]),
    ("fix-3-word-wrap", "3. 긴 상태 글의 줄바꿈",
     "하루 목록: \"알림장 보냄\"이 통째로 넘어간다. 방문 상세: 칩이 아랫줄로 가고 품종·몸무게는 한 줄이다.",
     [("하루 목록 — 화면 비교 이미지", f"git:144921a5:{GOLDENS}day_list_remaining.png", f"git:625588cc:{GOLDENS}day_list_remaining.png", (0, 220, 0, 420)),
      ("하루 목록 — 시뮬레이터", "before/demo/04-day.png", "after/demo/04-day.png", (0, 560, 0, 1500)),
      ("방문 상세의 이름 카드 — 시뮬레이터", "before/demo/05-visit-done.png", "after/demo/05-visit-done.png", (0, 360, 0, 1120))]),
    ("fix-4-list-end", "4. 끝까지 굴렸을 때 + 버튼과 탭 띠",
     "화면의 아래쪽 절반. 피드와 고객 목록은 마지막 카드가 + 버튼 위로 올라온다. 달력·매출·하루 목록은 고치지 않았다.",
     [("피드", "before/demo/21-end-feed.png", "after/demo/21-end-feed.png", BOTTOM),
      ("고객 목록", "before/demo/23-end-customers.png", "after/demo/23-end-customers.png", BOTTOM),
      ("달력", "before/demo/22-end-calendar.png", "after/demo/22-end-calendar.png", BOTTOM),
      ("매출", "before/demo/24-end-sales.png", "after/demo/24-end-sales.png", BOTTOM),
      ("하루 목록", "before/demo/25-end-day.png", "after/demo/25-end-day.png", BOTTOM)]),
    ("fix-5-text-scale", "5. 기기의 글자를 가장 크게(2.0배) 했을 때",
     "전: 2.0배를 그대로 따라가 줄과 버튼이 넘친다. 후: 1.3배까지만 따라간다(1.3배의 그림과 같다).",
     [(label, f"before/scale/{key}-x2.0.png", f"after/5-scale/{key}-x2.0.png", None) for key, label in SCALE]),
    ("fix-6-web", "6. 보호자 웹",
     "저장 버튼·체크 칸은 아이폰(WebKit)이 Pixel 7 과 같은 모양이 된다. 제목은 낱말이 홀로 남지 않는다.",
     [("사진 모아 보기 — 아이폰", "before/web/iphone/7-me-photos.png", "after/web/iphone/7-me-photos.png", (0, 620, 0, 1280)),
      ("사진 모아 보기 — Pixel 7", "before/web/pixel7/7-me-photos.png", "after/web/pixel7/7-me-photos.png", (0, 540, 0, 1150)),
      ("가족 초대의 제목 — 아이폰", "before/web/iphone/8-family-invite.png", "after/web/iphone/8-family-invite.png", (0, 100, 0, 1100)),
      ("가족 초대의 제목 — Pixel 7", "before/web/pixel7/8-family-invite.png", "after/web/pixel7/8-family-invite.png", (0, 100, 0, 1020)),
      ("동의서의 체크 칸 — 아이폰", "before/web/iphone/2-form-consent.png", "after/web/iphone/2-form-consent.png", (0, -900, 0, -200)),
      ("동의서의 체크 칸 — Pixel 7", "before/web/pixel7/2-form-consent.png", "after/web/pixel7/2-form-consent.png", (0, -820, 0, -180))]),
]

if __name__ == "__main__":
    for name, title, note, pairs in FIXES:
        made = sheet(name, title, note, pairs)
        print(made if made else f"{name}: 그림이 없어 만들지 않았다")
