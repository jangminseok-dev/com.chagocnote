#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""고치기 전·후의 그림을 항목마다 나란히 놓은 모음 그림을 만든다 — 그림을 보고 병합을 정하기 쉽게.

  사용(app/ 에서): /usr/bin/python3 tool/make_before_after_sheets.py [fix2]   (Pillow 가 든 python 으로)

읽는 곳(있는 것만 — 없는 짝은 빼고 만든다):
  app/build/screens/before/…   고치기 전에 찍어 옮겨 둔 그림(demo·scale·web)
  app/build/screens/after/…    고친 뒤에 찍어 옮겨 둔 그림
  git:<커밋>:<저장소 경로>       그 커밋의 화면 비교 이미지(골든) — 커밋마다 다시 만들어 변화가 섞이지 않는다
쓰는 곳: app/build/screens/sheets/fix-<번호>-<이름>.png (gitignore 안). 저장소에 넣지 않는다.

묶음이 바뀌면 아래 FIXES 표만 고친다. 자르기(crop)는 (왼쪽, 위, 오른쪽, 아래) 픽셀이고 음수는 끝에서 센다.
전과 후의 굴린 자리가 다르면 자르기를 [전의 자르기, 후의 자르기] 로 따로 준다.
둘보다 많이 나란히 놓으려면(예전 / 전부 진하게 / 갈라서) 전·후 대신 [(이름표, 그림), …] 을 준다 — STEPS 참고.
둘째 묶음의 그림은 build/screens/r2/{before,after}/… 에 있고 모음 그림의 이름은 fix2-<번호>-<이름> 이다.
병합 전에 더한 하나(문진표의 칩 간격)는 r3/after/… 와 fix3-1-… 이다.
그 뒤의 하나(품종·지병의 칩 간격)는 r4/{before,after}/… 와 fix4-1-… 이다.
글 다듬기(2026-12-17)는 r5/{before,after}/… 와 fix5-… 이고, 설정과 오류는 화면 비교 이미지로 견준다.
만든 말 다섯(2026-12-17)은 r6/{before,after}/… 와 fix6-… 이다. flow/ 는 시뮬레이터 흐름이 찍은 그림이다.
값의 배치(2026-12-17)는 r7/{before,after}/… 와 fix7-… 이다(test/features/visit/screens/value_layout_test.dart 를 SHOOT_SCALES 로 찍은 것).
나머지 화면의 값의 배치(2026-12-18)는 r8/{before,after}/… 와 fix8-… 이다(화면마다의 테스트에 있는 layoutShots 를 SHOOT_SCALES 로
찍은 것 — before 는 고치기 전 커밋의 작업 폴더에서 찍었다). r8/overlap-{a,b}/ 는 겹침 표시의 안, r8/web/ 은 보호자 웹의 그림이다.
정한 안 둘(시간표의 겹침 줄, 알림장의 프로그램 줄)은 r9/{before,after,web}/… 와 fix9-… 이다.
시간표의 겹침 글을 줄과 함께 되살린 것(2026-12-18)은 r10/{before,after}/… 와 fix10-… 이다.
반복 예약(⑭-2, 2026-12-18)은 r11/{before,after}/… 와 fix11-… 이다. 새 화면은 전이 없어 후만 놓는다(before 는 main 70dbe49f 의 작업 폴더에서 찍었다).
긴 주기의 안내(2026-12-19)는 r12/{before,after}/… 와 fix12-… 이다(before 는 main dbc824d8 의 작업 폴더에서 찍었다).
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
        return opaque(Image.open(io.BytesIO(shown.stdout))) if shown.returncode == 0 else None
    path = os.path.join(SCREENS, source)
    return opaque(Image.open(path)) if os.path.exists(path) else None


def opaque(image):
    """바탕이 비치는 그림(낱개 위젯의 화면 비교 이미지)은 앱의 바탕색 위에 얹는다 — 검게 보이지 않게."""
    image = image.convert("RGBA")
    ground = Image.new("RGBA", image.size, (245, 245, 245, 255))
    return Image.alpha_composite(ground, image).convert("RGB")


