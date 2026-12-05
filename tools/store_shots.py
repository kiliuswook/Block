# 플레이 스토어 휴대전화 스크린샷(1080x1920)과 그래픽 이미지(1024x500)를 만든다.
# 입력: tests/mobile_shots.tscn 이 찍은 <shots>/<화면>@1080x1920.png
# 사용: python tools/store_shots.py <shots 폴더> <출력 폴더>
import os, sys
from PIL import Image, ImageDraw, ImageFont, ImageFilter

HERE = os.path.dirname(os.path.abspath(__file__))
FONTS = os.path.join(HERE, "..", "shared", "assets", "fonts")
LOGO = os.path.join(HERE, "..", "shared", "assets", "ui", "logo")
SKY = (149, 223, 255)
INK = (44, 27, 23)
BROWN = (110, 62, 30)
W, H = 1080, 1920

# (화면, 위 줄, 아래 줄) — 순서가 스토어 순서
SHOTS = [
    ("endless", "용암을 피해", "블록 계단을 쌓아 올라가요"),
    ("classic", "줄을 지우면", "다음 스테이지로!"),
    ("gacha", "캡슐 뽑기로", "새 냥이를 만나요"),
    ("chars", "냥이를 모을수록", "4단계까지 자라요"),
    ("gacha_result", "제빵사부터 별지기까지", "개성 넘치는 냥이들"),
    ("ranks_weekly", "주간 랭킹에 도전하고", "보상을 받아요"),
]


def font(size, w="8ExtraBold"):
    p = os.path.join(FONTS, f"Paperlogy-{w}.ttf")
    if not os.path.exists(p):
        p = os.path.join(FONTS, "Paperlogy-7Bold.ttf")
    return ImageFont.truetype(p, size)


def clean(name, im):
    if name == "classic":
        # 디버그 캡처에만 있는 '다음 LEVEL (테스트)' 버튼을 옆 덱 무늬로 덮는다 (731x1300 기준)
        sx = im.width / 731
        box = [int(v * sx) for v in (20, 960, 225, 1020)]
        patch = im.crop((box[0] + 220 * sx, box[1], box[2] + 220 * sx, box[3]))
        im.paste(patch, (box[0], box[1]))
    return im


def rounded(im, r):
    m = Image.new("L", im.size, 0)
    ImageDraw.Draw(m).rounded_rectangle((0, 0, im.width - 1, im.height - 1), r, fill=255)
    out = Image.new("RGBA", im.size)
    out.paste(im, (0, 0), m)
    return out


def phone(name, top, bottom, src, out):
    im = clean(name, Image.open(src).convert("RGB"))
    c = Image.new("RGB", (W, H), SKY)
    d = ImageDraw.Draw(c)
    f1, f2 = font(78), font(92)
    for i, (t, f, col) in enumerate(((top, f1, BROWN), (bottom, f2, INK))):
        y = 110 + i * 112
        tw = d.textlength(t, font=f)
        d.text(((W - tw) / 2, y), t, font=f, fill=col, stroke_width=0)
    sh = 1500
    sw = int(im.width * sh / im.height)
    shot = rounded(im.resize((sw, sh), Image.LANCZOS), 48)
    x, y = (W - sw) // 2, 372
    shadow = Image.new("RGBA", (sw + 60, sh + 60), (0, 0, 0, 0))
    ImageDraw.Draw(shadow).rounded_rectangle((30, 40, sw + 30, sh + 40), 56, fill=(30, 60, 90, 90))
    shadow = shadow.filter(ImageFilter.GaussianBlur(14))
    c.paste(shadow, (x - 30, y - 30), shadow)
    d.rounded_rectangle((x - 12, y - 12, x + sw + 11, y + sh + 11), 58, fill=INK)
    c.paste(shot, (x, y), shot)
    c.save(out)


def logo(splash):
    # 스플래시 캡처에서 로고만 오려 낸다: 굵은 검은 외곽선 바깥을 위·아래·좌·우에서 훑어 지운다
    im = Image.open(splash).convert("RGB")
    sx = im.width / 731
    im = im.crop([int(v * sx) for v in (60, 245, 672, 655)])
    w, h = im.size
    px = im.load()
    dark = lambda x, y: sum(px[x, y]) < 150
    out = [[False] * w for _ in range(h)]
    for y in range(h):
        for rng in (range(w), range(w - 1, -1, -1)):
            for x in rng:
                if dark(x, y):
                    break
                out[y][x] = True
    for x in range(w):
        for rng in (range(h), range(h - 1, -1, -1)):
            for y in rng:
                if dark(x, y):
                    break
                out[y][x] = True
    m = Image.new("L", (w, h), 255)
    mp = m.load()
    for y in range(h):
        for x in range(w):
            if out[y][x]:
                mp[x, y] = 0
    res = im.convert("RGBA")
    res.putalpha(m.filter(ImageFilter.MinFilter(3)))
    return res


def feature(shots, out):
    sp = os.path.join(shots, "splash@1080x1920.png")
    bgsrc = Image.open(sp).convert("RGB")
    k = bgsrc.width / 731
    c = bgsrc.crop([int(v * k) for v in (0, 700, 731, 1057)]).resize((1024, 500), Image.LANCZOS)
    lg = logo(sp)
    s = min(560 / lg.width, 340 / lg.height)
    lg = lg.resize((int(lg.width * s), int(lg.height * s)), Image.LANCZOS)
    c.paste(lg, (40 + (560 - lg.width) // 2, 24), lg)
    d = ImageDraw.Draw(c)
    t = "블록을 밟고 탈출하는 큐브 냥이"
    f = font(40)
    d.rounded_rectangle((60, 388, 580, 456), 34, fill=(255, 255, 255))
    d.text((40 + (560 - d.textlength(t, font=f)) / 2, 400), t, font=f, fill=INK)
    for i, n in enumerate(("endless", "chars")):
        im = Image.open(os.path.join(shots, n + "@1080x1920.png")).convert("RGB")
        h = 440
        w = int(im.width * h / im.height)
        im = rounded(im.resize((w, h), Image.LANCZOS), 22)
        x = 640 + i * 190
        y = 30 + i * 20
        d.rounded_rectangle((x - 6, y - 6, x + w + 5, y + h + 5), 26, fill=INK)
        c.paste(im, (x, y), im)
    c.save(out)


if __name__ == "__main__":
    shots, outd = sys.argv[1], sys.argv[2]
    os.makedirs(os.path.join(outd, "screenshots"), exist_ok=True)
    for i, (n, a, b) in enumerate(SHOTS, 1):
        phone(n, a, b, os.path.join(shots, n + "@1080x1920.png"), os.path.join(outd, "screenshots", f"{i}-{n}.png"))
    feature(shots, os.path.join(outd, "feature-graphic-1024x500.png"))
    print("ok", outd)
