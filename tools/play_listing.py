# 플레이 스토어 등록정보(글)를 store/play/<언어>.json 에서 올린다. 사용: python tools/play_listing.py [ko-KR]
import sys, os, json
sys.path.insert(0, os.path.expandvars(r"%USERPROFILE%\.claude\tools\play"))
from play_auth import session
PKG = "com.wonderwheel.cattris"
lang = sys.argv[1] if len(sys.argv) > 1 else "ko-KR"
here = os.path.dirname(os.path.abspath(__file__))
data = json.load(open(os.path.join(here, "..", "store", "play", lang + ".json"), encoding="utf-8"))
s = session()
B = f"https://androidpublisher.googleapis.com/androidpublisher/v3/applications/{PKG}"
e = s.post(f"{B}/edits"); e.raise_for_status(); eid = e.json()["id"]
r = s.put(f"{B}/edits/{eid}/listings/{lang}", json={"language": lang, **data}); print("listing", r.status_code)
r.raise_for_status()
r = s.put(f"{B}/edits/{eid}/details", json={"defaultLanguage": "ko-KR", "contactEmail": "contact@wonderwheel.co.kr", "contactWebsite": "https://wonderwheel.co.kr"})
print("details", r.status_code, r.text[:300])
r = s.post(f"{B}/edits/{eid}:commit"); print("commit", r.status_code, r.text[:300])
