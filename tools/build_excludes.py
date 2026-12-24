"""출시 전 냥이 그림을 모바일 빌드에서 빼는 익스포트 필터를 맞춘다.

규칙(docs/systems/build_size.md 3절): CustomCat.LATER_CHARS 에 든 냥이의 그림
(완성 렌더·회색 실루엣·파츠 레이어)과 목소리(shared/assets/audio/voice/<언어>/<냥이>/, docs/systems/voice.md)는 업로드하는 모바일 빌드(WebMobile·Mobile·PlayStore·iOS)에
넣지 않는다. 냥이를 출시하면 LATER_CHARS 에서 지우고 이 스크립트를 다시 돌리면 그림이 돌아온다.

냥이 목소리 (2026-12-18 원더 "냥이 목소리를 포함한 모든 음성작업은 빌드에 포함되지 않도록"):
VOICE_IN_BUILD 가 False 면 목소리 음원 폴더 전체(shared/assets/audio/voice/*)를 모든 내보내기 설정
(Web·WebMobile·Steam·Mobile·PlayStore·iOS)에서 뺀다. 게임 쪽 스위치는 core/autoload/voice.gd 의 ENABLED.
다시 켤 때는 둘 다 True 로 바꾸고 이 스크립트를 돌린다(그때는 출시 전 냥이 목소리만 모바일 빌드에서 빠진다).

게임이 읽지 않는 폴더 (2026-12-21, build_size.md 2.3절):
FIXED 의 경로는 그 프리셋의 exclude_filter 에 늘 있어야 한다(없으면 더한다). 스토어 등록 자료 store/*(스크린샷 24 MB)는
모든 모바일 프리셋에서, CrazyGames 웹 빌드(docs/systems/crazygames.md)는 영상·앱 아이콘·iOS 플러그인도 뺀다.

  python tools/build_excludes.py          # export_presets.cfg 를 고친다
  python tools/build_excludes.py --check  # 어긋나 있으면 1 로 끝난다 (빌드 전 점검)
"""
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
PRESETS = ROOT / "export_presets.cfg"
CUSTOM_CAT = ROOT / "core/scripts/custom_cat.gd"
TARGETS = {"WebMobile", "Mobile", "PlayStore", "iOS", "CrazyGames"}
ALL_PRESETS = TARGETS | {"Web", "Steam"}  # 목소리를 뺄 때는 모든 설정에서
MARK = "shared/assets/cats/"
VOICE_MARK = "shared/assets/audio/voice/"
VOICE_IN_BUILD = False  # 2026-12-18 목소리 빌드 제외 — voice.gd ENABLED 와 같이 바꾼다
VOICE_ALL = f"{VOICE_MARK}*"
STORE = ["store/*"]  # 스토어 등록 자료 — 게임 코드가 읽지 않는다
# 2026-12-24 원더 "회사 로고 이후에 인트로 영상은 제외": 인트로를 틀지 않으므로(title_mobile.gd INTRO_ENABLED) 영상도 뺀다.
# 원더휠 CI 영상(shared/assets/video/)은 부트에서 쓰니 남긴다.
INTRO = ["mobile/assets/video/*"]
FIXED = {
    "WebMobile": STORE + INTRO, "Mobile": STORE + INTRO, "PlayStore": STORE + INTRO, "iOS": STORE + INTRO,
    # CrazyGames: 원더휠 스플래시·인트로 영상은 이 빌드에서 틀지 않는다(crazy_games.gd), 앱 아이콘·iOS 플러그인은 웹에 안 쓴다.
    # launch_blank.png 는 boot_splash/image 라 남긴다.
    "CrazyGames": STORE + ["mobile/assets/video/*", "shared/assets/video/*", "mobile/icons/android_*",
                           "mobile/icons/ios_*", "ios/*",
                           # 보관 중인 UI 스킨(토이·젤리) — 웹에서는 --skin= 인자를 줄 수 없어 지금 스킨(블록)만 쓴다
                           "shared/assets/ui/toy/*", "shared/assets/ui/jelly/*"],
}


def later_chars() -> list[str]:
    src = CUSTOM_CAT.read_text(encoding="utf-8")
    m = re.search(r"const LATER_CHARS: Array\[String\] = \[(.*?)\]", src, re.S)
    if not m:
        sys.exit("LATER_CHARS 를 custom_cat.gd 에서 못 찾았다")
    return re.findall(r'"(char\d+)"', m.group(1))


def cat_patterns(chars: list[str]) -> list[str]:
    out = []
    for c in chars:
        out += [f"{MARK}{c}_*", f"{MARK}gray/{c}_*", f"{MARK}parts/{c}/*", f"{MARK}stage/{c}/*"]
        if VOICE_IN_BUILD:
            out.append(f"{VOICE_MARK}*/{c}/*")
    return out


def main() -> int:
    sys.stdout.reconfigure(encoding="utf-8")
    check = "--check" in sys.argv
    pats = cat_patterns(later_chars())
    lines = PRESETS.read_text(encoding="utf-8").split("\n")
    name = ""
    changed = []
    for i, line in enumerate(lines):
        if line.startswith("name="):
            name = line[5:].strip('"')
        voice_off = not VOICE_IN_BUILD and line.startswith("exclude_filter=") and name in ALL_PRESETS
        if line.startswith("exclude_filter=") and (name in TARGETS or voice_off):
            items = [s.strip() for s in line[len("exclude_filter="):].strip('"').split(",") if s.strip()]
            fixed = FIXED.get(name, [])
            items = [s for s in items if s not in fixed]  # 늘 끝에 다시 붙인다 (순서를 한 가지로)
            if name in TARGETS:
                keep = [s for s in items if not s.startswith((MARK, VOICE_MARK))]
                add = list(pats)
            else:  # 모바일이 아닌 설정(Web·Steam)은 냥이 그림은 그대로 두고 목소리만 맞춘다
                keep = [s for s in items if not s.startswith(VOICE_MARK)]
                add = []
            if voice_off:
                add.append(VOICE_ALL)
            add += fixed
            new = 'exclude_filter="' + ", ".join(keep + add) + '"'
            if new != line:
                changed.append(name)
                lines[i] = new
    if check:
        if changed:
            print("어긋남:", ", ".join(changed), "→ python tools/build_excludes.py 를 돌릴 것")
            return 1
        print("OK: 출시 전 냥이", len(later_chars()), "종이 모바일 빌드에서 빠져 있다"
              + ("" if VOICE_IN_BUILD else " · 냥이 목소리 음원은 모든 빌드에서 빠져 있다"))
        return 0
    PRESETS.write_text("\n".join(lines), encoding="utf-8")
    print("고침:", ", ".join(changed) if changed else "없음", f"(냥이 {len(later_chars())}종)")
    return 0


if __name__ == "__main__":
    sys.exit(main())
