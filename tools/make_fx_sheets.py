"""인게임 이펙트 스프라이트 시트를 만든다 (2026-12-19 UI/UX 2차 5단계).

원더 "게임 플레이 중에 코드로 구현한 것으로 보이는 낮은 퀄리티의 이펙트를 개선한다."
코드로 긋던 먼지·파편·충격 링·줄 섬광·폭발·장풍·드릴 부스러기·갈고리 줄·용암 거품·위험 예고·번개를
장난감 블록 톤(두꺼운 잉크 테 #2c1b17 + 흰 면 + 위쪽 빛)의 4~8칸 가로 시트로 굽는다.
흰 면 시트는 게임이 블록 색으로 물들인다(modulate). 페이드는 게임이 마지막 두 칸에서만 건다.

출력: shared/assets/fx/fx_<이름>.png (칸을 가로로 이어 붙인 한 장) + 점검 그림 .tmp_shots/fx_sheets.png
돌리기: python tools/make_fx_sheets.py [시트 이름 ...]   (그 뒤 Godot --import)
칸 수·크기는 core/scripts/fx_sheet.gd 의 SHEETS 와 같아야 한다.
"""
from __future__ import annotations

import math
import os
import random

from PIL import Image, ImageChops, ImageDraw, ImageFilter

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "shared", "assets", "fx")
SS = 4  # 슈퍼샘플 배율 — 크게 그려 줄여서 테를 매끈하게
INK = (44, 27, 23, 255)
WHITE = (255, 255, 255, 255)
SHADE = (222, 226, 236, 255)  # 흰 면의 아래쪽 그늘 (물들이면 블록 색의 어두운 톤이 된다)


def new(w: int, h: int) -> Image.Image:
    return Image.new("RGBA", (w * SS, h * SS), (0, 0, 0, 0))


def mask(w: int, h: int) -> Image.Image:
    return Image.new("L", (w * SS, h * SS), 0)


def dilate(m: Image.Image, px: float) -> Image.Image:
    """마스크를 px(최종 크기 기준)만큼 부풀린다 — 잉크 테."""
    r = max(1, int(round(px * SS)))
    out = m
    # MaxFilter 는 홀수 크기만 받는다. 크게 한 번 대신 여러 번 나눠 둥글게 부풀린다.
    step = 5
    left = r
    while left > 0:
        k = min(step, left)
        out = out.filter(ImageFilter.MaxFilter(2 * k + 1))
        left -= k
    return out


def paint(img: Image.Image, m: Image.Image, col, outline: float = 3.0, shade: bool = True,
          shine: bool = True) -> None:
    """마스크 모양에 잉크 테 + 면 + 아래 그늘 + 위 빛을 칠한다."""
    if outline > 0:
        ink = dilate(m, outline)
        img.paste(Image.new("RGBA", img.size, INK), (0, 0), ink)
    img.paste(Image.new("RGBA", img.size, col), (0, 0), m)
    bbox = m.getbbox()
    if bbox is None:
        return
    x0, y0, x1, y1 = bbox
    hgt = y1 - y0
    if shade and col == WHITE:
        # 아래 4할에 그늘 — 위에서 빛이 온다
        g = Image.new("L", img.size, 0)
        gd = ImageDraw.Draw(g)
        gd.rectangle([x0, y0 + int(hgt * 0.62), x1, y1], fill=255)
        g = ImageChops.multiply(g, m.filter(ImageFilter.MinFilter(max(3, SS * 2 + 1))))
        img.paste(Image.new("RGBA", img.size, SHADE), (0, 0), g)
    if shine:
        s = Image.new("L", img.size, 0)
        sd = ImageDraw.Draw(s)
        cx = (x0 + x1) / 2
        sd.ellipse([x0 + (x1 - x0) * 0.18, y0 + hgt * 0.12, cx, y0 + hgt * 0.34], fill=200)
        s = ImageChops.multiply(s, m.filter(ImageFilter.MinFilter(max(3, SS * 4 + 1))))
        img.paste(Image.new("RGBA", img.size, (255, 255, 255, 255)), (0, 0), s)


