"""CrazyGames 커버 초안 3장을 게임 그림으로 조립한다 (docs/systems/crazygames.md 7.2절).

    python tools/make_crazygames_covers.py   # dev 폴더에서 → store/crazygames/cover_*.png

재료(모두 게임에 들어 있는 그림): 로비 배경 shared/assets/ui/block/bg_lobby.jpg, 타이틀 로고 조각
shared/assets/ui/logo/*(자리는 core/scripts/title_logo_data.gd, 한글 '캣트리스' 줄은 뺌), 서바이벌 그림
shared/assets/ui/coop_hero.png. 원본보다 키우지 않는다(흐려짐 방지) — 가로 배경은 1배 그대로 두고 좌우를 뒤집어 잇는다.
"""
import sys, re
from PIL import Image, ImageOps
UI='shared/assets/ui/'
def logo(korean=False):
  d=open('core/scripts/title_logo_data.gd',encoding='utf-8').read()
  pos={m[0]:tuple(map(float,m[1:])) for m in re.findall(r'"(logo/\w+\.png)",? (?:"rect": )?Rect2\(([\d.]+), ([\d.]+), ([\d.]+), ([\d.]+)\)',d)}
  order=(['logo/text_back.png'] if korean else [])+['logo/base.png']+re.findall(r'"tex": "(logo/\w+\.png)"',d)+(['logo/text_front.png'] if korean else [])
  out=Image.new('RGBA',(1158,759),(0,0,0,0))
  for n in order:
    x,y,w,h=pos[n]; im=Image.open(UI+n).convert('RGBA').resize((round(w),round(h)),Image.LANCZOS)
    out.alpha_composite(im,(round(x),round(y)))
  return out.crop(out.getbbox())
def bg(W,H,scale=1.0):
  b=Image.open(UI+'block/bg_lobby.jpg').convert('RGBA')
  if scale!=1.0: b=b.resize((round(b.width*scale),round(b.height*scale)),Image.LANCZOS)
  # 아래(도시)를 맞춰 H 만큼 자른다
  b=b.crop((0,b.height-H,b.width,b.height)) if b.height>=H else b
  out=Image.new('RGBA',(W,H))
  if b.width>=W:
    x0=(b.width-W)//2; out.paste(b.crop((x0,0,x0+W,H)),(0,0)); return out
  x=(W-b.width)//2; out.paste(b,(x,0)); m=ImageOps.mirror(b)
  out.paste(m,(x-b.width,0)); out.paste(m,(x+b.width,0)); return out
def put(canvas,im,cx,cy,scale=1.0):
  if scale!=1.0: im=im.resize((round(im.width*scale),round(im.height*scale)),Image.LANCZOS)
  canvas.alpha_composite(im,(round(cx-im.width/2),round(cy-im.height/2)))
def tex(n): return Image.open(n if '/' in n else UI+n).convert('RGBA')


if __name__ == "__main__":
	L = logo()
	H = tex("coop_hero.png")
	c = bg(1920, 1080); put(c, L, 600, 390, 0.78); put(c, H, 1390, 600, 1.0)
	c.convert("RGB").save("store/crazygames/cover_1920x1080.png")
	c = bg(800, 1200, 800 / 1080); put(c, L, 400, 280, 680 / 1158); put(c, H, 400, 830, 560 / 640)
	c.convert("RGB").save("store/crazygames/cover_800x1200.png")
	c = bg(800, 800, 800 / 1080); put(c, L, 400, 200, 590 / 1158); put(c, H, 400, 570, 410 / 640)
	c.convert("RGB").save("store/crazygames/cover_800x800.png")
	print("store/crazygames/cover_*.png")
