# AAB 를 플레이 트랙에 초안(draft)으로 올린다. 사용: python tools/play_upload.py build/play/cattris.aab beta [버전이름 [출시노트 폴더]]
# 출시노트 폴더 = store/release_notes/<버전>/<언어>.txt (예: ko-KR.txt, en-US.txt)
import sys, os, json
sys.path.insert(0, os.path.expandvars(r"%USERPROFILE%\.claude\tools\play"))
from play_auth import session
PKG = "com.wonderwheel.cattris"
aab, track = sys.argv[1], sys.argv[2]
vname = sys.argv[3] if len(sys.argv) > 3 else "0.1.0"
notes = []
if len(sys.argv) > 4:
    for fn in sorted(os.listdir(sys.argv[4])):
        if fn.endswith(".txt"):
            notes.append({"language": fn[:-4], "text": open(os.path.join(sys.argv[4], fn), encoding="utf-8").read().strip()})
s = session()
B = f"https://androidpublisher.googleapis.com/androidpublisher/v3/applications/{PKG}"
e = s.post(f"{B}/edits"); e.raise_for_status(); eid = e.json()["id"]
with open(aab, "rb") as f:
    r = s.post(f"https://androidpublisher.googleapis.com/upload/androidpublisher/v3/applications/{PKG}/edits/{eid}/bundles?uploadType=media",
               data=f, headers={"Content-Type": "application/octet-stream"}, timeout=1800)
print("bundle", r.status_code, r.text[:300]); r.raise_for_status()
vc = r.json()["versionCode"]
r = s.put(f"{B}/edits/{eid}/tracks/{track}", json={"track": track, "releases": [{"name": "%s (%d)" % (vname, vc), "versionCodes": [str(vc)], "status": "draft", **({"releaseNotes": notes} if notes else {})}]})
print("track", r.status_code, r.text[:300]); r.raise_for_status()
r = s.post(f"{B}/edits/{eid}:commit")
print("commit", r.status_code, r.text[:400])
