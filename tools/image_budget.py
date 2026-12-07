"""그림 용량 규칙을 .import 파일에 맞춘다 (docs/systems/build_size.md 4절).

규칙
  1. 모든 그림: 밉맵 끔 (mipmaps/generate=false). 2D 선형 필터는 밉맵을 읽지 않는다.
  2. 큰 그림 (원본 파일이 BIG_BYTES 이상): 손실 압축 WebP (compress/mode=1, lossy_quality=QUALITY).
     작은 그림은 무손실 그대로 둔다 — 줄어드는 양이 적고 테두리가 깨질 위험만 있다.
  대상은 SCAN 폴더의 png/jpg/webp. 앱 아이콘(mobile/icons)과 밉맵을 실제로 쓰는 스플래시는 뺀다.

  python tools/image_budget.py           # .import 를 고친다 → Godot --import 를 다시 돌릴 것
  python tools/image_budget.py --check   # 어긋난 파일을 찍고 1 로 끝난다
"""
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
SCAN = ["shared/assets", "mobile/assets", "mobile/ui", "mobile/battle", "core"]
SKIP = ["mobile/icons/", "addons/"]
# 다른 작업이 고치는 중이라 건드리지 않는 파일(정리되면 지운다)
HOLD: list[str] = [f"shared/assets/ui/tier_{n}.png" for n in range(1, 6)]
EXTS = {".png", ".jpg", ".jpeg", ".webp"}
BIG_BYTES = 50_000
QUALITY = 0.9
BOM = bytes([0xEF, 0xBB, 0xBF])


def wanted(src: Path) -> dict[str, str]:
    big = src.stat().st_size >= BIG_BYTES
    out = {"mipmaps/generate": "false"}
    if big:
        out["compress/mode"] = "1"
        out["compress/lossy_quality"] = str(QUALITY)
    return out


def main() -> int:
    sys.stdout.reconfigure(encoding="utf-8")
    check = "--check" in sys.argv
    bad = []
    lossy = 0
    for base in SCAN:
        for imp in sorted((ROOT / base).rglob("*.import")):
            src = imp.with_suffix("")
            rel = src.relative_to(ROOT).as_posix()
            if src.suffix.lower() not in EXTS or not src.exists():
                continue
            if any(rel.startswith(s) for s in SKIP) or rel in HOLD:
                continue
            raw = imp.read_bytes()
            bom = raw.startswith(BOM)
            text = raw.decode("utf-8-sig")
            if 'importer="texture"' not in text:
                continue
            want = wanted(src)
            if want.get("compress/mode") == "1":
                lossy += 1
            lines = text.split("\n")
            changed = False
            for i, line in enumerate(lines):
                key = line.split("=", 1)[0]
                if key in want and line != f"{key}={want[key]}":
                    lines[i] = f"{key}={want[key]}"
                    changed = True
            if changed:
                bad.append(rel)
                if not check:
                    imp.write_bytes("\n".join(lines).encode("utf-8"))
    if check:
        for b in bad:
            print("어긋남:", b)
        print(f"{'OK' if not bad else '고칠 것 ' + str(len(bad)) + '개'} (손실 압축 대상 {lossy}장)")
        return 1 if bad else 0
    print(f"고친 .import {len(bad)}개 (손실 압축 대상 {lossy}장) — Godot --import 를 다시 돌릴 것")
    return 0


if __name__ == "__main__":
    sys.exit(main())
