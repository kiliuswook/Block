"""인트로·뽑기 영상을 게임용 세로 Ogg Theora(.ogv)로 바꾼다.

원본은 가로 854x480 무음 초안(preview/video_drafts/). Godot 는 Theora 만 재생한다. ffmpeg 로 그림을 만들고 Godot 무비 라이터로 굽는다.
모바일 세로 화면(9:16)에 맞춰 720x1280 으로 만든다. 세로 전용으로 새로 만든 영상이 아니라
가로 영상을 가운데에 두고, 위아래는 같은 영상을 크게 키워 흐리게 한 배경으로 채운다.
가운데 띠와 배경 사이는 FEATHER px 만큼 부드럽게 섞는다.

  intro  : 띠 = 화면 폭에 맞춤 (720x405). 컷마다 화면 곳곳에 내용이 있어 자르지 않는다.
  gacha  : 띠 = 높이 BAND_H 로 키워 가운데만 자름. 기계(원본 x 165~667)가 잘리지 않는 만큼.

    python tools/make_videos.py            # 둘 다
    python tools/make_videos.py intro      # 하나만

docs/systems/intro.md · docs/systems/gacha.md
"""
import glob
import os
import shutil
import subprocess
import sys
import tempfile

HERE = os.path.dirname(os.path.abspath(__file__))
DEV = os.path.dirname(HERE)
SRC = os.path.join(os.path.dirname(DEV), "preview", "video_drafts")
OUT = os.path.join(DEV, "mobile", "assets", "video")

GODOT = os.environ.get("GODOT", r"C:/Users/SangWook Lee/Downloads/Godot_v4.6.3-stable_win64.exe/Godot_v4.6.3-stable_win64.exe")
W, H = 720, 1280
FEATHER = 90

JOBS = {
    # 이름: (원본, 띠 높이, 띠 가운데 x(원본 px)). 화질은 아래 QUALITY
    "intro": ("intro_h_draft_cut_v2.mp4", 405, 427),
    "gacha_random": ("gacha_blue_h_draft_cut_v2.mp4", 648, 418),
}


def graph(band_h: int, cx: int) -> str:
    band_w = round(854 * band_h / 480 / 2) * 2  # 띠 높이로 키운 원본 폭
    x = int(min(max(cx * band_h / 480 - W / 2, 0), band_w - W))
    y = (H - band_h) // 2
    f = FEATHER
    # 띠의 위아래 f px 를 알파로 서서히 — 흐린 배경과 이음매가 보이지 않게.
    alpha = (f"if(lt(Y,{f}),255*Y/{f},if(gt(Y,H-{f}),255*(H-Y)/{f},255))")
    return (
        f"[0:v]split[a][b];"
        f"[b]scale=-2:{H},crop={W}:{H},gblur=sigma=80:steps=3,eq=saturation=0.9[bg];"
        f"[a]scale={band_w}:{band_h},crop={W}:{band_h}:{x}:0,format=yuva420p,"
        f"geq=lum='p(X,Y)':cb='p(X,Y)':cr='p(X,Y)':a='{alpha}'[fg];"
        f"[bg][fg]overlay=0:{y}:format=auto,format=yuv420p[v]"
    )


ENC_PROJECT = """config_version=5

[application]
run/main_scene="res://ogv_encode.tscn"

[display]
window/size/viewport_width={w}
window/size/viewport_height={h}

[editor]
movie_writer/video_quality={q}
movie_writer/ogv/keyframe_interval={k}
"""
QUALITY = 0.5  # 0~1, 무비 라이터 Theora 화질
KEYFRAME = 64


def make(name: str) -> None:
    """ffmpeg 로 세로 그림을 한 장씩 뽑고 Godot 무비 라이터(엔진의 libtheora)로 .ogv 에 굽는다.
    ffmpeg 8.1(gyan 빌드)의 libtheora 인코더는 키프레임 사이 그림이 깨진 파일을 낸다 — 쓰지 않는다.
    굽는 일은 임시 폴더의 빈 Godot 프로젝트(창 크기 = 영상 크기)에서 한다. 무비 라이터가 붙이는
    무음 Vorbis 트랙은 ffmpeg 로 다시 담으며(재인코딩 없이) 뺀다."""
    src, band_h, cx = JOBS[name]
    os.makedirs(OUT, exist_ok=True)
    dst = os.path.join(OUT, f"{name}_v.ogv")
    tmp = tempfile.mkdtemp(prefix="cattris_video_")
    frames = os.path.join(tmp, "frames")
    proj = os.path.join(tmp, "enc")
    os.makedirs(frames)
    os.makedirs(proj)
    try:
        subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", os.path.join(SRC, src),
                        "-filter_complex", graph(band_h, cx), "-map", "[v]", "-q:v", "1",
                        os.path.join(frames, "%06d.jpg")], check=True)
        n = len(glob.glob(os.path.join(frames, "*.jpg")))
        with open(os.path.join(proj, "project.godot"), "w", encoding="utf-8") as f:
            f.write(ENC_PROJECT.format(w=W, h=H, q=QUALITY, k=KEYFRAME))
        for ext in ("gd", "tscn"):
            shutil.copy(os.path.join(DEV, "tests", f"ogv_encode.{ext}"), proj)
        with open(os.path.join(proj, "ogv_encode.tscn"), "r+", encoding="utf-8") as f:
            t = f.read().replace("res://tests/ogv_encode.gd", "res://ogv_encode.gd")
            f.seek(0)
            f.write(t)
            f.truncate()
        raw = os.path.join(tmp, "raw.ogv")
        subprocess.run([GODOT, "--path", proj, "--write-movie", raw, "--fixed-fps", "30",
                        "--", f"--frames={frames}", f"--count={n}"], check=True,
                       stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", raw, "-map", "0:v", "-c", "copy", dst],
                       check=True)
    finally:
        shutil.rmtree(tmp, ignore_errors=True)
    print(f"{dst}  {n} frames  {os.path.getsize(dst) / 1024 / 1024:.2f} MB")


if __name__ == "__main__":
    for n in (sys.argv[1:] or list(JOBS)):
        make(n)