def tile(image, crop):
    if crop is not None:
        left, top, right, bottom = crop
        width, height = image.size
        box = [left, top, right, bottom]
        for i, limit in enumerate((width, height, width, height)):
            if box[i] < 0 or (box[i] == 0 and i >= 2):
                box[i] += limit
        image = image.crop(tuple(box))
    # 작은 그림(낱개 위젯)을 키울 때는 픽셀을 그대로 키운다 — 뭉개지면 테두리의 색을 견줄 수 없다.
    how = Image.NEAREST if image.width * 2 <= TILE else Image.LANCZOS
    return image.resize((TILE, max(1, round(image.height * TILE / image.width))), how)


LABEL_COLORS = [(150, 30, 30), (20, 110, 60), (30, 70, 150)]


def sheet(name, title, note, pairs):
    """pairs: [(설명, 전, 후, 자르기)] 또는 [(설명, [(이름표, 그림), …], 자르기)].

    자르기는 None, 하나(모든 칸에), 또는 칸마다의 목록이다."""
    made = []
    for pair in pairs:
        if len(pair) == 4:
            caption, before, after, crop = pair
            tiles = [("전", before), ("후", after)]
        else:
            caption, tiles, crop = pair
        images = [(label, load(source)) for label, source in tiles]
        missing = [label for label, image in images if image is None]
        if missing:
            print(f"  빠짐 — {caption} ({'·'.join(missing)} 그림이 없다)")
            continue
        crops = crop if isinstance(crop, list) else [crop] * len(images)
        made.append((caption, [(label, tile(image, c)) for (label, image), c in zip(images, crops)]))
    if not made:
        return None
    columns = max(len(tiles) for _, tiles in made)
    per_row = PER_ROW if columns <= 2 else 2
    rows = [made[i:i + per_row] for i in range(0, len(made), per_row)]
    group_width = TILE * columns + GAP * (columns - 1)
    across = min(per_row, len(made))
    width = PAD * 2 + group_width * across + PAIR_GAP * (across - 1)
    heights = [max(image.height for _, tiles in row for _, image in tiles) for row in rows]
    height = TITLE + sum(CAPTION + LABEL + h + PAD for h in heights)
    out = Image.new("RGB", (width, height), "white")
    draw = ImageDraw.Draw(out)
    draw.text((PAD, 20), title, fill=(20, 20, 20), font=font(30))
    draw.text((PAD, 64), note, fill=(90, 90, 90), font=font(20))
    y = TITLE
    for row, row_height in zip(rows, heights):
        for i, (caption, tiles) in enumerate(row):
            x = PAD + i * (group_width + PAIR_GAP)
            draw.text((x, y + 6), caption, fill=(20, 20, 20), font=font(22))
            for j, (label, image) in enumerate(tiles):
                tx = x + j * (TILE + GAP)
                draw.text((tx, y + CAPTION + 2), label, fill=LABEL_COLORS[min(j, len(LABEL_COLORS) - 1)], font=font(20))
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

# ── 둘째 묶음(2026-12-15) ─────────────────────────────────────────────────────────────
R2B, R2A = "r2/before", "r2/after"
TEST = "app/test/"


def steps(path):
    """7번의 셋 — 예전 / 전부 진하게(1번 커밋) / 갈라서(7번 커밋). 화면 비교 이미지는 그 커밋의 것이다."""
    return [("예전 #8D8D8D", f"git:8b0d84e5^:{TEST}{path}"), ("전부 진하게 #6B6B6B", f"git:9237f423^:{TEST}{path}"),
            ("갈라서(글자만 진하게)", f"git:9237f423:{TEST}{path}")]


def web(key, what, crops):
    """[(아이폰 자르기), (Pixel 7 자르기)] — 두 기기의 전·후."""
    return [(f"{what} — {label}", f"{R2B}/web/{device}/{key}.png", f"{R2A}/web/{device}/{key}.png", crop)
            for (device, label), crop in zip((("iphone", "아이폰"), ("pixel7", "Pixel 7")), crops)]


