"""냥이 단계 그림을 "1단계 통그림 + 단계 파츠"로 묶는다 (2026-12-15 원더).

원더: "캐릭터 단계가 넘어가면서 파츠 이미지가 덮어써져야 해. 이미지를 단계별로 4개를 따로 쓰면
너무 비효율적이야. 다만 최적화를 위해 현재 단계의 캐릭터를 조립된 통이미지로 관리하는 것까지는 좋아."

그래서 단계 파츠가 있는 냥이는 2~4단계 완성 그림(charNN_t1~t3.png + gray/)을 지우고,
1단계 그림 charNN_t0.png(+ gray/) 위에 단계 파츠만 얹어 게임이 조립한다(cat_sprite.gd 의
_stage_texture — 조립한 통그림은 캐시에 둔다). 이 스크립트가 만드는 것:

  shared/assets/cats/stage/charNN/<z>_<단계>.png       단계 파츠 (그림 둘레만 잘라 냄)
  shared/assets/cats/stage/charNN/<z>_<단계>_gray.png  같은 파츠의 회청색 (잠금·쓰러짐)
  shared/assets/cats/stage/charNN/paws.png (+_gray)   배 소품 위에 다시 덮는 1단계 앞발 (기본 6종)
  core/scripts/stage_layouts.gd                       자리·보이는 단계·층 (자동 생성, 직접 고치지 말 것)

층(z): -1 = 몸 뒤(꼬리·등 소품), 0 = 몸 위·앞발 아래(배·가슴 소품 — 그 단계에 하나라도 있으면
앞발(paws)을 다시 덮는다), 1 = 맨 위(머리·얼굴 소품).

원본:
  기본 6종(char01~06)  shared/assets/cats/parts/charNN/<레이어>.png + layout.json — tiers 가 [0,1,2,3] 이
                        아닌 레이어가 단계 소품이다 (예전 tools/base_stages.py 와 같은 규칙)
  드라이브 14종        리소스/drive_chars/stage_parts/charNN_part1~3.png — 1·2는 맨 위, 3(꼬리)은 몸 뒤
                        (예전 tools/stage_parts.py 와 같은 규칙)

usage: python tools/stage_pack.py              모두 만들고, 예전 t1~t3 과 조립 결과를 비교만 한다
       python tools/stage_pack.py --delete     비교가 맞으면 예전 t1~t3(+gray, .import) 를 지운다
끝나면 Godot --import → python tools/image_budget.py → 다시 --import.
"""
import glob
import json
import os
import re
import sys

import numpy as np
from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from import_gen_cats import grayscale  # noqa: E402

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
CATS = os.path.join(ROOT, 'shared', 'assets', 'cats')
OUT = os.path.join(CATS, 'stage')
DRIVE_PARTS = os.path.join(ROOT, '리소스', 'drive_chars', 'stage_parts')
GD = os.path.join(ROOT, 'core', 'scripts', 'stage_layouts.gd')
ALL = [0, 1, 2, 3]


def over(dst, src):
	sa = src[..., 3:4] / 255
	da = dst[..., 3:4] / 255
	oa = sa + da * (1 - sa)
	rgb = (src[..., :3] * sa + dst[..., :3] * da * (1 - sa)) / np.maximum(oa, 1e-6)
	return np.dstack([rgb, oa * 255])


def load(p):
	return np.asarray(Image.open(p).convert('RGBA')).astype(np.float32)


def place(cid, name, v, shape):
	px = load(os.path.join(CATS, 'parts', cid, name + '.png'))
	if v.get('recolor') and v.get('tint'):
		px[..., :3] *= np.array([int(v['tint'][i:i + 2], 16) for i in (0, 2, 4)]) / 255.0
	out = np.zeros(shape + (4,), np.float32)
	h, w = px.shape[:2]
	x, y = v['x'], v['y']
	h, w = min(h, shape[0] - y), min(w, shape[1] - x)
	out[y:y + h, x:x + w] = px[:h, :w]
	return out


def groups_base(cid, t0):
	"""기본 6종: (z, 보이는 단계) 가 같은 레이어끼리 한 장으로 굽는다 + 앞발."""
	L = json.load(open(os.path.join(CATS, 'parts', cid, 'layout.json'), encoding='utf-8'))
	sh = t0.shape[:2]
	feet = np.zeros(sh, np.float32)
	for k in ('Cat_Feet_Outline', 'Cat_Feet_SkinFill', 'Cat_Feet_Pawpad'):
		if k in L:
			feet = np.maximum(feet, place(cid, k, dict(L[k], recolor=False), sh)[..., 3])
	paws = t0.copy()
	paws[..., 3] = np.minimum(t0[..., 3], feet)
	extra = sorted([k for k, v in L.items() if v['tiers'] != ALL], key=lambda k: L[k]['layer'])
	out = {}
	for k in extra:
		layer = L[k]['layer']
		z = -1 if layer < 20 else (0 if layer < 40 else 1)
		if 40 <= layer < 43:
			z = 1
		key = (z, tuple(L[k]['tiers']))
		img = out.get(key, np.zeros_like(t0))
		out[key] = over(img, place(cid, k, L[k], sh))
	return out, paws


