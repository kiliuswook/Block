"""CrazyGames 웹 빌드 전용 글꼴 서브셋을 만든다 (docs/systems/crazygames.md 9절).

    python tools/crazygames/make_fonts.py      # dev 폴더에서

- kr.otf   : NotoSansKR-Regular.otf 에서 Paperlogy 가 이미 덮는 한글 완성형을 빼고, 13개 언어 번역 글자 +
             라틴·키릴·그리스·기호 + 가나 + 상용 한자(GB2312 1급 · JIS 1수준 · Big5 상용자 중 이 글꼴에 있는 것)만 남긴다.
- tc.ttf   : 번역 글자 중 kr.otf 에 없는 한자 — Noto Sans TC (냠냠미로 .art/fonts_original/noto_dl, wght 400 으로 고정)
- sc.ttf   : 그래도 없는 간체 — Noto Sans SC (구글 폰트, fonts_src/NotoSansSC-wght.ttf, wght 400)
- jp.ttf   : 그래도 없는 일본어 신자체 — Noto Sans JP (구글 폰트, fonts_src/NotoSansJP-wght.ttf, wght 400).
             2026-12-21 지금은 SC 가 対·価·様 같은 신자체도 다 갖고 있어 0자 — 파일을 만들지 않는다
  fonts_src/ 의 원본 두 개는 크기가 커서 git 에 넣지 않는다(.gitignore). 없으면
  https://raw.githubusercontent.com/google/fonts/main/ofl/notosanssc/NotoSansSC%5Bwght%5D.ttf ,
  .../ofl/notosansjp/NotoSansJP%5Bwght%5D.ttf 에서 받아 그 이름으로 둔다.
- latin.ttf: Paperlogy·Noto KR 에 없는 라틴 확장(ą ę ł ğ ı …) — Noto Sans (냠냠미로 flutter/fonts/NotoSansVi-VF, wght 400)
모두 SIL OFL 1.1 (fonts/OFL.txt). 빌드 때 tools/crazygames/export_plugin 이 NotoSansKR 자리에 kr.otf 를 넣고
나머지를 그 폴백으로 단다 — 앱·m/ 빌드는 그대로다.
"""
import csv, glob, os, sys
from fontTools.ttLib import TTFont
from fontTools import subset
from fontTools.varLib import instancer

NYAM = "E:/WonderWheel/Games/NyamNyamMaze/dev"
OUT = "tools/crazygames/fonts"


def rng(a, b):
	return {chr(i) for i in range(a, b + 1)}


def enc(codec, hi, lo):
	s = set()
	for a in hi:
		for b in lo:
			try:
				s.add(bytes([a, b]).decode(codec))
			except Exception:
				pass
	return s


def cut(font, chars, out):
	o = subset.Options()
	o.layout_features = ["*"]
	o.name_IDs = ["*"]
	o.notdef_outline = True
	o.hinting = False
	s = subset.Subsetter(o)
	s.populate(unicodes=sorted(ord(c) for c in chars))
	s.subset(font)
	font.save(out)
	return os.path.getsize(out)


def static(path):
	f = TTFont(path)
	if "fvar" in f:
		f = instancer.instantiateVariableFont(f, {a.axisTag: (400 if a.axisTag == "wght" else a.defaultValue) for a in f["fvar"].axes})
	return f


def main() -> None:
	text = set()
	for f in glob.glob("shared/locale/*.csv"):
		for row in csv.reader(open(f, encoding="utf-8")):
			for cell in row[1:]:
				text |= set(cell)
	text = {c for c in text if 0x20 <= ord(c) < 0x1F000}
	base = (rng(0x20, 0x7E) | rng(0xA0, 0x24F) | rng(0x370, 0x3FF) | rng(0x400, 0x52F) | rng(0x1E00, 0x1EFF)
			| rng(0x2000, 0x206F) | rng(0x2100, 0x21FF) | rng(0x2460, 0x24FF) | rng(0x25A0, 0x26FF)
			| rng(0x3000, 0x30FF) | rng(0x3130, 0x318F) | rng(0x31F0, 0x31FF) | rng(0xFF00, 0xFFEF))
	han = (enc("gb2312", range(0xB0, 0xD8), range(0xA1, 0xFF)) | enc("euc_jp", range(0xB0, 0xD0), range(0xA1, 0xFF))
			| enc("big5", range(0xA4, 0xC7), list(range(0x40, 0x7F)) + list(range(0xA1, 0xFF))))
	paper = TTFont("shared/assets/fonts/Paperlogy-4Regular.ttf").getBestCmap()
	kr = TTFont("shared/assets/fonts/NotoSansKR-Regular.otf")
	krc = kr.getBestCmap()
	want = text | base | han
	keep = {c for c in want if ord(c) in krc and not (0xAC00 <= ord(c) <= 0xD7A3 and ord(c) in paper)}
	n = cut(kr, keep, OUT + "/kr.otf")
	print("kr.otf", len(keep), "글자", n, "B")
	left = {c for c in text if ord(c) > 0x7F and ord(c) not in krc and ord(c) not in paper}
	for name, src in [("latin.ttf", NYAM + "/flutter/fonts/NotoSansVi-VF.ttf"),
			("tc.ttf", NYAM + "/.art/fonts_original/noto_dl/NotoSansTC[wght].ttf"),
			("sc.ttf", "tools/crazygames/fonts_src/NotoSansSC-wght.ttf"),
			("jp.ttf", "tools/crazygames/fonts_src/NotoSansJP-wght.ttf")]:
		f = static(src)
		cm = f.getBestCmap()
		got = {c for c in left if ord(c) in cm}
		if name == "latin.ttf":
			got = {c for c in got if ord(c) < 0x2E80}
		if not got and name == "jp.ttf":
			print(name, "0 글자 — 만들지 않음")
			continue
		n = cut(f, got | {" "}, OUT + "/" + name)
		left -= got
		print(name, len(got), "글자", n, "B")
	print("남은 글자", len(left), "".join(sorted(left)))


if __name__ == "__main__":
	sys.stdout.reconfigure(encoding="utf-8")
	main()