def down(img: Image.Image) -> Image.Image:
    return img.resize((img.width // SS, img.height // SS), Image.LANCZOS)


def circle(d: ImageDraw.ImageDraw, c, r) -> None:
    d.ellipse([(c[0] - r) * SS, (c[1] - r) * SS, (c[0] + r) * SS, (c[1] + r) * SS], fill=255)


def poly(d: ImageDraw.ImageDraw, pts) -> None:
    d.polygon([(x * SS, y * SS) for x, y in pts], fill=255)


def star(c, r_out, r_in, n=4, rot=0.0):
    pts = []
    for i in range(n * 2):
        a = rot + math.pi * i / n - math.pi / 2
        r = r_out if i % 2 == 0 else r_in
        pts.append((c[0] + math.cos(a) * r, c[1] + math.sin(a) * r))
    return pts


def strip(frames) -> Image.Image:
    w, h = frames[0].size
    out = Image.new("RGBA", (w * len(frames), h), (0, 0, 0, 0))
    for i, f in enumerate(frames):
        out.paste(f, (i * w, 0))
    return out


# --- 시트들 -------------------------------------------------------------------------------

def sheet_puff(n=6, S=128):
    """먼지 뭉게: 동그란 구름이 부풀다가 작은 덩이로 흩어진다 (흰 면 → 물들임)."""
    out = []
    rnd = random.Random(3)
    blobs = [(rnd.uniform(-0.25, 0.25), rnd.uniform(-0.12, 0.12), rnd.uniform(0.55, 0.8)) for _ in range(4)]
    for i in range(n):
        k = i / (n - 1)
        img = new(S, S)
        m = mask(S, S)
        d = ImageDraw.Draw(m)
        base = S * (0.16 + 0.12 * k)
        for j, (ox, oy, s) in enumerate(blobs):
            spread = 1.0 + 1.4 * k
            c = (S / 2 + ox * S * spread * 0.6, S / 2 + oy * S * spread * 0.6 - k * S * 0.08)
            r = base * s * (1.0 - 0.45 * max(0.0, k - 0.5) * 2)
            circle(d, c, r)
        paint(img, m, WHITE, outline=4.0 - 1.5 * k)
        out.append(down(img))
    return strip(out)


def sheet_shard(n=4, S=64):
    """블록 파편: 둥근 모서리 조각이 굴러가는 네 자세 (흰 면 → 블록 색)."""
    out = []
    for i in range(n):
        rot = math.pi / 2 * i / n
        img = new(S, S)
        m = mask(S, S)
        d = ImageDraw.Draw(m)
        c = (S / 2, S / 2)
        pts = []
        for j in range(4):
            a = rot + math.pi / 4 + math.pi / 2 * j
            rr = S * (0.3 if j % 2 == 0 else 0.24)
            pts.append((c[0] + math.cos(a) * rr, c[1] + math.sin(a) * rr))
        poly(d, pts)
        m = m.filter(ImageFilter.GaussianBlur(SS * 2)).point(lambda v: 255 if v > 110 else 0)
        paint(img, m, WHITE, outline=3.0)
        out.append(down(img))
    return strip(out)


def sheet_ring(n=6, W=256, H=96):
    """착지 충격 링: 납작한 고리가 퍼지며 가늘어진다 + 바깥 짧은 선 넷."""
    out = []
    for i in range(n):
        k = i / (n - 1)
        img = new(W, H)
        m = mask(W, H)
        d = ImageDraw.Draw(m)
        rx = W * (0.18 + 0.28 * k)
        ry = rx * 0.34
        th = (10.0 - 6.0 * k)
        c = (W / 2, H / 2)
        d.ellipse([(c[0] - rx) * SS, (c[1] - ry) * SS, (c[0] + rx) * SS, (c[1] + ry) * SS], fill=255)
        rx2, ry2 = rx - th, ry - th * 0.6
        d.ellipse([(c[0] - rx2) * SS, (c[1] - ry2) * SS, (c[0] + rx2) * SS, (c[1] + ry2) * SS], fill=0)
        # 바깥으로 튀는 짧은 선
        for a in (-0.35, -2.79, 0.35, 2.79):
            p0 = (c[0] + math.cos(a) * (rx + 6), c[1] + math.sin(a) * (ry + 4))
            p1 = (c[0] + math.cos(a) * (rx + 18 - 6 * k), c[1] + math.sin(a) * (ry + 10 - 3 * k))
            d.line([(p0[0] * SS, p0[1] * SS), (p1[0] * SS, p1[1] * SS)], fill=255, width=int(6 * SS))
        paint(img, m, WHITE, outline=3.0, shade=False, shine=False)
        out.append(down(img))
    return strip(out)


def sheet_row(n=6, W=512, H=128):
    """줄 섬광: 흰 띠가 위아래로 접히며 가는 선 → 별 반짝이로 흩어진다."""
    out = []
    for i in range(n):
        k = i / (n - 1)
        img = new(W, H)
        m = mask(W, H)
        d = ImageDraw.Draw(m)
        bh = H * 0.5 * (1.0 - k) ** 1.4 + 6
        y0, y1 = H / 2 - bh / 2, H / 2 + bh / 2
        if k < 0.85:
            d.rounded_rectangle([10 * SS, y0 * SS, (W - 10) * SS, y1 * SS], radius=int(bh / 2 * SS), fill=255)
        # 반짝이 별 (뒤로 갈수록 바깥으로)
        for j, fx in enumerate((0.12, 0.35, 0.62, 0.88)):
            sc = (W * fx, H / 2 + (-1 if j % 2 else 1) * (H * 0.18 * k))
            r = 12 + 14 * math.sin(math.pi * min(1.0, k * 1.2 + 0.1))
            poly(d, star(sc, r, r * 0.38))
        paint(img, m, WHITE, outline=3.5, shade=False)
        out.append(down(img))
    return strip(out)


def sheet_spark(n=5, S=128):
    """타격 별: 네 갈래 별이 터지고 둘레로 짧은 선이 튄다."""
    out = []
    for i in range(n):
        k = i / (n - 1)
        img = new(S, S)
        m = mask(S, S)
        d = ImageDraw.Draw(m)
        c = (S / 2, S / 2)
        r = S * (0.22 + 0.16 * math.sin(math.pi * min(1.0, k * 1.3)))
        if k < 0.9:
            poly(d, star(c, r, r * 0.32, 4, rot=0.15 * k))
        for j in range(8):
            a = math.pi / 4 * j + math.pi / 8
            r0 = S * (0.24 + 0.2 * k)
            r1 = r0 + S * (0.12 - 0.06 * k)
            d.line([((c[0] + math.cos(a) * r0) * SS, (c[1] + math.sin(a) * r0) * SS),
                    ((c[0] + math.cos(a) * r1) * SS, (c[1] + math.sin(a) * r1) * SS)],
                   fill=255, width=int((7 - 3 * k) * SS))
        paint(img, m, WHITE, outline=3.0, shade=False)
        out.append(down(img))
    return strip(out)


def sheet_boom(n=8, S=256):
    """폭발 (제 색): 흰 번쩍 → 노란 별 → 주황 구름(노란 속) → 회갈색 연기가 흩어진다."""
    out = []
    rnd = random.Random(7)
    puffs = [(math.tau * j / 7 + rnd.uniform(-0.2, 0.2), rnd.uniform(0.7, 1.0)) for j in range(7)]
    for i in range(n):
        img = new(S, S)
        c = (S / 2, S / 2)
        if i == 0:
            m = mask(S, S)
            poly(ImageDraw.Draw(m), star(c, S * 0.26, S * 0.1, 8))
            paint(img, m, WHITE, outline=5, shade=False)
        elif i == 1:
            m = mask(S, S)
            poly(ImageDraw.Draw(m), star(c, S * 0.44, S * 0.2, 10, rot=0.1))
            paint(img, m, (255, 214, 64, 255), outline=6, shade=False, shine=False)
            m2 = mask(S, S)
            poly(ImageDraw.Draw(m2), star(c, S * 0.24, S * 0.12, 8, rot=0.3))
            paint(img, m2, WHITE, outline=0, shade=False, shine=False)
        else:
            k = (i - 2) / (n - 3)
            m = mask(S, S)
            d = ImageDraw.Draw(m)
            spread = S * (0.2 + 0.16 * k)
            for a, s in puffs:
                pc = (c[0] + math.cos(a) * spread, c[1] + math.sin(a) * spread - k * S * 0.08)
                circle(d, pc, S * (0.17 * s) * (1.0 - 0.35 * k))
            if k < 0.5:
                circle(d, c, S * 0.24)
            smoke = k >= 0.4
            body = (128, 112, 104, 255) if smoke else (240, 112, 40, 255)
            paint(img, m, body, outline=6 - 2 * k, shade=False, shine=False)
            if not smoke:
                core = mask(S, S)
                cd = ImageDraw.Draw(core)
                circle(cd, c, S * 0.17 * (1.0 - k))
                for a, s in puffs[::2]:
                    circle(cd, (c[0] + math.cos(a) * spread * 0.8, c[1] + math.sin(a) * spread * 0.8),
                           S * 0.07 * s)
                paint(img, core, (255, 214, 64, 255), outline=0, shade=False, shine=False)
            else:
                hl = mask(S, S)
                hd = ImageDraw.Draw(hl)
                for a, s in puffs:
                    if math.sin(a) < 0:
                        pc = (c[0] + math.cos(a) * spread - 6, c[1] + math.sin(a) * spread - k * S * 0.08 - 8)
                        circle(hd, pc, S * 0.06 * s * (1.0 - 0.35 * k))
                img.paste(Image.new("RGBA", img.size, (176, 162, 154, 255)), (0, 0), hl)
        out.append(down(img))
    return strip(out)


def sheet_wind(n=6, W=256, H=128):
    """장풍 바람 줄기: 둥글게 휜 줄 셋이 오른쪽으로 쓸고 지나간다 (오른쪽 = 가는 쪽)."""
    out = []
    for i in range(n):
        k = i / (n - 1)
        img = new(W, H)
        m = mask(W, H)
        d = ImageDraw.Draw(m)
        for j, oy in enumerate((-0.26, 0.0, 0.26)):
            t0 = min(1.0, max(0.0, k * 1.4 - 0.12 * j))
            x0 = W * (0.06 + 0.5 * t0)
            x1 = W * min(0.96, 0.4 + 0.7 * t0)
            if x1 - x0 < 8:
                continue
            pts = []
            steps = 18
            for s in range(steps + 1):
                u = s / steps
                x = x0 + (x1 - x0) * u
                y = H / 2 + oy * H + math.sin(u * math.pi) * (-10 if j != 1 else -6)
                pts.append((x * SS, y * SS))
            wdt = (12 - 5 * k) * (1.0 if j == 1 else 0.8)
            d.line(pts, fill=255, width=int(wdt * SS), joint="curve")
            circle(d, (pts[-1][0] / SS, pts[-1][1] / SS), wdt / 2)
            circle(d, (pts[0][0] / SS, pts[0][1] / SS), wdt / 2)
        paint(img, m, WHITE, outline=3.0, shade=False, shine=False)
        # 가운데 하늘빛 심
        out.append(down(img))
    return strip(out)


def sheet_swirl(n=6, S=128):
    """소용돌이 고리: 돌며 퍼지는 갈고리 모양 셋."""
    out = []
    for i in range(n):
        k = i / (n - 1)
        img = new(S, S)
        m = mask(S, S)
        d = ImageDraw.Draw(m)
        c = (S / 2, S / 2)
        rr = S * (0.18 + 0.22 * k)
        for j in range(3):
            a0 = math.tau * j / 3 + k * 2.2
            pts = []
            for s in range(13):
                u = s / 12
                a = a0 + u * 1.7
                r = rr * (0.55 + 0.45 * u)
                pts.append(((c[0] + math.cos(a) * r) * SS, (c[1] + math.sin(a) * r) * SS))
            d.line(pts, fill=255, width=int((9 - 4 * k) * SS), joint="curve")
            circle(d, (pts[-1][0] / SS, pts[-1][1] / SS), (9 - 4 * k) / 2)
        paint(img, m, WHITE, outline=3.0, shade=False, shine=False)
        out.append(down(img))
    return strip(out)


def sheet_debris(n=4, S=64):
    """부스러기: 작은 돌 셋이 튀어 오른 자세 넷 (흰 면 → 흙 색)."""
    out = []
    rnd = random.Random(11)
    rocks = [(rnd.uniform(-0.3, 0.3), rnd.uniform(-0.2, 0.25), rnd.uniform(0.09, 0.14)) for _ in range(3)]
    for i in range(n):
        k = i / (n - 1)
        img = new(S, S)
        m = mask(S, S)
        d = ImageDraw.Draw(m)
        for ox, oy, r in rocks:
            c = (S / 2 + ox * S * (0.6 + 0.6 * k), S / 2 + oy * S - math.sin(k * math.pi) * S * 0.18)
            pts = [(c[0] + math.cos(a + k * 2) * r * S * (1.0 if q % 2 else 0.75),
                    c[1] + math.sin(a + k * 2) * r * S * (1.0 if q % 2 else 0.75))
                   for q, a in enumerate([math.tau * z / 5 for z in range(5)])]
            poly(d, pts)
        paint(img, m, WHITE, outline=2.5, shine=False)
        out.append(down(img))
    return strip(out)


def sheet_bubble(n=6, S=64):
    """용암 거품 (제 색): 부푼 방울 셋 칸 → 터지는 고리 → 튀는 방울 둘 칸."""
    out = []
    lava = (255, 150, 60, 255)
    for i in range(n):
        img = new(S, S)
        c = (S / 2, S * 0.62)
        m = mask(S, S)
        d = ImageDraw.Draw(m)
        if i < 3:
            circle(d, c, S * (0.14 + 0.06 * i))
            paint(img, m, lava, outline=3, shade=False)
        elif i == 3:
            d.ellipse([(c[0] - S * 0.34) * SS, (c[1] - S * 0.2) * SS, (c[0] + S * 0.34) * SS, (c[1] + S * 0.12) * SS],
                      fill=255)
            d.ellipse([(c[0] - S * 0.22) * SS, (c[1] - S * 0.1) * SS, (c[0] + S * 0.22) * SS, (c[1] + S * 0.04) * SS],
                      fill=0)
            paint(img, m, (255, 224, 138, 255), outline=2.5, shade=False, shine=False)
        else:
            k = (i - 4)
            for a in (-2.4, -1.57, -0.75):
                dc = (c[0] + math.cos(a) * S * (0.22 + 0.12 * k), c[1] + math.sin(a) * S * (0.26 + 0.1 * k) + k * 6)
                circle(d, dc, S * (0.07 - 0.015 * k))
            paint(img, m, lava, outline=2.5, shade=False, shine=False)
        out.append(down(img))
    return strip(out)


def sheet_warn(n=4, S=128):
    """위험 예고: 잉크 테 노란 둥근 배지 + '!' — 통통 튀는 네 칸."""
    out = []
    for i in range(n):
        sq = [1.0, 1.12, 0.96, 1.04][i]
        img = new(S, S)
        m = mask(S, S)
        d = ImageDraw.Draw(m)
        c = (S / 2, S / 2)
        rx, ry = S * 0.34 * sq, S * 0.34 / sq
        d.ellipse([(c[0] - rx) * SS, (c[1] - ry) * SS, (c[0] + rx) * SS, (c[1] + ry) * SS], fill=255)
        paint(img, m, (255, 216, 64, 255), outline=5, shade=False)
        bang = mask(S, S)
        bd = ImageDraw.Draw(bang)
        bd.rounded_rectangle([(c[0] - 7) * SS, (c[1] - ry * 0.62) * SS, (c[0] + 7) * SS, (c[1] + ry * 0.2) * SS],
                             radius=7 * SS, fill=255)
        circle(bd, (c[0], c[1] + ry * 0.45), 8)
        img.paste(Image.new("RGBA", img.size, INK), (0, 0), bang)
        out.append(down(img))
    return strip(out)


def sheet_bolt(n=4, W=96, H=192):
    """번개 한 마디 (세로로 이어 붙인다): 노란 지그재그 + 흰 심 + 잉크 테, 네 갈래가 번갈아 번쩍인다."""
    out = []
    for i in range(n):
        rnd = random.Random(20 + i)
        img = new(W, H)
        m = mask(W, H)
        d = ImageDraw.Draw(m)
        xs = [W / 2] + [W / 2 + rnd.uniform(-W * 0.22, W * 0.22) for _ in range(3)] + [W / 2]
        ys = [0, H * 0.25, H * 0.5, H * 0.75, H]
        pts = [(x * SS, y * SS) for x, y in zip(xs, ys)]
        d.line(pts, fill=255, width=int(26 * SS), joint="curve")
        paint(img, m, (255, 226, 72, 255), outline=5, shade=False, shine=False)
        core = mask(W, H)
        ImageDraw.Draw(core).line(pts, fill=255, width=int(9 * SS), joint="curve")
        img.paste(Image.new("RGBA", img.size, WHITE), (0, 0), core)
        # 위아래 끝은 잘라 이어 붙일 자리 — 테 없이 칸 끝까지
        out.append(down(img))
    return strip(out)


def sheet_rope(W=64, H=32):
    """갈고리 줄 한 마디 (가로로 이어 붙인다): 빨강·흰 꼬임 줄 + 잉크 테."""
    img = new(W, H)
    m = mask(W, H)
    ImageDraw.Draw(m).rectangle([0, (H / 2 - 8) * SS, W * SS, (H / 2 + 8) * SS], fill=255)
    paint(img, m, (232, 78, 70, 255), outline=4, shade=False, shine=False)
    tw = mask(W, H)
    td = ImageDraw.Draw(tw)
    for x0 in (-8, W / 2 - 8):
        td.polygon([((x0 + 8) * SS, (H / 2 - 8) * SS), ((x0 + 22) * SS, (H / 2 - 8) * SS),
                    ((x0 + 14) * SS, (H / 2 + 8) * SS), ((x0) * SS, (H / 2 + 8) * SS)], fill=255)
    img.paste(Image.new("RGBA", img.size, WHITE), (0, 0), tw)
    hl = mask(W, H)
    ImageDraw.Draw(hl).rectangle([0, (H / 2 - 7) * SS, W * SS, (H / 2 - 4) * SS], fill=110)
    img.paste(Image.new("RGBA", img.size, WHITE), (0, 0), hl)
    return down(img)


def sheet_land(n=6, W=192, H=128):
    """블록 착지 먼지 (2026-12-20, 원더 "블록이 바닥에 닿을 때 이펙트가 어색해"):
    블록 한쪽 모서리(왼쪽 아래 AX, 바닥선 GY)에서 바닥을 따라 바깥(오른쪽)으로 굴러 나가는 먼지 덩이.
    처음 세 칸은 바닥에 붙어 밑이 평평하고, 뒤로 갈수록 떠올라 작은 덩이로 흩어진다.
    앞 두 칸은 바닥을 스치는 속도선. 게임이 왼쪽 모서리는 좌우를 뒤집어 그린다 (흰 면 → 먼지 색)."""
    AX, GY = 26, 108
    out = []
    for i in range(n):
        k = i / (n - 1)
        img = new(W, H)
        m = mask(W, H)
        d = ImageDraw.Draw(m)
        travel = 16 + 118 * (1 - (1 - k) ** 2.2)
        grow = min(1.0, 0.45 + k * 1.6) * (1.0 - 0.5 * max(0.0, k - 0.4) / 0.6)
        shrink = 1.0
        lift = 0 if k < 0.45 else (k - 0.45) * 26
        puffs = [(0.42, 0.70), (0.74, 1.0), (1.0, 0.72)]
        if k >= 0.75:  # 덩이가 갈라진다
            puffs = [(0.3, 0.6), (0.62, 0.85), (0.94, 0.62)]
        for fx_, fr in puffs:
            r = (9 + 21 * grow) * fr * shrink
            cx = AX + travel * fx_
            cy = GY - r * 0.72 - lift * (0.6 + 0.6 * fx_)
            circle(d, (cx, cy), r)
        if k < 0.45:  # 바닥에 깔린 동안은 밑이 평평하다
            d.rectangle([0, (GY + 1) * SS, W * SS, H * SS], fill=0)
        if i <= 1:  # 바닥을 스치는 속도선
            for yy, ln in ((GY - 5, 30), (GY - 19, 20)):
                x0 = AX + travel * 1.0 + 24 + 10 * i
                d.rounded_rectangle([x0 * SS, (yy - 2.5) * SS, (x0 + ln - 6 * i) * SS, (yy + 2.5) * SS],
                                    radius=int(2.5 * SS), fill=255)
        paint(img, m, WHITE, outline=3.5 - 1.2 * k)
        out.append(down(img))
    return strip(out)


SHEETS = {
    "fx_puff": sheet_puff,
    "fx_shard": sheet_shard,
    "fx_ring": sheet_ring,
    "fx_row": sheet_row,
    "fx_spark": sheet_spark,
    "fx_boom": sheet_boom,
    "fx_wind": sheet_wind,
    "fx_swirl": sheet_swirl,
    "fx_debris": sheet_debris,
    "fx_bubble": sheet_bubble,
    "fx_warn": sheet_warn,
    "fx_bolt": sheet_bolt,
    "fx_rope": sheet_rope,
    "fx_land": sheet_land,
}


def main() -> None:
    import sys
    only = [a for a in sys.argv[1:] if not a.startswith("-")]  # 이름을 주면 그 시트만 굽는다 (예: fx_land)
    os.makedirs(OUT, exist_ok=True)
    made = []
    for name, fn in SHEETS.items():
        if only and name not in only:
            continue
        img = fn()
        img.save(os.path.join(OUT, name + ".png"), optimize=True)
        made.append((name, img))
        print(f"{name}.png  {img.width}x{img.height}")
    # 점검 그림: 어두운 판 위에 시트마다 한 줄 (흰 면 시트는 블록 색 하나로 물들여 본다)
    pad = 12
    W = max(i.width for _, i in made) + pad * 2
    H = sum(i.height + pad for _, i in made) + pad
    sheet = Image.new("RGBA", (W, H), (31, 42, 74, 255))
    y = pad
    for name, img in made:
        sheet.alpha_composite(img, (pad, y))
        y += img.height + pad
    shots = os.path.join(ROOT, ".tmp_shots")
    os.makedirs(shots, exist_ok=True)
    sheet.save(os.path.join(shots, "fx_sheets.png"))
    print("check: .tmp_shots/fx_sheets.png")


if __name__ == "__main__":
    main()
