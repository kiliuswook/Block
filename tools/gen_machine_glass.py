"""뽑기 기계 유리 반사광만 떼어 낸다: machine_<k>.png → machine_<k>_glass.png
캡슐을 유리 '안'에 보이게 하려고 캡슐 위에 다시 얹는 층이다 (gacha_machine.gd).
실행: python tools/gen_machine_glass.py → godot --headless --import"""
import numpy as np
from PIL import Image, ImageFilter

DIR = "shared/assets/ui/"
# 돔 중심 x, y, 안쪽 반지름, 천장 y, 바닥 y (그림 픽셀 — gacha_machine.gd GEOM 과 같은 값)
GEOM = {"random": (271, 354, 244, 172, 520), "pick": (269, 368, 248, 176, 536),
        "can": (270, 366, 246, 176, 534)}
for k, (cx, cy, r, top, bot) in GEOM.items():
    a = np.array(Image.open(f"{DIR}machine_{k}.png").convert("RGBA")).astype(float)
    h, w = a.shape[:2]
    yy, xx = np.mgrid[0:h, 0:w]
    inside = ((xx - cx) ** 2 + (yy - cy) ** 2 < r * r) & (yy > top) & (yy < bot - 30) \
        & (abs(xx - cx) > 30)
    lum = a[..., :3].min(axis=2)
    al = np.clip((lum - 238) / 12, 0, 1) * (a[..., 3] / 255.0) * inside
    out = np.zeros((h, w, 4), np.uint8)
    out[..., :3] = 255
    out[..., 3] = (al * 225).astype(np.uint8)
    im = Image.fromarray(out)
    im.putalpha(im.getchannel("A").filter(ImageFilter.GaussianBlur(0.8)))
    im.save(f"{DIR}machine_{k}_glass.png")
    print(k, (al > 0.5).sum())
