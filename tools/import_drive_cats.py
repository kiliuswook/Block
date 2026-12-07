"""구글 드라이브 "확정" 캐릭터 단계 시트(흰 배경, 한 장에 4단계 가로) → 게임 스프라이트.

원본: `리소스/drive_chars/NN_<Name>.png` (17~50번, 드라이브 확정 폴더에서 받은 *Stages* 그림.
38~45번은 단계+파츠가 한 장에 있는 시트라 위쪽 단계 줄만 쓴다.) docs/content/drive_cats.md 참고.
07~16번은 드라이브 새 그림(2026-12-03 원더 선택)으로 바꿨다 — 원본은 `리소스/drive_chars/alt/NN_<Name>.png`
(07번은 원본 시트 `07_Baker_sheet.png`에서 단계 줄만 잘라 둔 것). 파츠 레이어(나만의 캐릭터 재료)는 예전 그림 그대로다.

흰 배경이라 마젠타 크로마키(import_gen_cats.py) 대신, 테두리에서 밝은 배경을
번져 지우고(검은 외곽선이 닫혀 있어 몸 안의 흰색은 남는다) 제목·라벨 글자는
연결 성분 크기·세로 범위로 걸러 낸다. 몸통 자리 맞춤은 import_gen_cats.py와 같다.

  shared/assets/cats/charNN_tT.png       완성 렌더 (캔버스 + 사방 PAD 여백)
  shared/assets/cats/gray/charNN_tT.png  회청색 램프 (잠금·사망)
  .tmp_shots/drive_cats_sheet.png        점검용 한눈에 보기

사용: python tools/import_drive_cats.py [번호 ...]   (끝나면 --import → python tools/image_budget.py → 다시 --import)
"""
import glob
import os
import re
import sys

import numpy as np
from PIL import Image
from scipy import ndimage

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from import_gen_cats import (BODY_W, BODY_X0, CANVAS, FOOT_Y, H_PER_W, PAD,  # noqa: E402
		body_fit, grayscale)

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC = os.path.join(ROOT, '리소스', 'drive_chars')
OUT = os.path.join(ROOT, 'shared', 'assets', 'cats')
SHOT = os.path.join(ROOT, '.tmp_shots', 'drive_cats_sheet.png')

# 단계+파츠가 한 장에 있는 시트 — 위쪽 이 비율만 단계 줄이다.
CROP_TOP = {38: 0.5, 39: 0.5, 40: 0.5, 41: 0.5, 42: 0.5, 43: 0.5, 44: 0.5, 45: 0.47}


def cut_out(rgb):
	"""흰 배경 → (알파, 배경을 뺀 색). 테두리에 닿은 밝은 영역만 배경이다."""
	mn = rgb.min(2)
	light = (mn > 222) & (rgb.max(2) - mn < 30)
	lab, _ = ndimage.label(light)
	edge = np.unique(np.concatenate([lab[0], lab[-1], lab[:, 0], lab[:, -1]]))
	bg = np.isin(lab, edge[edge > 0])
	fg = ~bg
	# 배경과 맞닿은 띠(2px)만 반투명 — 흰 배경과 섞인 외곽선 가장자리.
	band = fg & ndimage.binary_dilation(bg, iterations=2)
	a = fg.astype(float)
	a[band] = np.clip((250.0 - mn[band]) / 190.0, 0.0, 1.0)
	af = np.clip(a, 1e-3, 1.0)[..., None]
	col = np.clip((rgb - (1.0 - af) * 255.0) / af, 0, 255)
	return a, col


def panels(fg):
	"""냥이 네 마리의 성분 마스크 (왼쪽부터). 글자·라벨은 버린다."""
	lab, n = ndimage.label(fg, structure=np.ones((3, 3)))
	sizes = ndimage.sum(fg, lab, range(1, n + 1))
	order = np.argsort(sizes)[::-1]
	big = [int(i) + 1 for i in order[:4]]
	assert sizes[order[3]] > sizes[order[0]] * 0.3, 'panel sizes %s' % sizes[order[:5]]
	slices = ndimage.find_objects(lab)
	boxes = {i: slices[i - 1] for i in big}
	y0 = min(boxes[i][0].start for i in big)
	y1 = max(boxes[i][0].stop for i in big)
	big.sort(key=lambda i: boxes[i][1].start)
	masks = [lab == i for i in big]
	xs = [((boxes[i][1].start + boxes[i][1].stop) / 2.0) for i in big]
	# 몸에서 떨어진 작은 조각(음표·별 장식 등)은 세로 범위 안이면 가까운 냥이에 붙인다.
	for j in order[4:]:
		i = int(j) + 1
		if sizes[j] < 25:
			continue
		sy, sx = slices[i - 1]
		if sy.start < y0 - 4 or sy.stop > y1 + 4:
			continue
		cx = (sx.start + sx.stop) / 2.0
		k = int(np.argmin([abs(cx - x) for x in xs]))
		# 판 바깥으로 너무 먼 것은 글자다.
		b = boxes[big[k]][1]
		if cx < b.start - 60 or cx > b.stop + 60:
			continue
		masks[k] |= lab == i
	return masks