FIXES += [
    ("fix2-1-calendar-end", "둘째 1. 달력을 끝까지 굴렸을 때의 마지막 주",
     "끝 여백이 고른 날 카드의 높이를 따라간다. 전: 마지막 주가 카드 밑에 깔린다. 후: 카드 위로 올라온다.",
     [("달력 — 끝까지 굴림", f"{R2B}/demo/22-end-calendar.png", f"{R2A}/demo/22-end-calendar.png", None),
      ("달력 — 굴리기 전(달라지지 않는다)", f"{R2B}/demo/03-home-calendar.png", f"{R2A}/demo/03-home-calendar.png", None)]),
    ("fix2-2-save-all", "둘째 2. 웹의 [모두 저장] — 알림장과 같은 검은 알약",
     "사진 모아 보기. 누르는 자리의 높이는 54 다. (후 그림에는 3번의 글자 색도 들어 있다.)",
     web("7-me-photos", "사진 모아 보기", [(0, 620, 0, 1280), (0, 540, 0, 1150)])),
    ("fix2-3-web-text-color", "둘째 3. 웹의 작은 글자 색 — #8D8D8D → #6B6B6B",
     "보조 글자(--mute)와 문진표·서명 칸의 안내 글. 큰 장식 영문(Notes 등)과 꺼진 입력 칸은 그대로다. 아이폰 그림.",
     [("내 기록", f"{R2B}/web/iphone/4-me.png", f"{R2A}/web/iphone/4-me.png", None),
      ("지난 알림장(오른쪽 아래 칸은 6번)", f"{R2B}/web/iphone/5-me-list.png", f"{R2A}/web/iphone/5-me-list.png", (0, 0, 0, 1700)),
      ("동의서의 이름·서명 칸", f"{R2B}/web/iphone/2-form-consent.png", f"{R2A}/web/iphone/2-form-consent.png", (0, 2750, 0, 3700)),
      ("문진표의 칸 이름과 안내 글", f"{R2B}/web/iphone/9-intake.png", f"{R2A}/web/iphone/9-intake.png", (0, 300, 0, 1900)),
      ("알림장 한 장", f"{R2B}/web/iphone/6-me-report.png", f"{R2A}/web/iphone/6-me-report.png", (0, 0, 0, 1500)),
      ("로그인", f"{R2B}/web/iphone/3-login.png", f"{R2A}/web/iphone/3-login.png", None)]),
    ("fix2-5-sales-fab", "둘째 5. 매출 탭에서는 + 버튼을 숨긴다",
     "오른쪽 끝의 건수·금액 위에 뜨던 + 가 없다. 다른 탭의 + 는 그대로다. (결제 수단의 금액이 다른 것은 시연 자료가 찍을 때마다 새로 만들어져서다.)",
     [("매출 탭", f"{R2B}/demo/18-sales.png", f"{R2A}/demo/18-sales.png", None),
      ("매출 탭 — 굴린 자리", f"{R2B}/demo/19-sales-more.png", f"{R2A}/demo/19-sales-more.png", None),
      ("매출 탭 — 끝까지 굴림", f"{R2B}/demo/24-end-sales.png", f"{R2A}/demo/24-end-sales.png", None),
      ("화면 비교 이미지", f"git:1ce189b5^:{TEST}features/sales/screens/goldens/sales_month_top.png",
       f"git:1ce189b5:{TEST}features/sales/screens/goldens/sales_month_top.png", None),
      ("캘린더 탭(+ 가 그대로 있다)", f"{R2B}/demo/03-home-calendar.png", f"{R2A}/demo/03-home-calendar.png", BOTTOM)]),
    ("fix2-6-cover-date", "둘째 6. 사진 없는 알림장의 칸 — 알림장 머리와 같은 큰 날짜",
     "지난 알림장 목록. 빈 회색 네모였던 칸에 세리프의 날짜 숫자와 영문 월·요일이 들어간다.",
     web("5-me-list", "지난 알림장", [(0, 1500, 0, 0), (0, 1350, 0, 0)])
     + [("견줄 것 — 알림장 한 장의 머리", f"{R2B}/web/iphone/6-me-report.png", f"{R2A}/web/iphone/6-me-report.png", (0, 0, 0, 1100))]),
    ("fix2-7a-gray-split-screens", "둘째 7. 회색 토큰을 둘로 가른다 — 다섯 화면",
     "글자는 진한 채로, 테두리·점선·줄 끝 화살표·꺼진 버튼·흐린 시간 칸은 예전 회색으로. 셋째 칸에는 그 사이 커밋(금액 쉼표 등)도 들어 있다 — 색만은 7b.",
     [(label, [("예전 #8D8D8D", f"before/scale/{key}-x1.0.png"), ("전부 진하게 #6B6B6B", f"after/1-scale/{key}-x1.0.png"),
               ("갈라서(글자만 진하게)", f"{R2A}/7-scale/{key}-x1.0.png")], None) for key, label in SCALE]),
    ("fix2-7b-gray-split-goldens", "둘째 7. 회색 토큰을 둘로 가른다 — 화면 비교 이미지",
     "그 커밋의 화면 비교 이미지 셋. 가른 커밋에서 색 말고 달라진 것은 없다(23장 모두 밝아진 픽셀뿐, 어두워진 픽셀 0).",
     [("칩의 테두리", steps("design/goldens/app_chip.png"), None),
      ("점선 타일", steps("design/goldens/app_dashed_tile.png"), None),
      ("버튼 — 꺼진 버튼의 글자와 테두리", steps("design/goldens/app_button.png"), None),
      ("방문 상세", steps("features/visit/screens/goldens/visit_detail.png"), None),
      ("교육 프로그램 — 줄 끝 화살표", steps("features/visit/screens/goldens/program_screen.png"), None),
      ("기록 찾기 — 돋보기·화살표", steps("features/search/screens/goldens/search_results.png"), (0, 0, 0, 844)),
      ("교육 기록 설정 — 화살표와 안내 글", steps("features/visit/screens/settings/goldens/training_settings_screen.png"), (0, 0, 0, 844)),
      ("고객 목록 — 검색 칸", steps("features/customer/screens/goldens/customer_list_list.png"), None)]),
    ("fix2-9-intake", "둘째 9. 문진표의 선택 칸·날짜 칸",
     "아이폰에서 브라우저 기본 모양(둥근 회색 선택 칸, 키가 다른 날짜 칸)으로 새던 것을 글자 칸과 같은 모양·높이(45)로 맞췄다.",
     web("9b-intake-year", "태어난 해(선택 칸)", [(0, 2200, 0, 2950), (0, 1900, 0, 2700)])
     + web("9a-intake-date", "생일(날짜 칸)", [(0, 2200, 0, 2950), (0, 1900, 0, 2700)])
     + [("문진표 전체 — 아이폰", f"{R2B}/web/iphone/9-intake.png", f"{R2A}/web/iphone/9-intake.png", None)]),
]

