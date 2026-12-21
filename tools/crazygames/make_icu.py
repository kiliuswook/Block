"""CrazyGames 웹 빌드 전용 ICU 데이터 — 엔진 기본 icudt_godot.dat 에서 단어 사전(.dict)만 뺀다 (docs/systems/crazygames.md 9절).

    python tools/crazygames/make_icu.py <엔진이 넣은 icudt_godot.dat> tools/crazygames/icudt_godot.dat

뺀 것: cjdict(중·일 단어 사전) · thai · lao · khmer · burmese 사전 — 이 게임 13개 언어의 줄바꿈 규칙(.brk)은
사전을 쓰지 않는다(사전은 태국·라오·크메르·미얀마 문자 줄바꿈과 중·일 '구 단위' 줄바꿈에만 쓰인다).
나머지 항목(줄바꿈 규칙·정규화·언어 정보)은 그대로 둔다. ICU 공통 데이터 묶음 형식: 머리 + 목차(이름 위치, 데이터 위치) + 이름 + 데이터(16 바이트 정렬).
"""
import struct, sys

DROP = ("cjdict.dict", "thaidict.dict", "laodict.dict", "khmerdict.dict", "burmesedict.dict")


def main(src: str, dst: str) -> None:
	b = open(src, "rb").read()
	hs = struct.unpack("<H", b[0:2])[0]
	head, toc = b[:hs], b[hs:]
	cnt = struct.unpack("<I", toc[:4])[0]
	ents = [struct.unpack("<II", toc[4 + 8 * i:12 + 8 * i]) for i in range(cnt)]
	items = []
	for i, (no, do) in enumerate(ents):
		name = toc[no:toc.index(b"\0", no)]
		end = ents[i + 1][1] if i + 1 < cnt else len(toc)
		if not name.decode().endswith(DROP):
			items.append((name, toc[do:end]))
	n = len(items)
	names = b""
	name_off = []
	base = 4 + 8 * n
	for name, _ in items:
		name_off.append(base + len(names))
		names += name + b"\0"
	pos = base + len(names)
	pad = (-(hs + pos)) % 16
	body = b"\xaa" * pad
	pos += pad
	data_off = []
	for _, data in items:
		data_off.append(pos)
		body += data
		pos += len(data)
	out = head + struct.pack("<I", n) + b"".join(struct.pack("<II", a, c) for a, c in zip(name_off, data_off)) + names + body
	open(dst, "wb").write(out)
	print(len(b), "->", len(out), "items", cnt, "->", n)


if __name__ == "__main__":
	main(sys.argv[1], sys.argv[2])
