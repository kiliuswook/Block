"""온라인 협동 실연결 시험 — Godot 를 사람 수만큼 띄워 WebRTC 로 잇고 한 판을 같이 치른다 (docs/systems/coop.md 6절).

서버 대신 빈 폴더로 연결 정보를 건넨다(tests/coop_net_peer.gd). 저장은 임시 APPDATA 로 격리한다.
    python tools/coop_net_test.py                     # 사람 2 + AI 2, 45초
    python tools/coop_net_test.py --humans 3 --kill-host 20   # 사람 3, 방장이 20초에 사라진다(이어받기)
    python tools/coop_net_test.py --kill 1:15         # 1번이 15초에 사라진다(AI 가 이어받기)
끝나면 사람마다 마지막 상태와, 따라가는 기기의 격자가 방장 격자와 같은 판 시간에 얼마나 같은지 찍는다.
"""
import argparse, json, os, subprocess, tempfile, time

GODOT = r"C:/Users/SangWook Lee/Downloads/Godot_v4.6.3-stable_win64.exe/Godot_v4.6.3-stable_win64.exe"
DEV = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))

ap = argparse.ArgumentParser()
ap.add_argument("--humans", type=int, default=2)
ap.add_argument("--seed", type=int, default=4242)
ap.add_argument("--time", type=float, default=45.0)
ap.add_argument("--kill-host", type=float, default=-1.0, help="0번(첫 방장)이 이 초에 사라진다")
ap.add_argument("--kill", default="", help="자리:초 — 그 사람이 그 초에 사라진다")
ap.add_argument("--pause", default="", help="자리:초:길이 — 그 사람 앱이 그 초에 그 길이만큼 뒤로 간다 (2026-12-11)")
ap.add_argument("--window", action="store_true", help="창을 띄운다 (기본은 headless)")
ap.add_argument("--shot", default="", help="창 시험: 이 초들에 화면을 찍는다 (예: 6,12)")
ap.add_argument("--down", default="", help="자리:초 — 방장이 판 시간 그 초에 그 냥이를 탈락시킨다 (10초 넘게 관전하는 사람 시험, 2026-12-12)")
ap.add_argument("--after", default="", help="판 끝 뒤 사람마다 하는 일, 쉼표로: lobby:1,stay:6,again:3,see:5 (2026-12-12 판 끝 크래시 시험)")
ap.add_argument("--spike", default="", help="자리:초 — 방장이 판 시간 그 초 뒤 그 냥이 발밑 칸을 가시로 바꾼다(가시 밟기 시험, 2026-12-15)")
ap.add_argument("--rtt-lag", default="", help="자리:ms — 그 사람이 지연 재기 답을 그만큼 늦게 보낸다(먼 사람 흉내, 방장 고르기 시험, 2026-12-19)")
ap.add_argument("--voice", action="store_true", help="음성 채팅 시험 — 모두 마이크 대신 시험음을 보낸다 (2026-12-14)")
ap.add_argument("--godot", default=GODOT, help="다른 실행 파일 — 릴리스 템플릿으로 돌려 볼 때")
ap.add_argument("--check-motion", action="store_true", help="Check four networked actor poses")
a = ap.parse_args()
if a.check_motion and a.humans != 4:
    ap.error("--check-motion requires --humans 4")

kills = {}
if a.kill_host > 0:
    kills[0] = a.kill_host
if a.kill:
    s, t = a.kill.split(":")
    kills[int(s)] = float(t)

work = tempfile.mkdtemp(prefix="cattris_coopnet_")
sig = os.path.join(work, "sig")
os.makedirs(sig)
procs = []
for s in range(a.humans):
    appdata = os.path.join(work, "appdata%d" % s)
    os.makedirs(appdata)
    args = [a.godot] + ([] if a.window else ["--headless"]) + ["--path", DEV,
            "res://tests/coop_net_peer.tscn", "--", "--mobile",
            "--seat=%d" % s, "--humans=%d" % a.humans, "--dir=" + sig.replace("\\", "/"),
            "--seed=%d" % a.seed, "--time=%g" % a.time, "--net-log",
            "--out=" + os.path.join(work, "peer%d.json" % s).replace("\\", "/")]
    if a.check_motion:
        args.append("--check-motion")
    if a.shot:
        args.append("--shot=" + a.shot)
    if a.voice:
        args.append("--voice-tone")
    if a.pause and int(a.pause.split(":")[0]) == s:
        args.append("--pause=" + ":".join(a.pause.split(":")[1:]))
    if a.down:
        args.append("--down=" + a.down)
    if a.rtt_lag and int(a.rtt_lag.split(":")[0]) == s:
        args.append("--rtt-lag=" + a.rtt_lag.split(":")[1])
    if a.spike:
        args.append("--spike=" + a.spike)
    af = a.after.split(",") if a.after else []
    if s < len(af):
        args.append("--after=" + af[s])
    if s in kills:
        args.append("--quit-at=%g" % kills[s])
    env = dict(os.environ, APPDATA=appdata)
    log = open(os.path.join(work, "peer%d.log" % s), "w", encoding="utf-8", errors="replace")
    procs.append((subprocess.Popen(args, env=env, stdout=log, stderr=subprocess.STDOUT), log))
    time.sleep(0.3)

