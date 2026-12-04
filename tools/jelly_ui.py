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


# 2차 (2026-12-04 저녁, 시안 B 그대로 맞추기): 원본 art_src/ui_jelly_20261204/raw2/
RAW2 = ROOT.parent / "art_src" / "ui_jelly_20261204" / "raw2"
SPEC2 = {
	"glass_panel": (360, 0.17, 0.17, 0.17),
	"tile_pink": (200, 0.24, 0.24, 0.24),
	"tile_blue": (200, 0.24, 0.24, 0.24),
	"tile_yellow": (200, 0.24, 0.24, 0.24),
	"tile_gray": (200, 0.24, 0.24, 0.24),
	"tile_green": (200, 0.24, 0.24, 0.24),
	"tile_peach": (200, 0.24, 0.24, 0.24),
	"circle_blue": (192, 0.5, 0.5, 0.5),
	"circle_white": (192, 0.5, 0.5, 0.5),
	"circle_pink": (192, 0.5, 0.5, 0.5),
	"topbar_glass": (96, 0.5, 0.45, 0.45),
	"tabbar_glass": (96, 0.5, 0.45, 0.45),
	"bar_track": (48, 0.5, 0.42, 0.42),
	"bar_fill": (48, 0.5, 0.42, 0.42),
	"field_cream": (128, 0.36, 0.36, 0.36),
}
CUT2 = 110  # 2차 그림은 바깥에 빛 번짐이 있어 더 세게 자른다


def clean(im: Image.Image, cut: int = 40) -> Image.Image:
	im = im.convert("RGBA")
	px = im.load()
	w, h = im.size
	for y in range(h):
		for x in range(w):
			r, g, b, a = px[x, y]
			if a < cut:
				px[x, y] = (0, 0, 0, 0)
	return im.crop(im.getbbox())


def backdrop() -> None:
	"""로비 배경: 1080×1920 로 맞추고 무지개 결을 흰색으로 25% 눌러 시안처럼 옅게."""
	im = Image.open(RAW2 / "bg_lobby.png").convert("RGB").resize((1080, 1920), Image.LANCZOS)
	im = Image.blend(im, Image.new("RGB", im.size, (255, 255, 255)), 0.25)
	im.save(OUT / "bg_lobby.jpg", quality=90)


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
	jobs = [(RAW, n, s, 40) for n, s in SPEC.items()] + [(RAW2, n, s, CUT2) for n, s in SPEC2.items()]
	for raw, name, (th, mx, mt, mb), cut in jobs:
		im = clean(Image.open(raw / f"{name}.png"), cut)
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
	backdrop()


if __name__ == "__main__":
	main()