# ── 병합 전에 더한 하나(2026-12-15) — 전은 둘째 묶음의 후, 후는 r3/after ─────────────────────
R3A = "r3/after"
FIXES += [
    ("fix3-1-intake-chip-gap", "문진표의 나이 칩과 그 아래 칸 사이 — 8px",
     "나이 칩을 고르면 나타나는 날짜 칸·선택 칸이 칩에 붙어 있었다. 칩 사이 간격만큼 띄운다.",
     [(f"{what} — {label}", f"{R2A}/web/{device}/{key}.png", f"{R3A}/web/{device}/{key}.png", crop)
      for key, what, crops in (("9a-intake-date", "생일(날짜 칸)", [(0, 2200, 0, 2950), (0, 1900, 0, 2700)]),
                               ("9b-intake-year", "태어난 해(선택 칸)", [(0, 2200, 0, 2950), (0, 1900, 0, 2700)]))
      for (device, label), crop in zip((("iphone", "아이폰"), ("pixel7", "Pixel 7")), crops)]),
]

# ── 품종·지병의 칩 간격(2026-12-17) ─────────────────────────────────────────────
FIXES += [
    ("fix4-1-intake-breed-gap", "문진표의 품종·지병 칩과 그 아래 칸 사이 — 8px",
     "품종 [직접 적기]의 글자 칸이 칩에 붙어 있었다(0px). 지병의 칸은 10px 이었다. 나이 칸과 같은 8px 로 맞춘다.",
     [(f"{what} — {label}", f"r4/before/web/{device}/9c-intake-breed.png", f"r4/after/web/{device}/9c-intake-breed.png", crop)
      for what, crops in (("품종", [(0, 1640, 0, 2400), (0, 1460, 0, 2090)]), ("지병", [(0, 3720, 0, 4440), (0, 3240, 0, 3890)]))
      for (device, label), crop in zip((("iphone", "아이폰"), ("pixel7", "Pixel 7")), crops)]),
]

# ── 글 다듬기(2026-12-17) ─────────────────────────────────────────────────────
COPY = ("b4c5311c", "d90526d4")  # 글을 고치기 전의 main 과 고친 뒤(브랜치는 병합하고 지웠다)
GOLDEN_DIR = "app/test/features/"


