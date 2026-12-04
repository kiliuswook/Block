# AAB 를 플레이 트랙에 초안(draft)으로 올린다. 사용: python tools/play_upload.py build/play/cattris.aab beta
import sys, os, json
sys.path.insert(0, os.path.expandvars(r"%USERPROFILE%\.claude\tools\play"))
from play_auth import session
PKG = "com.wonderwheel.cattris"
aab, track = sys.argv[1], sys.argv[2]
s = session()
B = f"https://androidpublisher.googleapis.com/androidpublisher/v3/applications/{PKG}"
e = s.post(f"{B}/edits"); e.raise_for_status(); eid = e.json()["id"]
with open(aab, "rb") as f:
    r = s.post(f"https://androidpublisher.googleapis.com/upload/androidpublisher/v3/applications/{PKG}/edits/{eid}/bundles?uploadType=media",
               data=f, headers={"Content-Type": "application/octet-stream"}, timeout=1800)
print("bundle", r.status_code, r.text[:300]); r.raise_for_status()
vc = r.json()["versionCode"]
r = s.put(f"{B}/edits/{eid}/tracks/{track}", json={"track": track, "releases": [{"name": "0.1.0 (%d)" % vc, "versionCodes": [str(vc)], "status": "draft"}]})
print("track", r.status_code, r.text[:300]); r.raise_for_status()
r = s.post(f"{B}/edits/{eid}:commit")
print("commit", r.status_code, r.text[:400])
