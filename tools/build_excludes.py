"""출시 전 냥이 그림을 모바일 빌드에서 빼는 익스포트 필터를 맞춘다.

규칙(docs/systems/build_size.md 3절): CustomCat.LATER_CHARS 에 든 냥이의 그림
(완성 렌더·회색 실루엣·파츠 레이어)과 목소리(shared/assets/audio/voice/<언어>/<냥이>/, docs/systems/voice.md)는 업로드하는 모바일 빌드(WebMobile·Mobile·PlayStore·iOS)에
넣지 않는다. 냥이를 출시하면 LATER_CHARS 에서 지우고 이 스크립트를 다시 돌리면 그림이 돌아온다.

  python tools/build_excludes.py          # export_presets.cfg 를 고친다
  python tools/build_excludes.py --check  # 어긋나 있으면 1 로 끝난다 (빌드 전 점검)
"""
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
PRESETS = ROOT / "export_presets.cfg"
CUSTOM_CAT = ROOT / "core/scripts/custom_cat.gd"
TARGETS = {"WebMobile", "Mobile", "PlayStore", "iOS"}
MARK = "shared/assets/cats/"
VOICE_MARK = "shared/assets/audio/voice/"


def later_chars() -> list[str]:
    src = CUSTOM_CAT.read_text(encoding="utf-8")
    m = re.search(r"const LATER_CHARS: Array\[String\] = \[(.*?)\]", src, re.S)
    if not m:
        sys.exit("LATER_CHARS 를 custom_cat.gd 에서 못 찾았다")
    return re.findall(r'"(char\d+)"', m.group(1))


def cat_patterns(chars: list[str]) -> list[str]:
    out = []
    for c in chars:
        out += [f"{MARK}{c}_*", f"{MARK}gray/{c}_*", f"{MARK}parts/{c}/*", f"{MARK}stage/{c}/*",
                f"{VOICE_MARK}*/{c}/*"]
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
        if line.startswith("exclude_filter=") and name in TARGETS:
            items = [s.strip() for s in line[len("exclude_filter="):].strip('"').split(",") if s.strip()]
            keep = [s for s in items if not s.startswith((MARK, VOICE_MARK))]
            new = 'exclude_filter="' + ", ".join(keep + pats) + '"'
            if new != line:
                changed.append(name)
                lines[i] = new
    if check:
        if changed:
            print("어긋남:", ", ".join(changed), "→ python tools/build_excludes.py 를 돌릴 것")
            return 1
        print("OK: 출시 전 냥이", len(later_chars()), "종이 모바일 빌드에서 빠져 있다")
        return 0
    PRESETS.write_text("\n".join(lines), encoding="utf-8")
    print("고침:", ", ".join(changed) if changed else "없음", f"(냥이 {len(later_chars())}종)")
    return 0


if __name__ == "__main__":
    sys.exit(main())
