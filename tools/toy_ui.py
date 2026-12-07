"""토이 UI 리소스 다듬기 (2026-12-07, E안 '말랑 3D 토이').

원본: E:/WonderWheel/Games/CatTris/art_src/ui_toy_20261207/raw/*.png (힉스필드 gpt_image_2_5, 투명 배경)
결과: shared/assets/ui/toy/<이름>.png(+ bg_*.jpg) + toy_margins.txt, 그리고 ui_kit.gd 의
TOY_MARGINS · TOY_FACE 를 이 스크립트가 직접 고쳐 쓴다.

블록(tools/block_ui.py)·젤리와 같은 이름으로 만든다 — 그리는 코드는 하나이고 스킨 폴더만 바뀐다.
돌기는 없다(토이는 말랑한 비닐 장난감). 판 그림은 가운데가 반투명하게 나오는 일이 있어
줄마다 왼쪽~오른쪽 끝 사이를 안쪽 색으로 메운다.

    python tools/toy_ui.py
"""
from pathlib import Path
import re
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parent.parent
RAW = ROOT.parent / "art_src" / "ui_toy_20261207" / "raw"
OUT = ROOT / "shared" / "assets" / "ui" / "toy"
UI_KIT = ROOT / "core" / "scripts" / "ui_kit.gd"

# 결과 이름: (원본, 목표 높이, 옆 여백(높이 비), 위, 아래, 안쪽 면 키)
SPEC = {
	"btn_green": ("btn_green", 128, 0.5, 0.42, 0.46, "btn"),
	"btn_yellow": ("btn_yellow", 128, 0.5, 0.42, 0.46, "btn"),
	"btn_pink": ("btn_pink", 128, 0.5, 0.42, 0.46, "btn"),
	"btn_blue": ("btn_blue", 128, 0.5, 0.42, 0.46, "btn"),
	"btn_white": ("btn_white", 128, 0.5, 0.42, 0.46, "btn"),
	"btn_gray": ("btn_gray", 128, 0.5, 0.42, 0.46, "btn"),
	"btn_red": ("btn_red", 128, 0.5, 0.42, 0.46, "btn"),
	"btn_lilac": ("btn_lilac", 128, 0.5, 0.42, 0.46, "btn"),
	"field_cream": ("btn_white", 128, 0.5, 0.42, 0.46, ""),
	"glass_panel": ("glass_panel", 360, 0.0, 0.0, 0.0, "glass_panel"),  # 여백은 테를 재서 정한다
	"tile_pink": ("tile_white", 200, 0.26, 0.26, 0.28, "tile"),
	"tile_blue": ("tile_white", 200, 0.26, 0.26, 0.28, "tile"),
	"tile_green": ("tile_white", 200, 0.26, 0.26, 0.28, "tile"),
	"tile_peach": ("tile_white", 200, 0.26, 0.26, 0.28, "tile"),
	"tile_yellow": ("tile_yellow", 200, 0.0, 0.0, 0.0, "tile_yellow"),
	"tile_gray": ("tile_gray", 200, 0.26, 0.26, 0.28, ""),
	"circle_white": ("circle_white", 192, 0.5, 0.5, 0.5, "circle"),
	"circle_blue": ("circle_blue", 192, 0.5, 0.5, 0.5, ""),
	"circle_pink": ("circle_pink", 192, 0.5, 0.5, 0.5, ""),
	"tabbar_glass": ("tabbar_glass", 96, 0.5, 0.44, 0.44, "tabbar_glass"),
	"bar_track": ("bar_track", 48, 0.5, 0.42, 0.42, ""),
	"bar_fill": ("bar_fill", 48, 0.5, 0.42, 0.42, ""),
}
ICONS = ["art_jump", "art_rotate", "art_drop", "art_check", "art_lock", "art_pencil", "art_play",
		"art_crown", "art_sparkle", "art_trophy", "tab_shop", "tab_play", "tab_gacha"]
CUT = 60


def clean(im: Image.Image, cut: int = CUT) -> Image.Image:
	im = im.convert("RGBA")
	px = im.load()
	w, h = im.size
	for y in range(h):
		for x in range(w):
			if px[x, y][3] < cut:
				px[x, y] = (0, 0, 0, 0)
	return im.crop(im.getbbox())


CREAM = (253, 245, 226)


def fill_rows(im: Image.Image, c=CREAM) -> Image.Image:
	"""줄마다 불투명 왼끝~오른끝 사이를 c 로 메운다 (판 가운데 반투명 구멍 — 2026-12-07 판 그림 가운데가 비어 나왔다)."""
	w, h = im.size
	a = im.getchannel("A").load()
	fill = Image.new("RGBA", im.size, (0, 0, 0, 0))
	fp = fill.load()
	for y in range(h):
		if a[int(w * 0.22), y] < 200 and a[int(w * 0.78), y] < 200:
			continue  # 귀만 있는 윗줄 등 — 판 몸이 아닌 줄은 메우지 않는다
		xs = [x for x in range(w) if a[x, y] > 200]
		if len(xs) < 2:
			continue
		for x in range(xs[0], xs[-1] + 1):
			fp[x, y] = (c[0], c[1], c[2], 255)
	fill.alpha_composite(im)
	return fill


