"""플레이 스토어 스크린샷(1080x1920)으로 App Store 스크린샷을 만든다.

  python tools/appstore_screens.py <원본 폴더> [--locale ko] [--no-ipad] [--landscape]

--landscape: 가로 전용 앱. 가로 원본(예: 1920x1080)으로 가로 크기(2796x1290, 2732x2048)를 만들고,
             아이폰·아이패드 모두 원본을 다 보이게 가운데 두고 남는 곳을 흐린 그림으로 채운다(잘리지 않음).

원본: 세로 스크린샷(예: 플레이 스토어 1080x1920). 파일 이름 순서가 스토어 순서.
결과: store/appstore/screenshots/<locale>/iphone67 (1290x2796, 6.9/6.7 인치)
      store/appstore/screenshots/<locale>/ipad129  (2048x2732, 12.9/13 인치. iPad 를 지원할 때만 필요)

아이폰: 세로 길이에 맞춰 키운 뒤 양옆을 잘라 낸다(가운데 휴대폰·문구는 남는다).
아이패드: 원본을 세로에 맞춰 가운데 두고, 남는 양옆은 같은 그림을 흐리게 키워 채운다.
"""
import sys
from pathlib import Path

from PIL import Image, ImageFilter

ROOT = Path(__file__).resolve().parent.parent
SIZES = {'iphone67': (1290, 2796), 'ipad129': (2048, 2732)}


def cover(im, w, h):
    s = max(w / im.width, h / im.height)
    r = im.resize((round(im.width * s), round(im.height * s)), Image.LANCZOS)
    x, y = (r.width - w) // 2, (r.height - h) // 2
    return r.crop((x, y, x + w, y + h))


def contain_on_blur(im, w, h):
    bg = cover(im, w, h).filter(ImageFilter.GaussianBlur(60))
    s = min(w / im.width, h / im.height)
    fg = im.resize((round(im.width * s), round(im.height * s)), Image.LANCZOS)
    bg.paste(fg, ((w - fg.width) // 2, (h - fg.height) // 2))
    return bg


def main():
    import argparse
    p = argparse.ArgumentParser()
    p.add_argument('src')
    p.add_argument('--locale', default='ko')
    p.add_argument('--no-ipad', action='store_true')
    p.add_argument('--landscape', action='store_true')
    p.add_argument('--root', default=str(ROOT))
    a = p.parse_args()
    src = Path(a.src)
    OUT = Path(a.root) / 'store' / 'appstore' / 'screenshots' / a.locale
    if a.no_ipad:
        SIZES.pop('ipad129')
    if a.landscape:
        for k, (w, h) in list(SIZES.items()):
            SIZES[k] = (h, w)
    files = sorted(p for p in src.iterdir() if p.suffix.lower() in ('.png', '.jpg', '.jpeg'))
    if not files:
        sys.exit(f'원본 그림이 없다: {src}')
    for kind, (w, h) in SIZES.items():
        d = OUT / kind
        d.mkdir(parents=True, exist_ok=True)
        for old in d.glob('*.png'):
            old.unlink()
        for f in files[:10]:  # App Store 는 기기마다 10장까지
            im = Image.open(f).convert('RGB')
            out = cover(im, w, h) if kind == 'iphone67' and not a.landscape else contain_on_blur(im, w, h)
            out.save(d / (f.stem + '.png'), optimize=True)
        print(f'{kind}: {len(files[:10])}장 → {d}')


if __name__ == '__main__':
    main()
