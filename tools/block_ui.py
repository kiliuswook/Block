"""블록 UI 리소스 다듬기 (2026-12-04, D안 '장난감 블록').

원본: E:/WonderWheel/Games/CatTris/art_src/ui_block_20261204/raw/*.png (힉스필드 gpt_image_2_5, 투명 배경)
결과: shared/assets/ui/block/<이름>.png + block_margins.txt, 그리고 ui_kit.gd 의 BLOCK_MARGINS 에 붙일 줄.

젤리(tools/jelly_ui.py)와 같은 이름으로 만든다 — 그리는 코드는 하나이고 스킨 폴더만 바뀐다.
버튼 윗변의 돌기는 그림에 넣지 않았다(늘리면 찌그러진다). jelly_box.gd 가 코드로 원통을 그리고,
여기서 잰 버튼 몸 색(5번째 칸)으로 칠한다. (1차의 stud.png·ear.png 는 2026-12-04 2차에서 뺐다 — stud()/ear() 는 기록용으로만 남김)

    python tools/block_ui.py
"""
from pathlib import Path
from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
RAW = ROOT.parent / "art_src" / "ui_block_20261204" / "raw"
OUT = ROOT / "shared" / "assets" / "ui" / "block"

# 결과 이름: (원본 이름, 목표 높이, 가로 여백 비율(높이 기준), 위, 아래, 돌기 색을 잴까)
SPEC = {
	"btn_green": ("btn_green", 128, 0.36, 0.36, 0.40, True),
	"btn_yellow": ("btn_yellow", 128, 0.36, 0.36, 0.40, True),
	"btn_pink": ("btn_pink", 128, 0.36, 0.36, 0.40, True),
	"btn_blue": ("btn_blue", 128, 0.36, 0.36, 0.40, True),
	"btn_white": ("btn_white", 128, 0.36, 0.36, 0.40, True),
	"btn_gray": ("btn_gray", 128, 0.36, 0.36, 0.40, True),
	"btn_red": ("btn_red", 128, 0.36, 0.36, 0.40, True),
	"field_cream": ("btn_yellow", 128, 0.36, 0.36, 0.40, False),
	"glass_panel": ("glass_panel", 360, 0.17, 0.27, 0.17, False),
	"tile_pink": ("tile_white", 200, 0.22, 0.22, 0.24, False),
	"tile_blue": ("tile_white", 200, 0.22, 0.22, 0.24, False),
	"tile_green": ("tile_white", 200, 0.22, 0.22, 0.24, False),
	"tile_peach": ("tile_white", 200, 0.22, 0.22, 0.24, False),
	"tile_yellow": ("tile_yellow", 200, 0.22, 0.30, 0.24, False),
	"tile_gray": ("tile_gray", 200, 0.22, 0.22, 0.24, False),
	"circle_white": ("circle_white", 192, 0.5, 0.5, 0.5, False),
	"circle_blue": ("circle_blue", 192, 0.5, 0.5, 0.5, False),
	"circle_pink": ("circle_pink", 192, 0.5, 0.5, 0.5, False),
	"tabbar_glass": ("tabbar_glass", 96, 0.45, 0.42, 0.42, False),
	"bar_track": ("bar_track", 48, 0.5, 0.42, 0.42, False),
	"bar_fill": ("bar_fill", 48, 0.5, 0.42, 0.42, False),
}
CUT = 100


def clean(im: Image.Image, cut: int = CUT) -> Image.Image:
	im = im.convert("RGBA")
	px = im.load()
	w, h = im.size
	for y in range(h):
		for x in range(w):
			if px[x, y][3] < cut:
				px[x, y] = (0, 0, 0, 0)
	return im.crop(im.getbbox())


def body_color(im: Image.Image) -> str:
	"""가운데 칸 평균 색 (조금 밝게) — 돌기를 물들일 색."""
	w, h = im.size
	box = im.crop((int(w * 0.3), int(h * 0.3), int(w * 0.7), int(h * 0.6))).convert("RGB")
	r, g, b = [sum(c) / len(c) for c in zip(*box.getdata())]
	k = 1.06
	return "#%02x%02x%02x" % tuple(min(255, round(v * k)) for v in (r, g, b))


def stud() -> None:
	"""돌기: 키를 70% 로 눌러 납작하게 (원본은 원통이 너무 길다)."""
	im = clean(Image.open(RAW / "stud.png"))
	im = im.resize((96, round(96 * im.height / im.width * 0.7)), Image.LANCZOS)
	im.save(OUT / "stud.png")


def ear() -> None:
	"""card_ears.png 의 왼쪽 귀: 몸 윗선보다 위(폭이 좁은 줄들)의 왼쪽 반."""
	im = clean(Image.open(RAW / "card_ears.png"))
	w, h = im.size
	a = im.getchannel("A").load()
	top = 0
	for y in range(h):
		if sum(1 for x in range(w) if a[x, y] > 0) > w * 0.85:
			top = y
			break
	# 귀 밑동이 몸 윗선 아래로 조금 묻히게 몇 줄 더 가져간다
	cut = im.crop((0, 0, w // 2, min(h, top + max(4, h // 30))))
	cut = cut.crop(cut.getbbox())
	cut = cut.resize((96, round(96 * cut.height / cut.width)), Image.LANCZOS)
	cut.save(OUT / "ear.png")


def backdrop() -> None:
	im = Image.open(RAW / "bg_lobby.png").convert("RGB").resize((1080, 1920), Image.LANCZOS)
	im.save(OUT / "bg_lobby.jpg", quality=90)


def main() -> None:
	OUT.mkdir(parents=True, exist_ok=True)
	lines, gd = [], []
	for name, (src, th, mx, mt, mb, studs) in SPEC.items():
		im = clean(Image.open(RAW / f"{src}.png"))
		w = round(im.width * th / im.height)
		im = im.resize((w, th), Image.LANCZOS)
		im.save(OUT / f"{name}.png")
		l = r = min(int(round(th * mx)), w // 2 - 1)
		t, b = int(round(th * mt)), int(round(th * mb))
		col = body_color(im) if studs else ""
		lines.append(f"{name} {w} {th} {l} {t} {r} {b} {col}".strip())
		gd.append(f'"{name}": [{l}, {t}, {r}, {b}' + (f', "{col}"' if col else "") + "],")
		print(name, (w, th), l, t, r, b, col)
	backdrop()
	(OUT / "block_margins.txt").write_text("\n".join(lines) + "\n", encoding="utf-8")
	print("\n# ui_kit.gd BLOCK_MARGINS\n" + "\n".join("\t" + g for g in gd))


if __name__ == "__main__":
	main()
