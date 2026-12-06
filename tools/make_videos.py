"""인트로·뽑기 영상을 게임용 세로 Ogg Theora(.ogv)로 바꾼다.

원본은 세로 전용 초안 편집본 720x1280 30fps 무음(preview/video_drafts_v/, 2026-12-06 — 만드는 법 build_v1.py).
Godot 는 Theora 만 재생한다. ffmpeg 로 그림을 한 장씩 뽑고 Godot 무비 라이터로 굽는다.
원본이 이미 9:16 이라 화면을 그대로 꽉 채운다(예전 가로판의 가운데 띠 + 흐린 배경 처리는 없앰).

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
SRC = os.path.join(os.path.dirname(DEV), "preview", "video_drafts_v")
OUT = os.path.join(DEV, "mobile", "assets", "video")

GODOT = os.environ.get("GODOT", r"C:/Users/SangWook Lee/Downloads/Godot_v4.6.3-stable_win64.exe/Godot_v4.6.3-stable_win64.exe")
W, H = 720, 1280

JOBS = {
    # 이름: 원본(세로 9:16). 화질은 아래 QUALITY
    "intro": "intro_v_draft_cut_v1.mp4",
    "gacha_random": "gacha_blue_v_draft_cut_v1.mp4",
}


def graph() -> str:
    # 비율이 같으니 크기만 맞춘다(원본이 이미 720x1280 이면 그대로).
    return f"[0:v]scale={W}:{H}:flags=lanczos,setsar=1,format=yuv420p[v]"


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
QUALITY = 0.35  # 0~1, 무비 라이터 Theora 화질
KEYFRAME = 64


def make(name: str) -> None:
    """ffmpeg 로 세로 그림을 한 장씩 뽑고 Godot 무비 라이터(엔진의 libtheora)로 .ogv 에 굽는다.
    ffmpeg 8.1(gyan 빌드)의 libtheora 인코더는 키프레임 사이 그림이 깨진 파일을 낸다 — 쓰지 않는다.
    굽는 일은 임시 폴더의 빈 Godot 프로젝트(창 크기 = 영상 크기)에서 한다. 무비 라이터가 붙이는
    무음 Vorbis 트랙은 ffmpeg 로 다시 담으며(재인코딩 없이) 뺀다."""
    src = JOBS[name]
    os.makedirs(OUT, exist_ok=True)
    dst = os.path.join(OUT, f"{name}_v.ogv")
    tmp = tempfile.mkdtemp(prefix="cattris_video_")
    frames = os.path.join(tmp, "frames")
    proj = os.path.join(tmp, "enc")
    os.makedirs(frames)
    os.makedirs(proj)
    try:
        subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", os.path.join(SRC, src),
                        "-filter_complex", graph(), "-map", "[v]", "-q:v", "1",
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
