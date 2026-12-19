#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""시연용 매장 하나를 개발 스택에 만든다 — 화면을 채워진 자료로 보려는 것이다.

넣는 것: 보호자 열하나·아이 열둘(가족 하나는 둘), 지난 석 달의 방문과 매출(결제 수단·메뉴가 섞여 있다),
전·후 사진, 보낸 알림장, 다시 올 때가 지난 아이와 곧인 아이(둘), 노령·지병 아이(동의서), 교육 프로그램과 회차 셋이 있는 아이,
4주마다의 반복 예약(오늘이 3회차), 보호자 계정에 이어진 가족 하나, 노쇼·취소 하나씩, 월 목표.
오늘은 돌린 시각을 기준으로 넷이다 — 두 시간 전에 끝낸 가족 두 마리(완료), 한 시간 전에 시작한 교육 아이(미용 중),
한 시간 뒤 노령·지병 아이(예약), 두 시간 뒤 반복 예약의 회차(예약). 어제에는 결제·알림장이 남은 완료 하나와 정리 안 된 예약 하나.
그 뒤로 내일·다음 주·4주 뒤의 예약.

  사용(저장소 루트에서, 개발 스택이 떠 있어야 한다):
    python3 app/tool/seed_demo_shop.py [--photos <폴더>] [--album <폴더>] [--base http://127.0.0.1:8080] [--out web/test-results/demo-shop.json]

- 돌릴 때마다 새 매장을 만든다. 앞에 만든 매장은 건드리지 않는다.
- 이름은 옛이야기의 이름이고 번호는 010-0000-00NN 이다 — 한눈에 가짜다. 실제 이름·번호를 넣지 않는다.
- 사진은 스크립트가 그린다(아이마다 색이 다르고, 전은 덥수룩하고 어둡게·후는 단정하고 밝게). 인터넷에서 받지 않는다.
  --photos 에 폴더를 주면 그 안의 그림(jpg·png)을 대신 쓴다. 파일 이름에 before/전 이 있으면 전, after/후 가 있으면 후에만 쓰고
  그 밖의 것은 어디에나 쓴다. 폴더는 저장소 밖에 둔다 — 사진을 저장소에 넣지 않는다.
  --album 에 폴더를 주면 오늘 시작할 아이(초코)의 전·후 사진 두 장을 그 폴더에 jpg 로 남긴다 — 시뮬레이터 앨범에 넣어 고르려는 것이다.
- 알림장·동의서·문진표 주소(토큰이 들어 있다)는 화면에 찍지 않고 --out 파일에만 쓴다. 기본 자리는 gitignore 안(web/test-results)이다.
- 마지막 줄에 시뮬레이터 흐름(demo_screens_flow_test.dart)이 받을 --dart-define 들을 찍는다. 로그인 이름은 개발용 로그인의 이름이다.
- 맥의 python3 와 Pillow 로 돈다(운영자 지정만 backend 컨테이너에서 한다). 가족마다의 지난 방문은 나란히 만든다(7초 안에 끝나게).
"""
import argparse
import datetime as dt
import io
import json
import math
import os
import random
import re
import subprocess
import sys
import threading
import time
import urllib.error
import urllib.request
from concurrent.futures import ThreadPoolExecutor

try:
    from PIL import Image, ImageDraw, ImageFilter, ImageOps
except ImportError:  # pragma: no cover
    sys.exit("Pillow 가 없다 — 그림을 그릴 수 없다(python3 -m pip install --user Pillow).")

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
SEOUL = dt.timezone(dt.timedelta(hours=9))


# ── HTTP ─────────────────────────────────────────────────────────
class Api:
    def __init__(self, base):
        self.base = base

    def call(self, method, path, token=None, body=None, more_headers=None):
        headers = {"Content-Type": "application/json"}
        if token:
            headers["Authorization"] = "Bearer " + token
        headers.update(more_headers or {})
        data = json.dumps(body).encode() if body is not None else None
        req = urllib.request.Request(self.base + path, data=data, method=method, headers=headers)
        try:
            with urllib.request.urlopen(req, timeout=30) as res:
                raw = res.read()
                return json.loads(raw) if raw else None
        except urllib.error.HTTPError as e:
            code = ""
            try:
                code = json.loads(e.read()).get("code", "")
            except Exception:
                pass
            # 본문은 싣지 않는다(번호·주소가 들 수 있다) — 경로의 숫자도 가린다.
            raise RuntimeError("%s %s → %s %s" % (method, re.sub(r"\d+", "{id}", path), e.code, code)) from None

    def login(self, name):
        return self.call("POST", "/v1/auth/social", None, {"provider": "dev", "token": name})


def put_bytes(url, data):
    req = urllib.request.Request(url, data=data, method="PUT", headers={"Content-Type": "image/jpeg"})
    with urllib.request.urlopen(req, timeout=60) as res:
        if res.status != 200:
            raise RuntimeError("사진 올리기 → %s" % res.status)


# ── 그림 ─────────────────────────────────────────────────────────
W, H = 1080, 1440


def _shade(color, k):
    return tuple(max(0, min(255, int(c * k))) for c in color)


def draw_photo(color, phase, seed):
    """사진처럼 보이는 크기의 그림 하나. 전은 덥수룩하고 어둡게, 후는 단정하고 밝게."""
    rnd = random.Random(seed)
    before = phase == "before"
    top = _shade(color, 0.55 if before else 1.12)
    bottom = _shade(color, 0.35 if before else 0.82)
    img = Image.new("RGB", (W, H))
    px = ImageDraw.Draw(img)
    for y in range(H):
        t = y / H
        px.line([(0, y), (W, y)], fill=tuple(int(top[i] + (bottom[i] - top[i]) * t) for i in range(3)))
    # 바닥(미용대)
    px.rectangle([0, int(H * 0.78), W, H], fill=_shade(color, 0.28 if before else 0.62))
    fur = (236, 228, 214) if not before else (198, 188, 172)
    cx, cy = W // 2 + rnd.randint(-40, 40), int(H * 0.52)
    body = 300 if before else 250
    layer = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    # 몸
    d.ellipse([cx - body, cy - 40, cx + body, cy + body + 220], fill=fur + (255,))
    # 머리
    head = 230 if before else 200
    hy = cy - 190
    d.ellipse([cx - head, hy - head, cx + head, hy + head], fill=fur + (255,))
    # 귀
    for side in (-1, 1):
        ex = cx + side * (head - 20)
        d.ellipse([ex - 80, hy - head + 20, ex + 80, hy + 60], fill=_shade(fur, 0.86) + (255,))
    if before:
        # 덥수룩한 털 — 가장자리에 작은 원을 흩뿌린다
        for _ in range(260):
            a = rnd.uniform(0, 6.283)
            r = rnd.uniform(0.85, 1.12)
            for (ox, oy, rad) in ((cx, hy, head), (cx, cy + 180, body)):
                x = ox + math.cos(a) * rad * r
                y = oy + math.sin(a) * rad * r
                s = rnd.randint(18, 46)
                d.ellipse([x - s, y - s, x + s, y + s], fill=_shade(fur, rnd.uniform(0.88, 1.04)) + (255,))
    # 눈·코
    ink = (40, 34, 30, 255)
    eye = 20 if not before else 15
    d.ellipse([cx - 80 - eye, hy - 20 - eye, cx - 80 + eye, hy - 20 + eye], fill=ink)
    d.ellipse([cx + 80 - eye, hy - 20 - eye, cx + 80 + eye, hy - 20 + eye], fill=ink)
    d.ellipse([cx - 26, hy + 50, cx + 26, hy + 90], fill=ink)
    if not before:
        # 단정한 뒤 — 귀 옆의 작은 리본
        bx, by = cx + head - 60, hy - head + 60
        ribbon = _shade(color, 0.6) + (255,)
        d.polygon([(bx, by), (bx - 60, by - 40), (bx - 60, by + 40)], fill=ribbon)
        d.polygon([(bx, by), (bx + 60, by - 40), (bx + 60, by + 40)], fill=ribbon)
        d.ellipse([bx - 16, by - 16, bx + 16, by + 16], fill=_shade(color, 0.45) + (255,))
    layer = layer.filter(ImageFilter.GaussianBlur(2.2 if before else 1.2))
    img.paste(layer, (0, 0), layer)
    # 사진의 결 — 옅은 잡음과 가장자리 어둡게
    noise = Image.effect_noise((W // 4, H // 4), 22).resize((W, H)).convert("L")
    img = Image.blend(img, Image.merge("RGB", (noise, noise, noise)), 0.06)
    vignette = Image.new("L", (W, H), 0)
    ImageDraw.Draw(vignette).ellipse([-W * 0.2, -H * 0.15, W * 1.2, H * 1.15], fill=255)
    vignette = vignette.filter(ImageFilter.GaussianBlur(160))
    return Image.composite(img, Image.new("RGB", (W, H), _shade(color, 0.2)), vignette)


class Photos:
    """그림을 내는 곳 — 폴더를 받았으면 그 사진을, 아니면 그린 그림을."""

    def __init__(self, folder):
        self.files = {"before": [], "after": [], "any": []}
        self.count = 0
        self.lock = threading.Lock()
        if folder:
            for name in sorted(os.listdir(folder)):
                if not name.lower().endswith((".jpg", ".jpeg", ".png")):
                    continue
                low = name.lower()
                kind = "before" if ("before" in low or "전" in name) else "after" if ("after" in low or "후" in name) else "any"
                self.files[kind].append(os.path.join(folder, name))
            if not any(self.files.values()):
                sys.exit("--photos 폴더에 jpg·png 가 없다.")

    def make(self, color, phase):
        with self.lock:
            self.count += 1
            n = self.count
        pool = self.files[phase] or self.files["any"]
        if pool:
            img = ImageOps.exif_transpose(Image.open(pool[n % len(pool)])).convert("RGB")
            img.thumbnail((1600, 1600))
            return img
        return draw_photo(color, phase, n)


def jpeg(img, long_side):
    copy = img.copy()
    copy.thumbnail((long_side, long_side))
    out = io.BytesIO()
    copy.save(out, "JPEG", quality=82)  # EXIF 를 싣지 않는다
    return out.getvalue(), copy.size


# ── 자료 ─────────────────────────────────────────────────────────
# (보호자, [(아이, 품종, 태어난 해에서 뺄 나이, 몸무게, 색)], 주기(주), 가장 최근 방문이 며칠 전인가)
FAMILIES = [
    ("홍길동", [("콩이", "말티즈", 4, 3.2, (214, 176, 150)), ("두부", "비숑 프리제", 3, 5.0, (168, 196, 214))], 4, 28),
    ("성춘향", [("보리", "푸들", 5, 4.1, (206, 190, 140))], 4, 28),  # 반복 예약 — 아래에서 따로
    ("이몽룡", [("호두", "포메라니안", 6, 2.8, (190, 160, 130))], 4, 29),  # 어제 완료(남은 일)가 따로 있다
    ("심청", [("초코", "시츄", 12, 5.4, (150, 130, 120))], 6, 41),
    ("임꺽정", [("모찌", "비숑 프리제", 2, 4.6, (226, 200, 206))], 2, 14),
    ("전우치", [("감자", "웰시코기", 7, 11.5, (220, 180, 120))], 6, 40),
    ("흥부", [("밤이", "요크셔테리어", 5, 2.9, (160, 170, 150))], 4, 44),  # 다시 올 때가 지남
    ("콩쥐", [("라떼", "푸들", 3, 3.8, (200, 170, 190))], 4, 25),  # 곧
    ("팥쥐", [("구름", "스피츠", 4, 6.2, (170, 190, 200))], 5, 30),
    ("놀부", [("단추", "시바견", 3, 8.4, (224, 196, 160))], 4, 5),
    ("장화", [("별이", "말티푸", 2, 3.5, (186, 204, 176))], 3, 2),
]
CARE_NOTES = [
    "오늘도 얌전히 잘 있었어요.\n발바닥 털을 조금 더 짧게 정리했어요.",
    "눈가를 닦고 귀 안쪽을 살폈어요. 귀가 조금 붉어서 다음에 한 번 더 볼게요.",
    "엉킨 털이 있어 겨드랑이 쪽을 짧게 밀었어요. 집에서 빗질을 자주 해 주세요.",
    "드라이할 때 조금 긴장했지만 간식을 먹으며 끝까지 잘 참았어요.",
    "발톱을 다듬고 항문낭을 짰어요. 피부는 깨끗해요.",
]
METHODS = ["card", "card", "card", "cash", "transfer"]


def main():
    ap = argparse.ArgumentParser(description="시연용 매장 하나를 만든다.")
    ap.add_argument("--base", default="http://127.0.0.1:8080")
    ap.add_argument("--photos", help="쓸 사진의 폴더(없으면 그림을 그린다). 저장소 밖에 둔다.")
    ap.add_argument("--album", help="오늘 시작할 아이의 전·후 사진을 jpg 로 남길 폴더(시뮬레이터 앨범에 넣는다).")
    ap.add_argument("--out", default=os.path.join(ROOT, "web", "test-results", "demo-shop.json"))
    args = ap.parse_args()
    api = Api(args.base)
    photos = Photos(args.photos)
    stamp = int(time.time())
    rnd = random.Random(7)
    now = dt.datetime.now(SEOUL)
    today = now.date()
    year = today.year
    # 오늘의 넷은 돌린 시각에 붙인다 — 두 시간 전 완료, 한 시간 전 시작, 한 시간 뒤·두 시간 뒤 예약. 하루 안에 들게 11~19시로 자른다.
    hour = min(max(now.hour, 11), 19)

    def at(days, hour):
        return "%sT%02d:00:00+09:00" % (today + dt.timedelta(days=days), hour)

    # 1. 매장·사장·직원
    op = api.login("demo-op-%d" % stamp)
    subprocess.run(
        ["docker", "compose", "-f", os.path.join(ROOT, "infra", "docker-compose.yml"), "exec", "-T", "backend",
         "python", "scripts/grant_operator.py", str(op["user_id"])],
        check=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL,
    )
    shop_name = "보기용 미용실"
    shop = api.call("POST", "/v1/platform/shops", op["access_token"], {"name": shop_name})
    owner_login, staff_login = "demo-owner-%d" % stamp, "demo-staff-%d" % stamp
    owner = api.login(owner_login)["access_token"]
    api.call("POST", "/v1/invites/accept", owner, {"code": shop["owner_invite_code"]})
    S = "/v1/shops/%d" % shop["shop_id"]
    staff = api.login(staff_login)["access_token"]
    api.call("POST", "/v1/invites/accept", staff, {"code": api.call("POST", S + "/invites", owner)["code"]})
    api.call("PUT", S + "/settings", owner, {"name": shop_name, "address": "가짜시 보기구 시연로 1"})

    # 2. 메뉴 — 있는 것에 값을 매기고 교육 메뉴 하나를 더한다
    listed = api.call("GET", S + "/menus", owner)["items"]
    menus = {m["name"]: m["menu_id"] for m in listed}
    price = {"목욕": 30000, "위생": 15000, "부분 미용": 45000, "전체 미용": 60000, "스포팅": 80000}
    missing = [k for k in price if k not in menus]
    if missing:
        sys.exit("기본 메뉴가 바뀌었다 — 없는 메뉴: %s" % ", ".join(missing))
    # 정가를 매겨 둔다 — 기록 화면이 메뉴의 금액과 총액을 정가로 채운다(전체 교체라 이름·시간·차례도 그대로 보낸다).
    for m in listed:
        if m["name"] in price:
            api.call("PUT", "%s/menus/%d" % (S, m["menu_id"]), owner, {
                "name": m["name"], "default_duration_minutes": m.get("default_duration_minutes"),
                "sort_order": m.get("sort_order", 0), "price": price[m["name"]],
            })
    training_menu = api.call("POST", S + "/menus", owner, {
        "name": "미용 적응 교육", "default_duration_minutes": 60, "price": 40000, "is_training": True,
    })["menu_id"]
    # 자주 하는 것이 자주 나오게
    menu_names = [m for m in ("전체 미용", "부분 미용", "목욕", "전체 미용", "스포팅", "위생") if m in price]

    # 3. 알림장·보호자 설정 — 몸무게를 켜고 리뷰 줄을 넣는다(주소는 예시 도메인이다). 가족은 둘까지.
    rs = api.call("GET", S + "/report-settings", owner)
    rs.pop("review_text_default", None)
    rs.update({"show_weight": True, "review_url": "https://example.com/review"})
    api.call("PUT", S + "/report-settings", owner, rs)
    try:
        gs = api.call("GET", S + "/guardian-settings", owner)
        for key in gs:
            if "family" in key and isinstance(gs[key], int):
                gs[key] = 2
        api.call("PUT", S + "/guardian-settings", owner, gs)
    except RuntimeError as e:
        print("가족 수 설정은 건너뛴다(%s)" % e)

    # 4. 보호자와 아이
    pets = {}  # 이름 → {customer, pet, color, weight, cycle, last}
    for n, (owner_name, kids, cycle, last) in enumerate(FAMILIES, start=1):
        def pet_body(kid):
            name, breed, age, weight, _ = kid
            body = {"name": name, "species": "dog", "breed": breed, "sex": "female" if len(name) % 2 else "male",
                    "neutered": True, "birth_year": year - age, "weight_kg": weight, "no_known_conditions": True}
            if name == "초코":
                body.update({"no_known_conditions": False,
                             "conditions": [{"type_code": "heart_disease", "custom_label": None, "note": "약 복용 중"}]})
            return body

        reg = api.call("POST", S + "/customers", staff, {
            "customer": {"name": owner_name, "phone": "0100000%04d" % n, "marketing_consent": True},
            "pet": pet_body(kids[0]),
        })
        cid = reg["customer"]["customer_id"]
        ids = [reg["pets"][0]["pet_id"]]
        for kid in kids[1:]:
            added = api.call("POST", "%s/customers/%d/pets" % (S, cid), staff, pet_body(kid))
            ids.append(added.get("pet_id") or added["pet"]["pet_id"])
        for kid, pid in zip(kids, ids):
            pets[kid[0]] = {"customer": cid, "pet": pid, "color": kid[4], "weight": kid[3], "cycle": cycle, "last": last,
                            "family": ids}

    used = {}  # 날짜 → 쓴 시각들
    used_lock = threading.Lock()

    def slot(days, prefer=None):
        with used_lock:
            taken = used.setdefault(days, set())
            hours = ([prefer] if prefer else []) + [10, 11, 13, 14, 15, 16, 17, 12, 18, 9]
            h = next(h for h in hours if h not in taken)
            taken.add(h)
        return at(days, h)

    def book(names, starts, menu=None):
        first = pets[names[0]]
        body = {"customer_id": first["customer"], "pet_ids": [pets[n]["pet"] for n in names], "starts_at": starts}
        if menu:
            body["menu_ids"] = [menu]
        return [v["visit_id"] for v in api.call("POST", S + "/visits", staff, body)["visits"]]

    def move(ids, action, **more):
        body = {"visit_ids": ids, "action": action}
        body.update(more)
        api.call("POST", S + "/visits/transitions", staff, body)

    def photo(color, phase):
        img = photos.make(color, phase)
        original, size = jpeg(img, 1600)
        display, _ = jpeg(img, 1080)
        thumb, _ = jpeg(img, 400)
        issued = api.call("POST", S + "/media/uploads", staff, {
            "kind": "photo", "content_type": "image/jpeg", "byte_size": len(original), "width": size[0], "height": size[1],
        })
        for name, data in (("original", original), ("display", display), ("thumb", thumb)):
            put_bytes(issued["puts"][name], data)
        api.call("POST", "%s/media/%d/confirm" % (S, issued["media_id"]), staff)
        return issued["media_id"]

    def pick_menu(name, k):
        return menu_names[(len(name) + k + pets[name]["pet"]) % len(menu_names)]

    photo_pool = ThreadPoolExecutor(max_workers=8)
    sent = {}  # 아이 이름 → 보낸 알림장 주소들(최근 것이 앞)

    def groom(name, visit_id, k, *, with_photos=True, pay=True, send=True, extra=None, menu=None):
        """기록을 적고(사진·몸무게·케어 메모·결제) 완료한 뒤 알림장을 보낸다. k 는 몇 번째 전의 방문인가(0 이 최근)."""
        p = pets[name]
        menu = menu or pick_menu(name, k)
        record = {"weight_kg": round(p["weight"] - 0.1 * k + 0.05 * (k % 2), 1), "care_note": CARE_NOTES[(p["pet"] + k) % len(CARE_NOTES)]}
        if pay:
            record.update({"payment_method": METHODS[(p["pet"] + k) % len(METHODS)], "total_amount": price[menu],
                           "items": [{"menu_id": menus[menu], "amount": price[menu]}]})
        if with_photos:
            # 전·후 두 장은 나란히 그려 올린다(가족마다 도는 일과 다른 일꾼 — 서로 기다리다 막히지 않게)
            shots = [photo_pool.submit(photo, p["color"], phase) for phase in ("before", "after")]
            record["media"] = [{"media_id": f.result(), "phase": phase, "sort_order": 0}
                               for f, phase in zip(shots, ("before", "after"))]
        if extra:
            record.update(extra)
        api.call("PUT", "%s/visits/%d/record" % (S, visit_id), staff, record)
        move([visit_id], "complete")
        if send:
            url = api.call("PUT", "%s/visits/%d/report" % (S, visit_id), staff, {"hidden_media_ids": [], "show_review": True})["link"]["url"]
            sent.setdefault(name, []).append(url)

    # 5. 지난 석 달 — 가족마다 주기대로. 가족 안에서는 오래된 것부터 만든다(회차·몸무게의 차례). 가족끼리는 나란히.
    def history(family):
        owner_name, kids, cycle, last = family
        names = [k[0] for k in kids]
        # 석 달 남짓 — 주기를 계산할 만큼(세 번)은 들어가게 105일까지 본다
        days_list = [d for d in (last + 7 * cycle * i for i in range(5)) if d <= 105]
        for k in reversed(range(len(days_list))):
            menu = pick_menu(names[0], k)
            ids = book(names, slot(-days_list[k]), menus[menu])
            move(ids, "start")
            # 가족이면 아이마다의 기록을 나란히 적는다. 금액을 적지 않은 완료 방문 하나(전우치의 가장 오래된 방문).
            with ThreadPoolExecutor(max_workers=len(names)) as kids_pool:
                for done in [kids_pool.submit(groom, name, vid, k, with_photos=k < 2,
                                              pay=not (name == "감자" and k == len(days_list) - 1), menu=menu)
                             for name, vid in zip(names, ids)]:
                    done.result()
        # 주기 사이에 들른 짧은 방문(이번 달)
        for name, days, menu in (("초코", 4, "위생"), ("감자", 6, "목욕")):
            if name in names:
                ids = book([name], slot(-days), menus[menu])
                move(ids, "start")
                groom(name, ids[0], 0, with_photos=False, menu=menu)

    # 6. 교육 — 모찌의 프로그램과 회차 둘(오늘이 셋째). 알림장에 긴장 정도·상황별·멈춤을 켠다.
    form = api.call("GET", S + "/training-form", staff)

    def option(kind, label):
        return next(o["id"] for o in form["options"][kind] if o["label"] == label)

    api.call("PUT", S + "/training-form/fields", owner, {
        "fields": [{"code": c, "label": None, "hidden": False, "report_visible": True} for c in ("tension", "reactions", "stopped")],
    })
    program = api.call("POST", "%s/pets/%d/training-programs" % (S, pets["모찌"]["pet"]), staff, {
        "name": "드라이기 소리에 익숙해지기", "goal": "드라이기를 켠 채 1분 동안 편하게 서 있기",
        "background": "드라이기를 켜면 떨고 미용대에서 내려가려고 해요.",
        "started_on": str(today - dt.timedelta(days=28)),
    })["id"]

    def training(goal, tension, bath, dryer, stopped, homework, next_plan):
        return {"training": {
            "program_id": program, "goal": goal, "activity_ids": [option("activity", "매트"), option("activity", "욕조")],
            "reactions": [{"option_id": option("situation", "목욕"), "level": bath},
                          {"option_id": option("situation", "드라이"), "level": dryer}],
            "tension": tension, "stopped": stopped, "note": "간식은 닭가슴살이 가장 잘 통해요.",
            "next_plan": next_plan, "homework": homework,
        }}

    def training_history():
        for k, (days, t) in enumerate([(28, training("드라이기를 끈 채 곁에 두기", 4, 2, 4, True, "저녁마다 드라이기를 꺼 둔 채 곁에 두고 간식 주기", "약한 바람으로 5초")),
                                       (14, training("약한 바람으로 5초", 3, 2, 3, False, "약한 바람을 멀리서 5초, 하루 두 번", "약한 바람으로 30초"))]):
            ids = book(["모찌"], slot(-days), training_menu)
            move(ids, "start")
            groom("모찌", ids[0], 1 - k, extra=dict(t, payment_method="card", total_amount=40000, items=[{"menu_id": training_menu, "amount": 40000}]))

    # 7. 반복 예약 — 보리는 4주마다 여섯 번. 8주 전·4주 전은 끝냈고 오늘(두 시간 뒤)이 3회차다.
    series = {}

    def series_history():
        with used_lock:
            for d in (-56, -28, 0, 28, 56, 84):
                used.setdefault(d, set()).add(hour + 2)
        first = pets["보리"]
        visits = api.call("POST", S + "/visits", staff, {
            "customer_id": first["customer"], "pet_ids": [first["pet"]], "starts_at": at(-56, hour + 2),
            "menu_ids": [menus["전체 미용"]], "repeat": {"interval_weeks": 4, "count": 6},
        })["visits"]
        ids = [v["visit_id"] for v in sorted(visits, key=lambda v: v["starts_at"])]
        for k, vid in zip((1, 0), ids[:2]):
            move([vid], "start")
            groom("보리", vid, k, menu="전체 미용")
        series["today"] = ids[2]

    jobs = [lambda f=f: history(f) for f in FAMILIES if f[1][0][0] not in ("모찌", "보리")]
    jobs += [training_history, series_history]
    with ThreadPoolExecutor(max_workers=len(jobs)) as pool:
        for job in [pool.submit(j) for j in jobs]:
            job.result()
    # 8~10. 지난 방문을 다 만든 뒤의 일 — 서로 기다릴 것이 없어 나란히 만든다(같은 아이의 일은 한 일 안에서 차례대로).
    made = {}
    guardian_login = "demo-guardian-%d" % stamp

    def hodu():
        # 노쇼 하나, 그리고 어제 — 결제·알림장이 남은 완료
        move(book(["호두"], slot(-9)), "no_show")
        ids = book(["호두"], slot(-1, 11), menus["부분 미용"])
        move(ids, "start")
        groom("호두", ids[0], 0, pay=False, send=False, menu="부분 미용")
        made["unsent"] = ids[0]

    def bori_cancel():
        move(book(["보리"], slot(-5)), "cancel", cancel_reason="customer_request")

    def danchu():
        # 어제 — 완료도 취소도 누르지 않은 예약
        book(["단추"], slot(-1, 15), menus["목욕"])

    def family_today():
        # 오늘 — 완료(가족 두 마리). 홍길동 보호자가 오늘 받은 알림장으로 계정을 잇는다(웹 세션 로그인 → 잇기).
        ids = book(["콩이", "두부"], slot(0, hour - 2), menus["전체 미용"])
        move(ids, "start")
        for name, vid in zip(["콩이", "두부"], ids):
            groom(name, vid, 0, menu="전체 미용")
        made["done"] = ids[0]
        web = api.call("POST", "/v1/auth/social", None, {"provider": "dev", "token": guardian_login, "session": "web"})
        api.call("POST", "/v1/me/guardian/links", web["access_token"],
                 more_headers={"X-Report-Token": sent["콩이"][-1].rsplit("/", 1)[-1]})

    def mochi_today():
        # 오늘 — 미용 중(교육 아이)
        ids = book(["모찌"], slot(0, hour - 1), training_menu)
        move(ids, "start")
        made["progress"] = ids[0]
        api.call("PUT", "%s/visits/%d/record" % (S, ids[0]), staff,
                 training("약한 바람으로 30초", 2, 1, 2, False, "약한 바람으로 30초, 간식과 함께", "보통 바람으로 10초"))

    def choco_today():
        # 오늘 — 예약(노령·지병 아이). 보리의 3회차(두 시간 뒤)는 위의 반복 예약이다.
        made["senior"] = book(["초코"], slot(0, hour + 1), menus["목욕"])[0]

    def later():
        # 내일·다음 주·4주 뒤
        book(["감자"], slot(1, 11), menus["부분 미용"])
        book(["구름"], slot(1, 14), menus["전체 미용"])
        book(["콩이", "두부"], slot(28, 10), menus["전체 미용"])
        book(["별이"], slot(7, 13), menus["목욕"])

    jobs = [hodu, bori_cancel, danchu, family_today, mochi_today, choco_today, later]
    with ThreadPoolExecutor(max_workers=len(jobs)) as pool:
        for job in [pool.submit(j) for j in jobs]:
            job.result()
    visit_unsent, visit_done, visit_progress, today_senior = made["unsent"], made["done"], made["progress"], made["senior"]

    if args.album:
        os.makedirs(args.album, exist_ok=True)
        for phase, word in (("before", "전"), ("after", "후")):
            jpeg_bytes, _ = jpeg(photos.make(pets["초코"]["color"], phase), 1600)
            with open(os.path.join(args.album, "초코-%s-%d.jpg" % (word, stamp)), "wb") as f:
                f.write(jpeg_bytes)

    # 11. 월 목표, 서류 링크(노령·지병 아이의 동의서, 새 손님 문진표)
    api.call("PUT", S + "/sales/goal", owner, {"monthly_amount": 1500000})
    consent = api.call("POST", S + "/consent-forms", staff, {"pet_ids": [pets["초코"]["pet"]]})
    intake = api.call("POST", S + "/intake-forms", staff, {"customer_id": None, "pet_id": None})

    os.makedirs(os.path.dirname(args.out), exist_ok=True)
    with io.open(args.out, "w", encoding="utf-8") as f:
        json.dump({
            "shopId": shop["shop_id"], "shopName": shop_name, "ownerLogin": owner_login, "staffLogin": staff_login,
            "guardianLogin": guardian_login, "familyLogin": "demo-family-%d" % stamp,
            "report": sent["콩이"][-1], "reportOlder": sent["콩이"][0], "reportTraining": sent["모찌"][-1],
            "consent": consent["url"], "intake": intake["url"],
            "petName": "콩이", "today": str(today),
            "pets": {n: p["pet"] for n, p in pets.items()}, "seniorVisit": today_senior, "seriesVisit": series["today"],
        }, f, ensure_ascii=False)
    summary = api.call("GET", "%s/sales/summary?span=month&anchor=%s" % (S, today), owner)
    print("매장 %d(%s) — 아이 %d, 올린 그림 %d장, 이번 달 매출 %s원(방문 %s)" % (
        shop["shop_id"], shop_name, len(pets), photos.count, format(summary.get("revenue", 0), ","), summary.get("visit_count", "?")))
    print("로그인 이름: 사장 %s · 직원 %s (개발용 로그인)" % (owner_login, staff_login))
    print("링크 파일: %s (토큰이 들어 있다 — 커밋하지 않는다)" % os.path.relpath(args.out, ROOT))
    print(" ".join("--dart-define=%s=%s" % kv for kv in (
        ("OWNER", owner_login), ("PET_ID", pets["콩이"]["pet"]), ("TRAINING_PET_ID", pets["모찌"]["pet"]),
        ("VISIT_DONE", visit_done), ("VISIT_UNSENT", visit_unsent), ("VISIT_PROGRESS", visit_progress), ("PROGRAM_ID", program),
        ("SENIOR_VISIT", today_senior), ("SERIES_VISIT", series["today"]),
    )))


if __name__ == "__main__":
    main()
