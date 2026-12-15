"""[더 쓰지 않음 · 2026-12-15] 2~4단계 통그림을 굽지 않는다 — tools/stage_pack.py 가 단계 파츠를 묶고
게임이 1단계 그림 위에 조립한다(docs/systems/cat_stages.md). 이 파일은 기록으로만 둔다.

기본 냥이 6종(char01~06)의 단계 그림을 "1단계 그림 + 단계 소품 레이어"로 다시 만든다 (2026-12-04).

시트(CATTRIS_Char_Sheet.png)의 단계 완성본은 단계마다 따로 그려져 있어서, 단계가
오르면 소품만 늘어나야 하는데 몸·배지·베개가 조금씩 달라졌다(까망 3단계 배지가
발 뒤로, 잠꾸러기 2단계부터 베개 없음 등). 그래서 t0(1단계 완성본)은 그대로 두고,
그 단계에 열리는 소품 레이어(parts/charNN/<레이어>.png, 자리·단계는 layout.json)만
층 순서에 맞춰 얹는다:

  layer < 20  (등 뒤 소품·꼬리)   t0 뒤에
  20 ~ 39     (배·가슴 소품)      t0 위, 앞발 아래 — 앞발(t0 픽셀)을 다시 덮는다
  43 이상     (얼굴·머리·까망 배지) 맨 위

usage: python tools/base_stages.py   (끝나면 Godot --import)
주의: extract_cat_sheet.py 를 다시 돌리면 t1~t3 이 시트 완성본으로 돌아가고
layout.json·cat_layouts.gd 의 손본 값(char04 Prop_Back 단계, char02 Cat_Prop_Chest 층 45)도
되돌아간다 — 그 뒤에 두 값을 고치고 이 스크립트를 다시 돌릴 것.
"""
import json
import os
import sys

import numpy as np
from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from import_gen_cats import grayscale  # noqa: E402

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
D = os.path.join(ROOT, 'shared', 'assets', 'cats')
ALL = [0, 1, 2, 3]


def over(dst, src):
	sa = src[..., 3:4] / 255
	da = dst[..., 3:4] / 255
	oa = sa + da * (1 - sa)
	rgb = (src[..., :3] * sa + dst[..., :3] * da * (1 - sa)) / np.maximum(oa, 1e-6)
	return np.dstack([rgb, oa * 255])


def place(n, name, v, shape):
	px = np.asarray(Image.open(os.path.join(D, 'parts', 'char' + n, name + '.png')).convert('RGBA')).astype(np.float32)
	if v.get('recolor') and v.get('tint'):
		px[..., :3] *= np.array([int(v['tint'][i:i + 2], 16) for i in (0, 2, 4)]) / 255.0
	out = np.zeros(shape + (4,), np.float32)
	h, w = px.shape[:2]
	x, y = v['x'], v['y']
	h, w = min(h, shape[0] - y), min(w, shape[1] - x)
	out[y:y + h, x:x + w] = px[:h, :w]
	return out


def build(n):
	L = json.load(open(os.path.join(D, 'parts', 'char' + n, 'layout.json'), encoding='utf-8'))
	t0 = np.asarray(Image.open(os.path.join(D, 'char%s_t0.png' % n)).convert('RGBA')).astype(np.float32)
	sh = t0.shape[:2]
	feet = np.zeros(sh, np.float32)
	for k in ('Cat_Feet_Outline', 'Cat_Feet_SkinFill', 'Cat_Feet_Pawpad'):
		if k in L:
			feet = np.maximum(feet, place(n, k, dict(L[k], recolor=False), sh)[..., 3])
	paws = t0.copy()
	paws[..., 3] = np.minimum(t0[..., 3], feet)
	extra = sorted([k for k, v in L.items() if v['tiers'] != ALL], key=lambda k: L[k]['layer'])
	for t in (1, 2, 3):
		on = [k for k in extra if t in L[k]['tiers']]
		back = [k for k in on if L[k]['layer'] < 20]
		mid = [k for k in on if 20 <= L[k]['layer'] < 40]
		top = [k for k in on if L[k]['layer'] >= 43]
		img = np.zeros_like(t0)
		for k in back:
			img = over(img, place(n, k, L[k], sh))
		img = over(img, t0)
		for k in mid:
			img = over(img, place(n, k, L[k], sh))
		if mid:
			img = over(img, paws)
		for k in top:
			img = over(img, place(n, k, L[k], sh))
		arr = np.clip(np.round(img), 0, 255).astype(np.uint8)
		Image.fromarray(arr, 'RGBA').save(os.path.join(D, 'char%s_t%d.png' % (n, t)))
		Image.fromarray(grayscale(arr), 'RGBA').save(os.path.join(D, 'gray', 'char%s_t%d.png' % (n, t)))
	print('ok char' + n)


if __name__ == '__main__':
	sys.exit('더 쓰지 않는다 — python tools/stage_pack.py (docs/systems/cat_stages.md)')
	for n in (sys.argv[1:] or ['01', '02', '03', '04', '05', '06']):
		build(n)
