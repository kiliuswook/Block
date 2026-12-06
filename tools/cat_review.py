"""냥이 그림 검토 페이지 만들기 + 체크 결과로 재생성 목록 만들기 (2026-12-06).

  python tools/cat_review.py build
      게임에 들어가는 냥이 50종 x 4단계(shared/assets/cats/charNN_t0~t3.png) 를
      .tmp_shots/cat_review/ 에 검토 페이지(index.html + data.json + img/*.webp)로 만든다.
      페이지 원본은 tools/cat_review_page.html. 만든 폴더를 클로드 아티팩트로 올린다.

  python tools/cat_review.py regen docs/art/cat_review/marks.json
      검토 페이지에서 원더가 남긴 체크(아티팩트 db 의 marks 문서를 그대로 내려받은 JSON)를 읽어
      docs/art/cat_review/regen_plan.md (사람이 읽는 목록) 와
      docs/art/cat_review/regen_jobs.json (그림마다 참조 그림·프롬프트·다시 돌릴 스크립트) 를 만든다.
      그림 생성(힉스필드)은 하지 않는다 — 원더가 진행을 말한 뒤 이 목록대로 만든다.

냥이마다 그림이 만들어진 길(pipeline)이 달라서 고치는 곳도 다르다. 자세한 것은 docs/art/cat_regen.md.
"""
import csv
import json
import os
import re
import shutil
import sys

from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
CATS_DIR = os.path.join(ROOT, 'shared', 'assets', 'cats')
OUT = os.path.join(ROOT, '.tmp_shots', 'cat_review')
PAGE = os.path.join(ROOT, 'tools', 'cat_review_page.html')
DOCS = os.path.join(ROOT, 'docs', 'art', 'cat_review')

STAGE_PARTS = {8, 10, 11, 13, 17, 22, 24, 26, 27, 28, 33, 34, 38, 44}  # 1단계 몸 + 파츠 (stage_parts.py)
RANK3 = {9, 16, 21, 50}
STAGE_KO = ['1단계', '2단계', '3단계', '4단계']


def load_cats():
	src = open(os.path.join(ROOT, 'core', 'autoload', 'game_state.gd'), encoding='utf-8').read()
	block = src[src.index('const CATS'):]
	block = block[:block.index('\n]')]
	cats = re.findall(r'"id":\s*"(\w+)",\s*"char":\s*"(char\d+)",\s*"name":\s*"(\w+)"', block)
	names = {}
	with open(os.path.join(ROOT, 'shared', 'locale', 'content.csv'), encoding='utf-8') as f:
		for row in csv.reader(f):
			if len(row) >= 3:
				names[row[0]] = (row[2], row[1])
	stages = {}
	for line in open(os.path.join(ROOT, 'docs', 'GDD.md'), encoding='utf-8'):
		m = re.match(r'\|\s*(\w+)\s*\|.*\|\s*(char\d+)\s*\|.*\|\s*([^|]*→[^|]*)\|\s*$', line)
		if m:
			stages[m.group(2)] = re.sub(r'\s*\(그림만\)', '', m.group(3)).strip()
	later = re.findall(r'"(char\d+)"', re.search(r'const LATER_CHARS[^=]*=\s*\[[^\]]*\]', open(
		os.path.join(ROOT, 'core', 'scripts', 'custom_cat.gd'), encoding='utf-8').read()).group(0))
	out = []
	for cid, char, key in cats:
		num = int(char[4:])
		ko, en = names.get(key, (cid, cid))
		rank = 3 if num in RANK3 else (2 if char in later else 1)
		if num <= 6:
			pipe = 'base'
		elif num in STAGE_PARTS:
			pipe = 'parts'
		else:
			pipe = 'drive'
		out.append({'n': num, 'char': char, 'id': cid, 'ko': ko, 'en': en, 'rank': rank,
			'pipe': pipe, 'stages': stages.get(char, '')})
	return sorted(out, key=lambda c: c['n'])


def source_of(c):
	"""그 냥이 그림의 원본 파일 (저장소 기준 경로)."""
	n = c['n']
	d = '리소스/drive_chars'
	if c['pipe'] == 'base':
		return '리소스/CATTRIS_Char_Sheet.png (+ shared/assets/cats/parts/%s/)' % c['char']
	if 7 <= n <= 16:
		f = [x for x in os.listdir(os.path.join(ROOT, d, 'alt')) if x.startswith('%02d_' % n) and 'sheet' not in x]
		return '%s/alt/%s' % (d, f[0]) if f else '?'
	f = [x for x in os.listdir(os.path.join(ROOT, d)) if x.startswith('%02d_' % n)]
	return '%s/%s' % (d, f[0]) if f else '?'