def rim(im: Image.Image) -> list:
	"""테 두께 [왼, 위, 오, 아래]: 가운데 줄·열에서 안쪽 면 색(가운데 색)과 가까워지는 곳."""
	w, h = im.size
	cx, cy = w // 2, int(h * 0.55)
	ref = CREAM

	def near(p) -> bool:
		return p[3] > 200 and sum(abs(p[i] - ref[i]) for i in range(3)) < 40

	def scan(points) -> int:
		for k, (x, y) in enumerate(points):
			if near(im.getpixel((x, y))):
				return k
		return 0
	l = scan([(x, cy) for x in range(w)])
	r = scan([(x, cy) for x in range(w - 1, -1, -1)])
	t = scan([(cx, y) for y in range(h)])
	b = scan([(cx, y) for y in range(h - 1, -1, -1)])
	return [l, t, r, b]


def main() -> None:
	OUT.mkdir(parents=True, exist_ok=True)
	lines, margins, faces = [], [], {}
	for name, (src, th, mx, mt, mb, face) in SPEC.items():
		im = clean(Image.open(RAW / f"{src}.png"))
		if name in ("glass_panel", "tile_yellow"):
			im = fill_rows(im)
			if name == "glass_panel":  # 가운데 얼룩(반투명 어두운 구멍)을 크림 판으로 덮는다
				f = rim(im)
				d = ImageDraw.Draw(im)
				d.rounded_rectangle((f[0] + 8, f[1] + 8, im.width - f[2] - 9, im.height - f[3] - 9),
						radius=int(im.width * 0.05), fill=CREAM + (255,))
		elif not name.startswith("btn") and name != "field_cream":
			im = fill_rows(im, im.getpixel((im.width // 2, int(im.height * 0.45)))[:3])
		w = round(im.width * th / im.height)
		im = im.resize((w, th), Image.LANCZOS)
		im.save(OUT / f"{name}.png")
		if mx == 0.0:  # 테를 잰다 — 여백은 테보다 조금 안쪽까지, 안쪽 면은 테 안쪽
			f = rim(im)
			l, t, r, b = f[0] + 14, f[1] + 14, f[2] + 14, f[3] + 14
		else:
			l = r = min(int(round(th * mx)), w // 2 - 1)
			t, b = int(round(th * mt)), int(round(th * mb))
			s = th / 128.0
			f = {"btn": [round(14 * s), round(10 * s), round(14 * s), round(20 * s)],
				"tile": [16, 14, 16, 26], "circle": [24, 20, 24, 34],
				"tabbar_glass": [16, 12, 16, 18]}.get(face, [])
		if face and face not in faces:
			faces[face] = f
		lines.append(f"{name} {w} {th} {l} {t} {r} {b}")
		margins.append(f'\t"{name}": [{l}, {t}, {r}, {b}],')
		print(name, (w, th), (l, t, r, b), f)
	for name in ICONS:
		im = clean(Image.open(RAW / f"{name}.png"))
		side = max(im.size)
		sq = Image.new("RGBA", (side, side), (0, 0, 0, 0))
		sq.paste(im, ((side - im.width) // 2, (side - im.height) // 2))
		sq.resize((256, 256), Image.LANCZOS).save(OUT / f"{name}.png")
	for name, size in (("art_block", 128), ("art_bedrock", 128)):
		im = clean(Image.open(RAW / f"{name}.png"))
		im = fill_rows(im, im.getpixel((im.width // 2, im.height // 2))[:3])
		im.resize((size, size), Image.LANCZOS).save(OUT / f"{name}.png")
	for name in ("bg_lobby", "bg_game"):
		im = Image.open(RAW / f"{name}.png").convert("RGB")
		k = max(1080 / im.width, 1920 / im.height)
		im = im.resize((round(im.width * k), round(im.height * k)), Image.LANCZOS)
		x, y = (im.width - 1080) // 2, (im.height - 1920) // 2
		im.crop((x, y, x + 1080, y + 1920)).save(OUT / f"{name}.jpg", quality=88)
	(OUT / "toy_margins.txt").write_text("\n".join(lines) + "\n", encoding="utf-8")
	src = UI_KIT.read_text(encoding="utf-8")
	src = re.sub(r"(const TOY_MARGINS := \{\n)(.*?)(\n\})", lambda m: m.group(1) + "\n".join(margins) + m.group(3),
			src, count=1, flags=re.S)
	face_lines = "\n".join(f'\t"{k}": {v},' for k, v in faces.items())
	src = re.sub(r"(const TOY_FACE := \{\n)(.*?)(\n\})", lambda m: m.group(1) + face_lines + m.group(3),
			src, count=1, flags=re.S)
	UI_KIT.write_text(src, encoding="utf-8")
	print("ui_kit.gd TOY_MARGINS / TOY_FACE updated")


if __name__ == "__main__":
	main()