def demo(*shots):
    return [(what, f"r5/before/demo/{key}.png", f"r5/after/demo/{key}.png", None) for key, what in shots]


def golden(*shots):
    return [(what, *(f"git:{ref}:{path}" for ref in COPY), None) for path, what in shots]


def site(*shots):
    return [(f"{what} — {label}", f"r5/before/web/{device}/{key}.png", f"r5/after/web/{device}/{key}.png", None)
            for key, what in shots for device, label in (("iphone", "아이폰"), ("pixel7", "Pixel 7"))]


SETTINGS = GOLDEN_DIR + "visit/screens/settings/goldens/"
FIXES += [
    ("fix5-1-daily", "글 다듬기 1. 매일 쓰는 화면 — 달력·하루·방문", "배치는 그대로이고 글만 바뀌었다.",
     demo(("02-home-feed-more", "피드"), ("03-home-calendar", "홈 달력"), ("04-day", "하루 목록"), ("05-visit-done", "끝낸 방문"),
          ("06-visit-done-more", "끝낸 방문 — 아래"), ("07-visit-remaining", "남은 일이 있는 방문"), ("08-visit-in-progress", "미용 중인 방문"), ("27-wrap-up-total", "하루 마무리"))
     + golden((GOLDEN_DIR + "visit/screens/goldens/register_visit_form.png", "예약 등록"))),
    ("fix5-2-record", "글 다듬기 2. 완료 기록과 알림장 보내기", "배치는 그대로이고 글만 바뀌었다.",
     demo(("09-record", "기록"), ("26-record-amounts", "기록 — 금액"), ("10-record-training", "기록 — 교육 부분"), ("11-report-preview", "알림장 미리 보기"))
     + golden((GOLDEN_DIR + "visit/screens/goldens/next_reservation_sheet.png", "완료 뒤의 시트"), (GOLDEN_DIR + "visit/screens/goldens/visit_checks_block.png", "확인할 것"))),
    ("fix5-3-customers", "글 다듬기 3. 고객", "배치는 그대로이고 글만 바뀌었다.",
     demo(("12-customers", "고객 목록"), ("13-pet-basic", "반려동물 — 기본"), ("14-pet-owner", "반려동물 — 보호자"), ("15-pet-records", "반려동물 — 기록"), ("20-revisits", "다시 올 때가 된 아이"))
     + golden((GOLDEN_DIR + "search/screens/goldens/search_results.png", "기록 찾기"), (GOLDEN_DIR + "customer/screens/goldens/register_pet_step.png", "고객 등록"))),
    ("fix5-4-sales-training", "글 다듬기 4. 매출과 교육", "배치는 그대로이고 글만 바뀌었다.",
     demo(("18-sales", "매출"), ("19-sales-more", "매출 — 아래"), ("16-pet-records-training", "반려동물 — 교육 프로그램"), ("17-program", "교육 프로그램"))),
    ("fix5-5-settings", "글 다듬기 5. 설정과 오류", "시연 매장의 그림에 없는 화면이라 화면 비교 이미지로 견준다.",
     golden((SETTINGS + "report_settings.png", "설정 — 알림장"), (SETTINGS + "report_settings_review.png", "설정 — 알림장의 리뷰"), (SETTINGS + "training_settings_screen.png", "설정 — 교육 기록"),
            (SETTINGS + "notification_settings_approved.png", "설정 — 알림톡"), (SETTINGS + "notification_settings_pending.png", "설정 — 알림톡 심사 중"), ("app/test/design/goldens/app_error_banner.png", "인터넷이 끊겼을 때의 띠"))),
    ("fix5-6-web-report", "글 다듬기 6. 보호자 웹 — 알림장과 서류", "배치는 그대로이고 글만 바뀌었다.",
     site(("1-report", "알림장"), ("2-form-consent", "미용 동의서"), ("9-intake", "문진표"))),
    ("fix5-7-web-me", "글 다듬기 7. 보호자 웹 — 로그인한 뒤", "배치는 그대로이고 글만 바뀌었다.",
     site(("4-me", "내 기록"), ("7-me-photos", "사진 모아 보기"), ("8-family-invite", "가족 초대"))),
]


def r6(what, path):
    return (what, f"r6/before/{path}.png", f"r6/after/{path}.png", None)


