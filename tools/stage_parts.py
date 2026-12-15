"""[더 쓰지 않음 · 2026-12-15] 2~4단계 통그림을 굽지 않는다 — tools/stage_pack.py 가 단계 파츠를 묶고
게임이 1단계 그림 위에 조립한다(docs/systems/cat_stages.md). 이 파일은 기록으로만 둔다.

드라이브 냥이 단계 그림을 "1단계 몸 + 단계 파츠"로 다시 만든다 (2026-12-03).

드라이브 확정 그림은 단계마다 따로 그린 4장이라 몸·얼굴이 단계마다 조금씩 달랐다.
그래서 1단계 그림(charNN_t0)을 기본 몸으로 고정하고, 단계마다 붙는 파츠만 얹는다.

  리소스/drive_chars/stage_parts/charNN_part1.png   2단계에 붙는 파츠 (머리 소품, 몸 앞)
  리소스/drive_chars/stage_parts/charNN_part2.png   3단계에 붙는 파츠 (든 것·가슴, 몸 앞)
  리소스/drive_chars/stage_parts/charNN_part3.png   4단계에 붙는 파츠 (꼬리, 몸 뒤)

파츠 png 는 게임 캔버스(422x437, PAD 포함)와 같은 크기·좌표다. 만든 방법은
docs/content/drive_cats.md 의 "단계 파츠" 절: 힉스필드로 4단계 그림에서 파츠만 남긴
그림을 뽑아 자리를 맞추고, 그 자리의 확정 그림 픽셀을 오려 냈다.

usage: python tools/stage_parts.py            (파츠가 있는 냥이 전부)
       python tools/stage_parts.py 22 34      (번호만)
앞발은 단계와 상관없이 1단계 그림의 앞발을 맨 위에 다시 덮는다(파츠가 앞발을 가리지 않는다).
주의: tools/import_drive_cats.py 를 다시 돌리면 t1~t3 이 단계별 원본으로 돌아간다 —
그 뒤에 이 스크립트를 다시 돌릴 것.
"""
import glob
import os
import re
import sys

import cv2
import numpy as np
from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from import_gen_cats import grayscale  # noqa: E402

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
PARTS = os.path.join(ROOT, '리소스', 'drive_chars', 'stage_parts')
OUT = os.path.join(ROOT, 'shared', 'assets', 'cats')
BACK = {3}  # 몸 뒤로 가는 파츠 번호 (꼬리)


def over(dst, src):
	"""src 를 dst 위에 얹는다 (둘 다 float RGBA 0..255)."""
	sa = src[..., 3:4] / 255
	da = dst[..., 3:4] / 255
	oa = sa + da * (1 - sa)
	rgb = (src[..., :3] * sa + dst[..., :3] * da * (1 - sa)) / np.maximum(oa, 1e-6)
	return np.dstack([rgb, oa * 255])


def paw_mask(t0):
	"""1단계 그림의 앞발(흰 원 두 개 + 테두리 선) 자리."""
	h, w = t0.shape[:2]
	yy = np.mgrid[0:h, 0:w][0]
	white = (t0[..., :3].min(2) > 232) & (t0[..., 3] > 200) & (yy > h * 0.55)
	n, lab, st, _ = cv2.connectedComponentsWithStats(white.astype(np.uint8))
	disk = np.zeros((h, w), np.uint8)
	for i in range(1, n):
		x, y, bw, bh, area = st[i]
		if 1500 < area < 6000 and 0.7 < bw / bh < 1.4:
			disk |= (lab == i).astype(np.uint8)
	cnts, _ = cv2.findContours(disk, cv2.RETR_EXTERNAL, cv2.CHAIN_APPROX_NONE)
	disk = np.zeros_like(disk)
	cv2.drawContours(disk, cnts, -1, 1, -1)
	ring = cv2.dilate(disk, cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (15, 15))) > 0
	dark = (t0[..., :3].max(2) < 90) & (t0[..., 3] > 60)
	return (disk > 0) | (ring & dark)


def build(num):
	cid = 'char%02d' % num
	base = np.asarray(Image.open(os.path.join(OUT, cid + '_t0.png')).convert('RGBA')).astype(np.float32)
	# 앞발은 늘 1단계 그림 그대로 맨 위에 다시 덮는다 — 파츠에 4단계 그림의 앞발이
	# 섞여 있으면 단계가 오를 때 발바닥 크기·자리가 달라진다 (2026-12-04 검수).
	paws = base.copy()
	paws[..., 3] = base[..., 3] * paw_mask(base)
	parts = []
	for k in (1, 2, 3):
		p = os.path.join(PARTS, '%s_part%d.png' % (cid, k))
		parts.append(np.asarray(Image.open(p).convert('RGBA')).astype(np.float32) if os.path.exists(p) else None)
	for t in (1, 2, 3):
		img = base.copy()
		for k in range(1, t + 1):
			lay = parts[k - 1]
			if lay is None:
				continue
			img = over(lay, img) if k in BACK else over(img, lay)
		arr = np.clip(np.round(img), 0, 255).astype(np.uint8)
		Image.fromarray(arr, 'RGBA').save(os.path.join(OUT, '%s_t%d.png' % (cid, t)))
		Image.fromarray(grayscale(arr), 'RGBA').save(os.path.join(OUT, 'gray', '%s_t%d.png' % (cid, t)))
	print('ok', cid)


def main() -> None:
	nums = [int(a) for a in sys.argv[1:]]
	if not nums:
		nums = sorted({int(re.match(r'char(\d+)_part', os.path.basename(p)).group(1))
				for p in glob.glob(os.path.join(PARTS, 'char*_part*.png'))})
	for n in nums:
		build(n)


if __name__ == '__main__':
	sys.exit('더 쓰지 않는다 — python tools/stage_pack.py (docs/systems/cat_stages.md)')
	main()