def convert(num, path):
	cid = 'char%02d' % num
	img = Image.open(path).convert('RGB')
	if num in CROP_TOP:
		img = img.crop((0, 0, img.width, int(img.height * CROP_TOP[num])))
	rgb = np.asarray(img).astype(float)
	a, col = cut_out(rgb)
	fg = a > 0.5
	masks = panels(fg)
	segs = []
	for m in masks:
		xs = np.where(m.any(0))[0]
		segs.append((int(xs.min()), int(xs.max()) + 1))
	w0 = body_fit(masks[0], *segs[0], (segs[0][1] - segs[0][0]) * 0.9)[1]
	rows0 = np.where(masks[0].any(1))[0]
	fy = float(np.clip(H_PER_W * w0 / (rows0.max() - rows0.min() + 1), 0.9, 1.1))
	cw, ch = CANVAS[0] + 2 * PAD, CANVAS[1] + 2 * PAD
	out = []
	k0 = None
	for t, m in enumerate(masks):
		bx, bw, foot = body_fit(m, *segs[t], w0)
		k = BODY_W / bw
		if k0 is None:
			k0 = k
		elif abs(k / k0 - 1.0) > 0.08:  # 소품이 몸 폭을 가렸다 — 판 0의 배율을 쓴다
			k = k0
			bx = None
		px = np.zeros(rgb.shape[:2] + (4,), np.uint8)
		px[..., :3] = col.astype(np.uint8)
		px[..., 3] = np.where(m | ((a > 0) & ndimage.binary_dilation(m, iterations=2)),
				a * 255.0, 0).astype(np.uint8)
		l, r = segs[t]
		l, r = max(0, l - 4), min(px.shape[1], r + 4)
		piece = Image.fromarray(px[:, l:r], 'RGBA')
		if bx is None:
			# 판 0과 같은 배율 — 몸 왼쪽 변은 판 0에서 잰 (변 − 판 왼쪽) 거리를 따른다.
			b0x = body_fit(masks[0], *segs[0], w0)[0]
			bx = l + (b0x - max(0, segs[0][0] - 4))
		ox = PAD + BODY_X0 - (bx - l) * k
		oy = PAD + FOOT_Y - foot * k * fy
		big = piece.resize((round(piece.width * k), round(piece.height * k * fy)), Image.LANCZOS)
		can = Image.new('RGBA', (cw, ch), (0, 0, 0, 0))
		can.alpha_composite(big, (round(ox), round(oy)))
		arr = np.asarray(can).copy()
		arr[arr[..., 3] < 6] = 0
		Image.fromarray(arr, 'RGBA').save(os.path.join(OUT, '%s_t%d.png' % (cid, t)))
		Image.fromarray(grayscale(arr), 'RGBA').save(os.path.join(OUT, 'gray', '%s_t%d.png' % (cid, t)))
		ys, xs = np.where(arr[..., 3] > 20)
		clip = xs.min() == 0 or ys.min() == 0 or xs.max() == cw - 1 or ys.max() == ch - 1
		print('%s t%d  scale %.3f  fy %.2f  bbox x%d~%d y%d~%d%s' % (cid, t, k, fy,
				xs.min() - PAD, xs.max() - PAD, ys.min() - PAD, ys.max() - PAD,
				'  !! CLIPPED' if clip else ''))
		out.append(arr)
	return out


def main() -> None:
	os.makedirs(os.path.join(OUT, 'gray'), exist_ok=True)
	want = {int(x) for x in sys.argv[1:]}
	rows = []
	paths = glob.glob(os.path.join(SRC, '[0-9][0-9]_*.png'))
	paths += [p for p in glob.glob(os.path.join(SRC, 'alt', '[0-9][0-9]_*.png')) if not p.endswith('_sheet.png')]
	for path in sorted(paths, key=os.path.basename):
		num = int(re.match(r'(\d\d)_', os.path.basename(path)).group(1))
		if want and num not in want:
			continue
		rows.append((num, convert(num, path)))
	# 점검 그림: 줄마다 한 냥이 × 4단계, 체크무늬 위에.
	if rows:
		cw, ch = rows[0][1][0].shape[1], rows[0][1][0].shape[0]
		s = 0.5
		tw, th = int(cw * s), int(ch * s)
		cols = 8
		n = len(rows)
		sheet = Image.new('RGBA', (tw * cols, th * ((n + 1) // 2)), (200, 225, 240, 255))
		for i, (num, arrs) in enumerate(rows):
			for t, arr in enumerate(arrs):
				im = Image.fromarray(arr, 'RGBA').resize((tw, th), Image.LANCZOS)
				x = ((i % 2) * 4 + t) * tw
				y = (i // 2) * th
				sheet.alpha_composite(im, (x, y))
		os.makedirs(os.path.dirname(SHOT), exist_ok=True)
		sheet.save(SHOT)
		print('sheet ->', SHOT)


if __name__ == '__main__':
	main()