def named(what, path):
    return (what, f"git:d90526d4:{path}", f"git:184cda70:{path}", None)


FIXES += [
    ("fix6-1-record", "만든 말 1. 기록 화면과 알림장 미리 보기", "케어 메모는 보호자에게 전할 말로.",
     [named("기록 화면", GOLDENS + "record_screen.png"), r6("기록 화면 — 시뮬레이터", "flow/record/02b-record-filled"),
      r6("알림장 미리 보기", "demo/11-report-preview"), named("기록 찾기", GOLDEN_DIR + "search/screens/goldens/search_results.png")]),
    ("fix6-2-web", "만든 말 2. 보호자 알림장(웹)", "매장에서 남긴 말은 매장에서 전하는 말로.",
     [r6("알림장 — 아이폰", "web/iphone/1-report"), r6("알림장 — Pixel 7", "web/pixel7/1-report")]),
    ("fix6-3-kakao", "만든 말 3. 카톡으로 예약 만들기", "화면의 제목만 바뀌었다. 여는 단추는 원래 글 그대로다.",
     [r6("여는 단추", "flow/draft/06a-clipboard-empty"), r6("화면의 제목", "flow/draft/01a-draft")]),
    ("fix6-4-settings", "만든 말 4. 설정", "기록 칸, 미용 기록 칸과 교육 기록 칸, 교육 기록 사용.",
     [named("교육 기록 — 전체", SETTINGS + "training_settings_screen.png"), r6("이름 시트", "flow/training_settings/01b-name-sheet"),
      r6("기록 칸 추가 시트", "flow/training_settings/03a-number-sheet"), r6("교육 기록의 칸", "flow/training_settings/03b-training-fields"),
      r6("미용 기록의 칸", "flow/training_settings/03c-grooming-fields"), named("알림장 설정", SETTINGS + "report_settings.png"),
      named("알림장 설정 — 교육을 모두 끔", SETTINGS + "report_settings_review.png"), r6("메뉴 시트", "menu_sheet")]),
]

SIZES = (("normal", "보통"), ("narrow", "좁은 폰"), ("large", "글자 1.3배"), ("narrow-large", "좁은 폰, 글자 1.3배"))


def sizes(name, what=None, bottom=None, run="r7"):
    """한 화면을 네 크기로 — bottom 은 아래의 빈 바탕을 자르는 자리(왼쪽 위부터의 픽셀)."""
    head = f"{what} — " if what else ""
    return [(head + label, f"{run}/before/{name}-{size}.png", f"{run}/after/{name}-{size}.png",
             bottom and (0, 0, 320 if size.startswith("narrow") else 390, bottom)) for size, label in SIZES]


def due(folder):
    return f"r7/{folder}/value-revisits-due-normal.png"


FIXES += [
    ("fix7-1-day", "값의 배치 1. 하루 목록", "보호자는 이름 옆에 회색, 메뉴는 아랫줄, 상태와 끝낸 일은 오른쪽.", sizes("value-day")),
    ("fix7-2-timeline", "값의 배치 2. 하루 시간표", "칸이 낮으면 표시를 빼고 상태만 남긴다.", sizes("value-day-timeline")),
    ("fix7-3-visit", "값의 배치 3. 방문 상세", "금액과 날짜와 보낸 때는 오른쪽 끝으로.", sizes("value-visit")),
    ("fix7-4-families", "값의 배치 4. 고객 목록의 가족 카드", "끝번호는 점 없이 회색으로, 주의는 오른쪽 끝으로.",
     sizes("value-families-list", "목록") + sizes("value-families-grid", "격자")),
    ("fix7-5-revisits", "값의 배치 5. 다시 올 때가 된 아이", "짧은 상태 둘은 쉼표로. '예상'이 붙는 줄은 아직 그대로다.",
     sizes("value-revisits-due", "지남") + sizes("value-revisits-soon", "곧")),
    ("fix7-7-demo", "값의 배치 7. 시뮬레이터의 실제 화면", "시연 매장을 두 번 따로 만들어 찍어서 자료가 조금 다르다.",
     [(what, f"r6/after/demo/{name}.png", f"r7/after/demo/{name}.png", None)
      for name, what in (("04-day", "하루 목록"), ("05-visit-done", "방문 상세"), ("06-visit-done-more", "방문 상세 — 아래"),
                         ("07-visit-remaining", "방문 상세 — 남은 일"), ("12-customers", "고객 목록"), ("20-revisits", "다시 올 때가 된 아이"))]),
    ("fix7-6-options", "값의 배치 6. 정할 것 — '예상'이 붙는 줄", "두부의 줄을 본다. 가는 이름 옆에, 나는 아랫줄에.",
     [("두부의 줄", [("지금 그대로", due("after")), ("가. 이름 옆", due("option-a")), ("나. 아랫줄", due("option-b"))], None)]),
]