print("work:", work)
t0 = time.time()
while any(p.poll() is None for p, _ in procs) and time.time() - t0 < a.time + 90:
    time.sleep(2)
for p, log in procs:
    if p.poll() is None:
        p.kill()
    log.close()

reports = {}
for s in range(a.humans):
    path = os.path.join(work, "peer%d.json" % s)
    if not os.path.exists(path):
        print("seat %d: no report" % s)
        continue
    reports[s] = json.load(open(path, encoding="utf-8"))

for s, d in reports.items():
    print("seat %d: state=%s role=%s host=%s started=%s playing=%s t=%s run=%s cells=%s best=%s lava=%s downs=%s out=%s up=%s gone=%s"
          % (s, d["state"], d["role"], d["host"], d["started"], d["playing"], d["t"], d["run_time"], d["cells"],
             d["best"], d["lava"], d["downs"], d["out_place"], d["up"], d["gone"]))
    print("    net_out=%s my_place=%s" % (d.get("net_out"), d.get("my_place")))
    if "voice" in d:
        print("    voice sent=%s got=%s rms=%s" % (d["voice"]["sent"], d["voice"]["got"], d["voice"]["rms"]))
    for c in d["cats"]:
        print("    seat=%s ai=%-5s remote=%-5s alive=%-5s out=%-5s life=%s at=(%s,%s)"
              % (c["seat"], c["ai"], c["remote"], c["alive"], c["out"], c["life"], c["x"], c["y"]))


def near(hist, t, tol=60):
    best = None
    for k, v in hist.items():
        dk = abs(int(k) - t)
        if dk <= tol and (best is None or dk < best[0]):
            best = (dk, v)
    return best


# 따라가는 기기의 격자를 같은 판 시간(±0.06초)의 방장 격자와 견준다 — 방장이 바뀌면 그 뒤는 새 방장과.
finals = [d for d in reports.values() if d["state"] == "done"]
hs = finals[0]["host"] if finals else 0
host0 = reports.get(hs)
if host0:
    for s, d in reports.items():
        if s == hs or d["state"] == "killed":
            continue
        same = diff = miss = 0
        for k, v in d["hist"].items():
            t = int(k)
            if t > float(host0["run_time"]) * 1000:
                continue  # 방장이 사라진 뒤
            m = near(host0["hist"], t)
            if m is None:
                miss += 1
            elif m[1] == v or any(abs(int(k2) - t) <= 250 and v2 == v for k2, v2 in host0["hist"].items()):
                same += 1  # 0.25초 안의 방장 격자 중 하나와 같다 (받는 시점이 한두 줄 늦을 수 있다)
            else:
                diff += 1
        tot = max(same + diff, 1)
        print("seat %d grid vs host: same %d / %d (%.0f%%), no host sample %d" % (s, same, same + diff, 100.0 * same / tot, miss))
print("logs:", work)
failed = False
for s, (p, _) in enumerate(procs):
    text = open(os.path.join(work, "peer%d.log" % s), encoding="utf-8", errors="replace").read()
    errs = [l for l in text.splitlines() if "SCRIPT ERROR" in l or l.startswith("ERROR")]
    print("seat %d: exit=%s errors=%d %s" % (s, p.returncode, len(errs), sorted(set(errs))[:8]))

    if a.check_motion:
        seen = {line.split()[1] for line in text.splitlines() if line.startswith("MOTION ")}
        expected = {f"{i}/{k}" for i in range(4) for k in ("run", "double", "hold", "slide", "gear")}
        print("motion", len(seen), "missing", sorted(expected - seen))
        failed |= bool(expected - seen or errs or p.returncode)
if failed:
    raise SystemExit(1)