def build():
	cats = load_cats()
	os.makedirs(os.path.join(OUT, 'img'), exist_ok=True)
	for c in cats:
		c['src'] = source_of(c)
		for t in range(4):
			src = os.path.join(CATS_DIR, '%s_t%d.png' % (c['char'], t))
			dst = os.path.join(OUT, 'img', '%s_t%d.webp' % (c['char'], t))
			if os.path.exists(dst) and os.path.getmtime(dst) >= os.path.getmtime(src):
				continue  # 바뀌지 않은 그림은 다시 굽지 않는다
			Image.open(src).convert('RGBA').save(dst, 'WEBP', quality=88, method=6)
	json.dump(cats, open(os.path.join(OUT, 'data.json'), 'w', encoding='utf-8'), ensure_ascii=False)
	shutil.copy(PAGE, os.path.join(OUT, 'index.html'))
	print('%d종 x 4단계 = %d장 -> %s' % (len(cats), len(cats) * 4, OUT))


PIPE_NOTE = {
	'base': '기본 6종: 1단계 완성본 + 소품 레이어(shared/assets/cats/parts/charNN/, layout.json) → python tools/base_stages.py',
	'parts': '1단계 몸 + 단계 파츠: 리소스/drive_chars/stage_parts/charNN_part1~3.png → python tools/stage_parts.py NN',
	'drive': '드라이브 확정 그림 단계별 4장 → python tools/import_drive_cats.py NN',
}


def regen(marks_path):
	cats = {c['char']: c for c in load_cats()}
	raw = json.load(open(marks_path, encoding='utf-8'))
	docs = raw if isinstance(raw, list) else raw.get('docs', raw.get('marks', []))
	jobs = []
	for d in docs:
		m = d.get('data', d)
		if m.get('status') != 'bad':
			continue
		c = cats[m['char']]
		t = int(m['stage'])
		pins = m.get('pins', [])
		fixes = [p.get('note', '').strip() for p in pins if p.get('note', '').strip()]
		if m.get('note', '').strip():
			fixes.insert(0, m['note'].strip())
		where = ['(%d) 가로 %d%% 세로 %d%%: %s' % (i + 1, round(p['x'] * 100), round(p['y'] * 100), p.get('note', ''))
			for i, p in enumerate(pins)]
		ref = 'shared/assets/cats/%s_t%d.png' % (c['char'], t)
		body = 'shared/assets/cats/%s_t0.png' % c['char']
		# 1단계 몸 고정 냥이는 2~4단계 잘못이 대개 파츠 문제다 → 그 단계 파츠를 다시 만든다.
		target = ref
		if c['pipe'] == 'parts' and t > 0:
			target = '리소스/drive_chars/stage_parts/%s_part%d.png' % (c['char'], t)
		prompt = ('Edit this image of a cute chibi cat game character (%s, stage %d of 4: %s). '
			'Keep the same art style, outline thickness, colors, pose, size and position. '
			'Fix only these problems: %s. Do not change anything else. Plain white background.') % (
			c['en'], t + 1, c['stages'], '; '.join(fixes) or 'see marked areas')
		jobs.append({'char': c['char'], 'name': c['ko'], 'stage': t + 1, 'rank': c['rank'], 'pipe': c['pipe'],
			'game_image': ref, 'body_ref': body, 'source': source_of(c), 'fix_target': target,
			'marks': where, 'note': m.get('note', ''), 'prompt': prompt,
			'model': 'higgsfield gpt_image_2_5 (edit, 참조 그림 = game_image + body_ref, quality medium, 1:1)',
			'rebuild': PIPE_NOTE[c['pipe']].replace('NN', '%02d' % c['n'])})
	jobs.sort(key=lambda j: (j['rank'], j['char'], j['stage']))
	os.makedirs(DOCS, exist_ok=True)
	json.dump(jobs, open(os.path.join(DOCS, 'regen_jobs.json'), 'w', encoding='utf-8'), ensure_ascii=False, indent=1)
	lines = ['# 냥이 그림 재생성 목록', '', '`python tools/cat_review.py regen` 이 검토 체크로 만든 목록. 방법은 [cat_regen.md](../cat_regen.md).',
		'', '| 순위 | 냥이 | 단계 | 잘못된 곳 | 고칠 파일 | 다시 만들기 |', '|---|---|---|---|---|---|']
	for j in jobs:
		lines.append('| %d | %s %s | %d | %s | `%s` | %s |' % (j['rank'], j['char'], j['name'], j['stage'],
			'<br>'.join([j['note']] * bool(j['note']) + j['marks']).replace('|', '/') or '-', j['fix_target'], j['rebuild']))
	lines.append('')
	lines.append('모두 %d장.' % len(jobs))
	open(os.path.join(DOCS, 'regen_plan.md'), 'w', encoding='utf-8').write('\n'.join(lines) + '\n')
	print('잘못 표시 %d장 -> %s' % (len(jobs), DOCS))


if __name__ == '__main__':
	if len(sys.argv) >= 2 and sys.argv[1] == 'build':
		build()
	elif len(sys.argv) >= 3 and sys.argv[1] == 'regen':
		regen(sys.argv[2])
	else:
		print(__doc__)