def r8(*screens):
    """(테스트의 이름, 설명) 여럿을 네 크기씩."""
    return [pair for name, what in screens for pair in sizes(name, what, run="r8")]


def overlap(size):
    return [(f"r8/{folder}/value-day-overlap-{size}.png") for folder in ("after", "overlap-a", "overlap-b")]


FIXES += [
    ("fix8-0-decisions", "나머지 화면 0. 정한 넷", "다시 올 때의 근거는 아랫줄, 단추는 자리가 모자랄 때만 아랫줄, 정렬 줄의 칩은 넘치면 다음 줄, 시간표의 겹침은 끝까지.",
     r8(("value-revisits-due", "다시 올 때 — 지남"), ("value-revisits-soon", "다시 올 때 — 곧"),
        ("value-customers-list", "고객 목록"), ("value-customers-grid", "고객 격자"), ("value-day-overlap", "시간표의 겹침"))),
    ("fix8-0-overlap-options", "나머지 화면 0. 안 — 글이 들어가지 않는 칸의 겹침 표시", "가는 칸 왼쪽의 굵은 잉크 줄, 나는 칸 오른쪽 위의 작은 점. 고치지 않았다.",
     [(label, list(zip(("지금", "가. 왼쪽 줄", "나. 오른쪽 위 점"), overlap(size))), None) for size, label in SIZES]),
    ("fix8-1-records", "나머지 화면 1. 기록과 알림장", "",
     r8(("value-feed", "기록 피드"), ("value-photo-viewer", "사진 크게 보기"), ("value-record-training", "기록의 교육 부분"),
        ("value-search", "기록 찾기"))),
    ("fix8-2-customers", "나머지 화면 2. 고객과 반려동물", "",
     r8(("value-pet", "반려동물 상세"), ("value-pet-cycle-manual", "주기 — 직접 정함"), ("value-pet-owner", "보호자 탭"),
        ("value-sent-forms", "보낸 서류"), ("value-signatures", "서명"), ("value-received-intake", "받은 문진표"))),
    ("fix8-4-training", "나머지 화면 4. 교육과 프로그램", "",
     r8(("value-program", "프로그램 화면"), ("value-pet-programs", "반려동물 상세의 프로그램"),
        ("value-training-settings", "교육 설정"), ("value-report-settings", "알림장 설정"))),
    ("fix8-5-settings", "나머지 화면 5. 설정", "",
     r8(("value-menus", "메뉴"), ("value-schedule", "임시 휴무"), ("value-record-fields", "기록 칸"), ("value-withdraw", "회원 탈퇴"))),
    ("fix8-6-day", "나머지 화면 6. 하루 마무리와 예약", "",
     r8(("value-calendar", "달력의 고른 날"), ("value-draft", "카톡 초안"), ("value-register-who", "예약 ① 고객"),
        ("value-register-when", "예약 ② 경고"), ("value-visit-edit", "예약 수정"), ("value-wrap-up", "하루 마무리"),
        ("value-wrap-up-done", "하루 마무리 끝"), ("value-complete-sheet", "완료 시트"))),
    ("fix8-7-web", "나머지 화면 7. 보호자 웹", "함께 보는 가족 — 폭 390 과 320.",
     [(f"폭 {w}", f"r8/web/family-before-{w}.png", f"r8/web/family-after-{w}.png", None) for w in (390, 320)]),
    ("fix8-8-program-options", "나머지 화면 8. 안 — 알림장의 프로그램 줄", "백엔드가 쓰는 글이라 고치지 않았다. 가는 회차를 회색으로 따로, 나는 띄어쓰기로.",
     [(f"폭 {w}", [("지금", f"r8/web/program-before-{w}.png"), ("가. 회차를 회색으로", f"r8/web/program-ga-{w}.png"),
                  ("나. 띄어쓰기", f"r8/web/program-na-{w}.png")], None) for w in (390, 320)]),
]