def groups_drive(cid, t0):
	out = {}
	for k in (1, 2, 3):
		p = os.path.join(DRIVE_PARTS, '%s_part%d.png' % (cid, k))
		if os.path.exists(p):
			out[(-1 if k == 3 else 1, tuple(range(k, 4)))] = load(p)
	return out, None


def compose(t0, groups, paws, tier):
	"""게임(cat_sprite.gd _stage_image)과 같은 순서: 뒤 → 1단계 → 가운데 → (앞발) → 앞."""
	img = np.zeros_like(t0)
	on = [(z, im) for (z, tiers), im in sorted(groups.items(), key=lambda kv: kv[0][0]) if tier in tiers]
	for z, im in on:
		if z == -1:
			img = over(img, im)
	img = over(img, t0)
	mid = False
	for z, im in on:
		if z == 0:
			img = over(img, im)
			mid = True
	if mid and paws is not None:
		img = over(img, paws)
	for z, im in on:
		if z == 1:
			img = over(img, im)
	return img


def save_trim(cid, name, img):
	arr = np.clip(np.round(img), 0, 255).astype(np.uint8)
	ys, xs = np.nonzero(arr[..., 3])
	if len(xs) == 0:
		return None
	x0, y0, x1, y1 = xs.min(), ys.min(), xs.max() + 1, ys.max() + 1
	crop = arr[y0:y1, x0:x1]
	d = os.path.join(OUT, cid)
	os.makedirs(d, exist_ok=True)
	Image.fromarray(crop, 'RGBA').save(os.path.join(d, name + '.png'), optimize=True)
	Image.fromarray(grayscale(crop), 'RGBA').save(os.path.join(d, name + '_gray.png'), optimize=True)
	return int(x0), int(y0)


def main():
	delete = '--delete' in sys.argv
	cats = {}
	for n in range(1, 7):
		cats['char%02d' % n] = groups_base
	for p in glob.glob(os.path.join(DRIVE_PARTS, 'char*_part*.png')):
		cats[re.match(r'(char\d+)_part', os.path.basename(p)).group(1)] = groups_drive
	rows = []
	bad = []
	saved = 0
	for cid in sorted(cats):
		t0 = load(os.path.join(CATS, cid + '_t0.png'))
		groups, paws = cats[cid](cid, t0)
		ents = []
		# 그리는 순서 그대로 적는다 (층 → 같은 층은 원본 레이어 순서) — 게임은 이 목록 순서대로 얹는다.
		for (z, tiers), im in sorted(groups.items(), key=lambda kv: kv[0][0]):
			name = '%s_%d' % ({-1: 'back', 0: 'mid', 1: 'front'}[z], tiers[0])
			at = save_trim(cid, name, im)
			if at:
				ents.append('{"n": "%s", "at": Vector2(%d, %d), "z": %d, "tiers": %s}' % (name, at[0], at[1], z, list(tiers)))
		paws_at = save_trim(cid, 'paws', paws) if paws is not None and any(z == 0 for z, _ in groups) else None
		rows.append('\t"%s": {"parts": [%s], "paws": %s},' % (
				cid, ', '.join(ents), 'Vector2(%d, %d)' % paws_at if paws_at else 'null'))
		# 예전 단계 그림과 비교 — 조립 결과가 같아야 지울 수 있다.
		for t in (1, 2, 3):
			old = os.path.join(CATS, '%s_t%d.png' % (cid, t))
			if not os.path.exists(old):
				continue
			got = np.clip(np.round(compose(t0, groups, paws, t)), 0, 255)
			ref = load(old)
			diff = np.abs(got - ref).max(2) > 8
			n_bad = int(diff.sum())
			print('%s t%d: 다른 px %d' % (cid, t, n_bad))
			if n_bad > 200:
				bad.append('%s_t%d' % (cid, t))
	src = ('extends RefCounted\n'
		'## 자동 생성 — tools/stage_pack.py. 직접 고치지 말 것.\n'
		'## 냥이 단계 파츠: 1단계 그림(charNN_t0.png) 위에 단계마다 얹는 파츠의 자리(캔버스 좌표)·층·보이는 단계.\n'
		'## z: -1 몸 뒤 · 0 몸 위·앞발 아래(있으면 paws 를 다시 덮는다) · 1 맨 위. 그림은 shared/assets/cats/stage/<id>/.\n\n'
		'const STAGES := {\n' + '\n'.join(rows) + '\n}\n')
	open(GD, 'w', encoding='utf-8', newline='\n').write(src)
	print('냥이 %d종 → %s' % (len(rows), os.path.relpath(GD, ROOT)))
	if bad:
		print('어긋남:', bad)
		return 1
	if delete:
		for cid in cats:
			for t in (1, 2, 3):
				for sub in ('', 'gray/'):
					for ext in ('', '.import'):
						p = os.path.join(CATS, sub + '%s_t%d.png%s' % (cid, t, ext))
						if os.path.exists(p):
							saved += os.path.getsize(p) if not ext else 0
							os.remove(p)
		print('지운 단계 그림 %.1f MB' % (saved / 1e6))
	return 0


if __name__ == '__main__':
	sys.exit(main())
