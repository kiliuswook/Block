# 플레이 스토어 그림을 올린다(종류마다 기존 것을 지우고 새로). 사용:
#   python tools/play_images.py <release/play-store 폴더> [icon] [--lang=en-US]
# featureGraphic = feature-graphic-1024x500.png, phoneScreenshots = screenshots/*.png(이름 순), icon = icon-512.png (인자 icon 일 때만)
import sys, os, glob
sys.path.insert(0, os.path.expandvars(r"%USERPROFILE%\.claude\tools\play"))
from play_auth import session
PKG = "com.wonderwheel.cattris"
LANG = next((a.split("=", 1)[1] for a in sys.argv[2:] if a.startswith("--lang=")), "ko-KR")  # 영어: --lang=en-US
root = sys.argv[1]
jobs = [("featureGraphic", [os.path.join(root, "feature-graphic-1024x500.png")]),
        ("phoneScreenshots", sorted(glob.glob(os.path.join(root, "screenshots", "*.png"))))]
if "icon" in sys.argv[2:]:
    jobs.append(("icon", [os.path.join(root, "icon-512.png")]))
s = session()
B = f"https://androidpublisher.googleapis.com/androidpublisher/v3/applications/{PKG}"
U = f"https://androidpublisher.googleapis.com/upload/androidpublisher/v3/applications/{PKG}"
e = s.post(f"{B}/edits"); e.raise_for_status(); eid = e.json()["id"]
for kind, files in jobs:
    r = s.delete(f"{B}/edits/{eid}/listings/{LANG}/{kind}"); print("clear", kind, r.status_code)
    for f in files:
        with open(f, "rb") as fh:
            r = s.post(f"{U}/edits/{eid}/listings/{LANG}/{kind}?uploadType=media", data=fh.read(), headers={"Content-Type": "image/png"})
        print(kind, os.path.basename(f), r.status_code)
        r.raise_for_status()
r = s.post(f"{B}/edits/{eid}:commit"); print("commit", r.status_code, r.text[:200])