FIXES += [
    ("fix9-1-overlap", "정한 안 1. 시간표의 겹침", "겹친 칸은 글 대신 왼쪽의 굵은 잉크색 줄. 화면 읽기는 '겹침'을 읽는다.",
     sizes("value-day-overlap", run="r9")),
    ("fix9-2-program", "정한 안 2. 보호자 알림장의 프로그램 줄", "제목과 회차를 띄어쓰기로 잇는다(백엔드의 글).",
     [(f"폭 {w}", f"r9/web/program-before-{w}.png", f"r9/web/program-after-{w}.png", None) for w in (390, 320)]),
]

FIXES += [
    ("fix10-1-overlap", "시간표의 겹침 글", "왼쪽 줄은 그대로 두고, 글이 들어갈 자리가 있는 칸에는 '겹침' 글도 보인다. "
     "자리가 모자라면 끝낸 일과 상태가 먼저 빠진다.", sizes("value-day-overlap", run="r10")),
]

def news(name, top=None):
    """새 화면 — 전이 없다. 네 크기의 후만 놓는다. top 은 위의 빈 바탕을 자르는 자리(떠 있는 시트)."""
    return [(label, [("새 화면", f"r11/after/{name}-{size}.png")], top and (0, top, 0, 0)) for size, label in SIZES]


FIXES += [
    ("fix11-1-register", "반복 예약 1. 예약 등록 ②", "시간 아래 반복 줄(처음은 안 함). 그 밖은 그대로다.",
     sizes("value-register-when", run="r11")),
    ("fix11-2-occurrences", "반복 예약 2. 회차 목록", "저장 단추 위. 쉬는 날·겹침은 그린 점, 뺀 회차는 줄을 긋고 되돌리기, "
     "이미 잡힌 회차는 처음부터 빠진다.", news("value-register-repeat")),
    ("fix11-3-repeat-sheet", "반복 예약 3. 반복 시트", "간격과 횟수, 간격 아래 기본값의 근거 — 주기(두부는 보통 5주마다 와요), "
     "매장 기본 간격이에요, 주기가 길어 12주로 자른 경우.",
     news("value-repeat-sheet-cycle", top=380) + news("value-repeat-sheet-shop", top=380)
     + news("value-repeat-sheet", top=380)),
    ("fix11-4-series", "반복 예약 4. 방문 상세의 묶음 줄과 묶음 목록", "보호자 줄 아래 반복 예약과 회색 자리. 목록은 회차마다 한 줄.",
     news("value-visit-series-row") + news("value-visit-series")),
    ("fix11-5-scope", "반복 예약 5. 이 예약만, 이후 전부와 가족 고르기", "고치기와 취소가 같은 시트를 쓴다(취소는 묻는 글만 다르다).",
     news("value-series-scope-sheet", top=380) + news("value-series-family-sheet", top=380)),
    ("fix11-6-conflict", "반복 예약 6. 옮길 수 없는 회차", "옮겨 갈 날짜, 가족이면 아이 이름, 그 아래 까닭. 올해가 아니면 연도.",
     news("value-series-conflict-sheet", top=380)),
    ("fix11-7-complete", "반복 예약 7. 완료 시트", "마지막 회차면 같은 조건으로 이어 잡기, 다음 예약이 있으면 그 날짜와 완료.",
     news("value-complete-sheet-series", top=300) + news("value-complete-sheet-upcoming", top=300)),
]

FIXES += [
    ("fix12-1-clipped-cycle", "긴 주기의 안내", "주기가 12주를 넘으면 '두부는 보통 14주마다 와요. 반복은 12주까지라 12주로 맞췄어요'. "
     "주기의 근거 줄과 같은 꼴이다.",
     [(label, f"r12/before/value-repeat-sheet-{size}.png", f"r12/after/value-repeat-sheet-{size}.png", (0, 380, 0, 0))
      for size, label in SIZES]),
]

if __name__ == "__main__":
    wanted = sys.argv[1:]  # 이름의 앞머리를 주면 그것만(예: fix2) — 없으면 전부
    for name, title, note, pairs in FIXES:
        if wanted and not any(name.startswith(prefix) for prefix in wanted):
            continue
        made = sheet(name, title, note, pairs)
        print(made if made else f"{name}: 그림이 없어 만들지 않았다")
