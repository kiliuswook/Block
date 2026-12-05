"""4인 대전 네트워크 실연결 시험 — Godot 를 사람 수만큼 띄워 서로 WebRTC 로 잇고 한 판을 끝까지 치른다.

서버 대신 빈 폴더로 연결 정보를 건넨다(tests/battle_net_peer.gd). 저장은 임시 APPDATA 로 격리한다.
    python tools/battle_net_test.py                  # 사람 3 + AI 1, 1번이 10초에 가짜 공격, 2번이 18초에 끊김, 0번(방장)이 28초에 끊김
    python tools/battle_net_test.py --humans 2 --ai 2 --plain   # 끊김·가짜 공격 없이
끝나면 사람마다 마지막 상태(JSON)와 요약을 찍는다. docs/systems/battle.md 8.6절.
"""
import argparse, json, os, shutil, subprocess, sys, tempfile, time

GODOT = r"C:/Users/SangWook Lee/Downloads/Godot_v4.6.3-stable_win64.exe/Godot_v4.6.3-stable_win64.exe"
DEV = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))

ap = argparse.ArgumentParser()
ap.add_argument("--humans", type=int, default=3)
ap.add_argument("--ai", type=int, default=1)
ap.add_argument("--seed", type=int, default=4242)
ap.add_argument("--plain", action="store_true", help="끊김·가짜 공격 없이")
ap.add_argument("--window", action="store_true", help="창을 띄운다 (기본은 headless)")
a = ap.parse_args()

work = tempfile.mkdtemp(prefix="cattris_net_")
sig = os.path.join(work, "sig")
os.makedirs(sig)
procs = []
for s in range(a.humans):
    appdata = os.path.join(work, "appdata%d" % s)
    os.makedirs(appdata)
    args = [GODOT] + ([] if a.window else ["--headless"]) + ["--path", DEV, "res://tests/battle_net_peer.tscn", "--",
            "--seat=%d" % s, "--humans=%d" % a.humans, "--ai=%d" % a.ai, "--dir=" + sig.replace("\\", "/"),
            "--seed=%d" % a.seed, "--out=" + os.path.join(work, "peer%d.json" % s).replace("\\", "/")]
    if not a.plain:
        if s == 1:
            args.append("--fake-attack=10")
        if s == 2:
            args.append("--quit-at=18")
        if s == 0 and a.humans >= 3:
            args.append("--quit-at=28")
    env = dict(os.environ, APPDATA=appdata)
    log = open(os.path.join(work, "peer%d.log" % s), "w", encoding="utf-8", errors="replace")
    procs.append((subprocess.Popen(args, env=env, stdout=log, stderr=subprocess.STDOUT), log))
    time.sleep(0.3)

print("work:", work)
t0 = time.time()
while any(p.poll() is None for p, _ in procs) and time.time() - t0 < 480:
    time.sleep(2)
for p, log in procs:
    if p.poll() is None:
        p.kill()
    log.close()

ok = True
for s in range(a.humans):
    path = os.path.join(work, "peer%d.json" % s)
    if not os.path.exists(path):
        print("seat %d: no report" % s)
        ok = False
        continue
    d = json.load(open(path, encoding="utf-8"))
    print("seat %d: state=%s host=%s started=%s clock=%s ended=%s rejected=%s up=%s gone=%s got=%s floors=%s"
          % (s, d["state"], d["host"], d["started"], d["clock"], d["ended"], d["rejected"], d["up"], d["gone"],
             d["garbage_got"], d["my_floors"]))
    for w in d["why"]:
        print("    rejected:", w)
    for f in d["feeds"]:
        print("    %-40s ai=%-5s alive=%-5s rank=%s floors=%s placed=%s sent=%s got=%s cells=%s"
              % (f["id"], f["ai"], f["alive"], f["rank"], f["floors"], f["placed"], f["sent"], f["got"], f["cells"]))
    print("    votes:", d["votes"])
print("logs:", work)
