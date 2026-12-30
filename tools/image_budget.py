"""그림 용량 규칙을 .import 파일에 맞춘다 (docs/systems/build_size.md 4절).

규칙
  1. 축소 표시하는 공통 UI는 무손실과 밉맵을 유지한다. 나머지는 밉맵을 끈다.
  2. 큰 그림 (원본 파일이 BIG_BYTES 이상): 손실 압축 WebP (compress/mode=1, lossy_quality=QUALITY).
     작은 그림은 무손실 그대로 둔다 — 줄어드는 양이 적고 테두리가 깨질 위험만 있다.
  대상은 SCAN 폴더의 png/jpg/webp. 앱 아이콘(mobile/icons)과 밉맵을 실제로 쓰는 스플래시는 뺀다.

  python tools/image_budget.py           # .import 를 고친다 → Godot --import 를 다시 돌릴 것
  python tools/image_budget.py --check   # 어긋난 파일을 찍고 1 로 끝난다
"""
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
SCAN = ["shared/assets", "shared/sky_race", "mobile/assets", "mobile/ui", "mobile/battle", "core"]
SKIP = ["mobile/icons/", "addons/"]
# 다른 작업이 고치는 중이라 건드리지 않는 파일(정리되면 지운다)
HOLD: list[str] = []
EXTS = {".png", ".jpg", ".jpeg", ".webp"}
BIG_BYTES = 50_000
QUALITY = 0.9
BOM = bytes([0xEF, 0xBB, 0xBF])


# 로비에서 선형 밉맵 필터로 축소하는 그림만 지정한다.
UI_MIPMAPS = {
    "mobile/ui/store_art": {
        "bonus-cube.png", "die-small.png", "vip-crown.png",
        "vip-small.png",
    },
    "shared/assets/ui": {
        "art_attend.png", "art_crown.png", "art_dice.png",
        "art_empty_chest.png", "art_mail.png", "art_sfx.png",
        "art_ticket.png", "can.png", "capsule_bot_blue.png",
        "capsule_bot_cream.png", "capsule_bot_green.png", "capsule_bot_mint.png",
        "capsule_bot_navy.png", "capsule_bot_orange.png", "capsule_bot_pink.png",
        "capsule_bot_purple.png", "capsule_bot_red.png", "capsule_bot_yellow.png",
        "capsule_lid.png", "coin.png", "gift.png",
        "machine_can.png", "machine_can_caps.png", "machine_can_glass.png",
        "machine_pick.png", "machine_pick_caps.png", "machine_pick_glass.png",
        "machine_random.png", "machine_random_caps.png", "machine_random_glass.png",
        "shop_can_1.png", "shop_can_2.png", "shop_can_3.png",
        "shop_can_4.png", "shop_can_5.png", "shop_gold_1.png",
        "shop_gold_2.png", "shop_vip.png", "sky_coupon.png",
        "sky_letter.png", "sky_prize.png",
    },
}


def wanted(src: Path) -> dict[str, str]:
    if src.name in UI_MIPMAPS.get(src.parent.relative_to(ROOT).as_posix(), ()):
        return {"mipmaps/generate": "true", "compress/mode": "0"}
    big = src.stat().st_size >= BIG_BYTES
    out = {"mipmaps/generate": "false"}
    # 얇은 외곽선과 파츠 경계가 확대·변형 시 번지지 않게 유지한다.
    if src.parent == ROOT / "core/scripts/reviewed":
        out["compress/mode"] = "0"
    elif big:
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
