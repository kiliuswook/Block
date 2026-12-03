"""드라이브 냥이 단계 그림을 "1단계 몸 + 단계 파츠"로 다시 만든다 (2026-12-03).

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
주의: tools/import_drive_cats.py 를 다시 돌리면 t1~t3 이 단계별 원본으로 돌아간다 —
그 뒤에 이 스크립트를 다시 돌릴 것.
"""
import glob
import os
import re
import sys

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


def build(num):
	cid = 'char%02d' % num
	base = np.asarray(Image.open(os.path.join(OUT, cid + '_t0.png')).convert('RGBA')).astype(np.float32)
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
	main()
