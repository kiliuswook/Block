"""젤리 UI 리소스 다듬기 (2026-12-04, B안 '말랑 젤리').

원본: E:/WonderWheel/Games/CatTris/art_src/ui_jelly_20261204/raw/*.png (힉스필드 gpt_image_2_5, 투명 배경)
결과: shared/assets/ui/jelly/<이름>.png + jelly_margins.txt (9칸 자르기 여백, 텍스처 px)

하는 일: 반투명 찌꺼기(알파 < 40)를 지우고 → 그림만 남게 딱 자르고 → 정해 둔 높이로 줄인다.
여백 값은 그림 모양(알약 끝 둥근 정도)에서 비율로 정한다. 게임 쪽은 core/scripts/jelly_box.gd 가 읽는다.

    python tools/jelly_ui.py
"""
from pathlib import Path
from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
RAW = ROOT.parent / "art_src" / "ui_jelly_20261204" / "raw"
OUT = ROOT / "shared" / "assets" / "ui" / "jelly"

# 이름: (목표 높이, 가로 여백 비율(높이 기준), 위 여백 비율, 아래 여백 비율)
SPEC = {
	"btn_green": (128, 0.50, 0.42, 0.42),
	"btn_yellow": (128, 0.50, 0.42, 0.42),
	"btn_pink": (128, 0.50, 0.42, 0.42),
	"btn_blue": (128, 0.50, 0.42, 0.42),
	"btn_white": (128, 0.50, 0.42, 0.42),
	"btn_gray": (128, 0.50, 0.42, 0.42),
	"btn_red": (128, 0.50, 0.42, 0.42),
	"panel": (360, 0.17, 0.17, 0.17),
	"circle": (192, 0.5, 0.5, 0.5),
	"tabbar": (96, 0.5, 0.45, 0.45),
	"topbar": (96, 0.5, 0.45, 0.45),
}


def clean(im: Image.Image) -> Image.Image:
	im = im.convert("RGBA")
	px = im.load()
	w, h = im.size
	for y in range(h):
		for x in range(w):
			r, g, b, a = px[x, y]
			if a < 40:
				px[x, y] = (0, 0, 0, 0)
	return im.crop(im.getbbox())


# 흰 판·흰 버튼은 원본이 살짝 분홍빛이라 화면 전체가 분홍으로 보인다 — 밝고 색이 옅은 칸만 따뜻한 흰색으로 돌린다.
NEUTRAL = {"panel", "btn_white"}


def neutral(im: Image.Image) -> Image.Image:
	px = im.load()
	w, h = im.size
	for y in range(h):
		for x in range(w):
			r, g, b, a = px[x, y]
			if a and min(r, g, b) > 170 and max(r, g, b) - min(r, g, b) < 45:
				lum = (r + g + b) / 3
				px[x, y] = (min(255, round(lum + 4)), min(255, round(lum + 2)), round(lum - 4), a)
	return im


def main() -> None:
	OUT.mkdir(parents=True, exist_ok=True)
	lines = []
	for name, (th, mx, mt, mb) in SPEC.items():
		im = clean(Image.open(RAW / f"{name}.png"))
		if name in NEUTRAL:
			im = neutral(im)
		w = round(im.width * th / im.height)
		im = im.resize((w, th), Image.LANCZOS)
		im.save(OUT / f"{name}.png")
		l = r = int(round(th * mx))
		t, b = int(round(th * mt)), int(round(th * mb))
		l = r = min(l, w // 2 - 1)
		lines.append(f"{name} {w} {th} {l} {t} {r} {b}")
		print(name, (w, th), "margins", l, t, r, b)
	(OUT / "jelly_margins.txt").write_text("\n".join(lines) + "\n", encoding="utf-8")


if __name__ == "__main__":
	main()
