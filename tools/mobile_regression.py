"""Serial mobile regressions. Run after importing the project with Godot 4.6."""
import argparse
import os
from pathlib import Path
import subprocess
import tempfile
import time

ROOT = Path(__file__).resolve().parents[1]
LIMITS = dict(mobile_layout=150, drag_scroll=60, mycat=60, weapons=90, coop=420, solo=900)


def run(name, godot, output, full):
    limit = LIMITS[name]
    args = [godot, "--headless", "--path", str(ROOT), "--fixed-fps", "60",
            f"res://tests/test_{name}.tscn", "--", "--mobile"]
    if name in ("coop", "solo"):
        if full:
            limit *= 6
        else:
            args.append("--runs=1")
    log = output / (name + ".log")
    start = time.monotonic()
    with tempfile.TemporaryDirectory() as profile, log.open("wb") as stream:
        env = dict(os.environ, APPDATA=profile, XDG_DATA_HOME=profile, HOME=profile)
        try:
            result = subprocess.run(args, env=env, timeout=limit, stdout=stream,
                                    stderr=subprocess.STDOUT, creationflags=getattr(subprocess, "CREATE_NO_WINDOW", 0))
        except subprocess.TimeoutExpired:
            print(f"{name} TIMEOUT {limit}s {log}", flush=True)
            return False
    text = log.read_text(encoding="utf-8", errors="replace")
    ok = result.returncode == 0 and "ALL TESTS PASSED" in text and "SCRIPT ERROR:" not in text
    before, _, after = text.partition("ALL TESTS PASSED")
    ok = ok and "ERROR:" not in before
    note = " (inspect shutdown diagnostics)" if "ERROR:" in after or "leaked at exit" in text else ""
    print(f"{name} {'PASS' if ok else 'FAIL'} {time.monotonic()-start:.1f}s {log}{note}", flush=True)
    return ok


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--godot", default="godot")
    parser.add_argument("--out", type=Path, required=True)
    parser.add_argument("--full", action="store_true", help="Use the original AI sample counts")
    parser.add_argument("suites", nargs="*")
    opts = parser.parse_args()
    opts.out.mkdir(parents=True, exist_ok=True)
    if set(opts.suites) - LIMITS.keys():
        parser.error("Available suites: " + ", ".join(LIMITS))
    checks = [run(name, opts.godot, opts.out, opts.full) for name in opts.suites or LIMITS]
    raise SystemExit(0 if all(checks) else 1)
