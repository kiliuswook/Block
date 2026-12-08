"""캣트리스 효과음을 44.1kHz 로 합성해 OGG 로 굽는다 (장난감 블록 톤).

    python tools/make_sfx.py            # shared/assets/audio/sfx/*.ogg 전부 다시 만들기
    python tools/make_sfx.py click gold # 몇 개만
    python tools/make_sfx.py --wav DIR  # 확인용 wav 도 DIR 에 남기기

예전 sfx.gd 는 게임 안에서 22kHz 사각파·톱니파로 바로 만들어 칩튠 같은 소리가 났다.
여기서는 같은 이름·같은 길이감·같은 음정(코드가 pitch_scale 로 올리고 내린다)을 지키면서
나무 마림바·글로켄슈필·플라스틱 톡·고무 퐁 같은 '장난감 상자' 재료로 다시 만든다.
힉스필드 효과음 모델(mirelo)로 먼저 뽑아 봤지만 무음·잡음이 많아 쓰지 않았다
(docs/systems/sound.md 참고).
"""
import os
import subprocess
import sys
import tempfile

import numpy as np
import soundfile as sf
from scipy.signal import butter, sosfilt, fftconvolve

SR = 44100
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "shared", "assets", "audio", "sfx")
rng = np.random.default_rng(7)


# --- 재료 -------------------------------------------------------------------

def buf(dur):
    return np.zeros(int(dur * SR))


def put(b, t0, x, gain=1.0):
    i = int(t0 * SR)
    n = min(len(x), len(b) - i)
    if n > 0:
        b[i:i + n] += x[:n] * gain
    return b


def env_exp(n, tau, attack=0.002):
    t = np.arange(n) / SR
    a = np.minimum(t / max(attack, 1e-4), 1.0)
    return a * np.exp(-t / tau)


def midi(m):
    return 440.0 * 2 ** ((m - 69) / 12)


def mix(a, b, gb=1.0):
    """길이가 다른 두 소리를 앞에 맞춰 더한다."""
    n = max(len(a), len(b))
    y = np.zeros(n)
    y[:len(a)] += a
    y[:len(b)] += b * gb
    return y


def modal(f, dur, modes, attack=0.0015):
    """modes = [(배수, 세기, 감쇠 초)] — 막대·종을 두드린 소리."""
    n = int(dur * SR)
    t = np.arange(n) / SR
    y = np.zeros(n)
    for ratio, amp, tau in modes:
        fr = f * ratio
        if fr > SR * 0.45:
            continue
        y += amp * np.sin(2 * np.pi * fr * t + rng.uniform(0, 6.28)) * env_exp(n, tau, attack)
    # 덜 사그라든 채 잘리면 딸깍 소리가 난다: 끝 1/4 을 부드럽게 접는다
    f = max(1, n // 4)
    y[-f:] *= np.cos(np.linspace(0, np.pi / 2, f)) ** 2
    return y


def marimba(f, dur=0.6, bright=1.0):
    return mix(modal(f, dur, [(1, 1.0, 0.22), (3.93, 0.28 * bright, 0.05), (9.2, 0.08 * bright, 0.015)]),
               mallet(0.012, 2500 * bright), 0.25)


def xylo(f, dur=0.5):
    return mix(modal(f, dur, [(1, 1.0, 0.12), (3.0, 0.35, 0.05), (6.0, 0.12, 0.02)]), mallet(0.008, 4000), 0.3)


def glock(f, dur=1.2):
    return modal(f, dur, [(1, 1.0, 0.6), (2.76, 0.35, 0.18), (5.4, 0.15, 0.07), (8.93, 0.06, 0.03)])


def bell(f, dur=1.5):
    return modal(f, dur, [(1, 1.0, 0.8), (2.0, 0.5, 0.5), (3.0, 0.25, 0.3), (4.2, 0.15, 0.15), (5.4, 0.08, 0.08)])


def pluck(f, dur=0.5, damp=0.996):
    """카플러스-스트롱 줄 뜯기 (우쿨렐레·카림바 사이)."""
    n = int(dur * SR)
    p = max(2, int(SR / f))
    line = rng.uniform(-1, 1, p)
    line = sosfilt(butter(1, 3000, "low", fs=SR, output="sos"), line)
    y = np.zeros(n)
    for i in range(n):
        v = line[i % p]
        y[i] = v
        line[i % p] = damp * 0.5 * (v + line[(i + 1) % p])
    return y * env_exp(n, dur, 0.001) / (np.max(np.abs(y)) + 1e-9)


def noise(dur):
    return rng.uniform(-1, 1, int(dur * SR))


def band(x, lo, hi, order=2):
    return sosfilt(butter(order, [lo, hi], "band", fs=SR, output="sos"), x)


def low(x, fc, order=2):
    return sosfilt(butter(order, fc, "low", fs=SR, output="sos"), x)


def high(x, fc, order=2):
    return sosfilt(butter(order, fc, "high", fs=SR, output="sos"), x)


def mallet(dur, fc):
    n = int(dur * SR)
    return low(noise(dur), fc) * env_exp(n, dur / 4, 0.0005)


def sweep(f0, f1, dur, tau=None, curve="exp", shape="sine"):
    n = int(dur * SR)
    t = np.linspace(0, 1, n)
    f = f0 * (f1 / f0) ** t if curve == "exp" else f0 + (f1 - f0) * t
    ph = 2 * np.pi * np.cumsum(f) / SR
    if shape == "tri":
        s = 2 / np.pi * np.arcsin(np.sin(ph))
    else:
        s = np.sin(ph)
    return s * env_exp(n, tau or dur / 3, 0.001)


def pop(f=600, dur=0.08, drop=0.5):
    """고무 마개 '뽁': 빠르게 떨어지는 사인 + 아주 짧은 바람."""
    y = sweep(f * 1.8, f * drop, dur, dur / 3)
    return y + band(noise(dur), 800, 4000) * env_exp(int(dur * SR), 0.006) * 0.25


def knock(f=700, dur=0.12, body=1.0):
    """나무 블록 '톡': 짧은 공명 둘 + 딱 소리."""
    y = modal(f, dur, [(1, 1.0, 0.025 * body), (2.3, 0.45, 0.012 * body), (4.1, 0.2, 0.006)])
    return y + band(noise(dur), f * 1.5, min(f * 8, 16000)) * env_exp(int(dur * SR), 0.003) * 0.6


def thump(f0=150, f1=50, dur=0.25, tau=0.07):
    """둥 — 낮게 떨어지는 사인 + 부드러운 앞소리."""
    y = sweep(f0, f1, dur, tau)
    return y + low(noise(dur), 900) * env_exp(int(dur * SR), 0.01) * 0.5


def whoosh(dur, f0, f1, q=1.5, tau=None):
    """바람 휙: 대역이 f0 → f1 로 움직이는 잡음."""
    n = int(dur * SR)
    x = noise(dur)
    y = np.zeros(n)
    hop = 256
    for i in range(0, n, hop):
        fc = f0 * (f1 / f0) ** (i / n)
        lo, hi = fc / q, min(fc * q, SR * 0.45)
        seg = x[max(0, i - 2048):i + hop]
        y[i:i + hop] = band(seg, lo, hi)[-min(hop, n - i):]
    t = np.linspace(0, 1, n)
    e = np.sin(np.pi * np.minimum(t * 3, 1) / 2) * (1 - t) ** 1.5 if tau is None else env_exp(n, tau, 0.01)
    return y * e


def reverb(x, wet=0.18, length=0.9, tone=5000):
    n = int(length * SR)
    ir = low(noise(length), tone) * np.exp(-np.arange(n) / SR / (length / 5))
    ir[0] = 0
    w = fftconvolve(x, ir)
    w /= np.max(np.abs(w)) + 1e-9
    y = np.zeros(len(w))
    y[:len(x)] = x
    return y + w * wet * np.max(np.abs(x))


def soft_clip(x, drive=1.0):
    return np.tanh(x * drive) / np.tanh(drive)


def finish(x, peak_db, tail_db=-60):
    """앞뒤 무음을 자르고 끝을 짧게 페이드, 피크를 맞춘다."""
    x = x - np.mean(x)
    a = np.abs(x)
    thr = a.max() * 10 ** (tail_db / 20)
    idx = np.where(a > thr)[0]
    x = x[: idx[-1] + 1] if len(idx) else x
    f = min(len(x), int(0.01 * SR))
    x[-f:] *= np.linspace(1, 0, f)
    return x / (np.max(np.abs(x)) + 1e-9) * 10 ** (peak_db / 20)


# --- 소리 정의 --------------------------------------------------------------
# 이름은 sfx.gd 의 _sounds 키와 같다. 피크 dB 는 예전 합성음의 상대 크기를 따른다
# (UI 는 작게, 착지·파괴는 크게).

C5, E5, G5, C6, E6, G6, C7 = (midi(m) for m in (72, 76, 79, 84, 88, 91, 96))


def s_click():
    b = buf(0.12)
    put(b, 0, pop(1100, 0.05, 0.6), 0.8)
    put(b, 0, knock(1800, 0.06, 0.6), 0.5)
    return finish(b, -9)


def s_pause():
    b = buf(0.3)
    put(b, 0, marimba(G5, 0.3), 0.8)
    put(b, 0.07, marimba(C5, 0.3), 0.8)
    return finish(b, -9)


def s_error():
    b = buf(0.4)
    put(b, 0, knock(240, 0.18, 2.0), 1.0)
    put(b, 0, thump(200, 150, 0.15, 0.05), 0.5)
    put(b, 0.13, knock(200, 0.2, 2.0), 1.0)
    put(b, 0.13, thump(170, 120, 0.18, 0.05), 0.5)
    return finish(b, -6)


def s_gold():
    b = buf(0.9)
    put(b, 0, glock(midi(83), 0.8), 0.7)    # B5
    put(b, 0.06, glock(midi(88), 0.85), 1.0)  # E6
    put(b, 0, band(noise(0.04), 5000, 12000) * env_exp(int(0.04 * SR), 0.006), 0.15)
    return finish(reverb(b, 0.12, 0.6), -7)


def s_coin():
    b = buf(0.5)
    put(b, 0, glock(midi(91), 0.45), 1.0)   # G6
    put(b, 0.035, glock(midi(96), 0.45), 0.6)
    return finish(b, -10)


def s_buy():
    b = buf(1.2)
    for i, m in enumerate((83, 88, 93)):
        put(b, i * 0.07, glock(midi(m), 0.9), 0.9)
        put(b, i * 0.07, marimba(midi(m - 12), 0.4), 0.4)
    return finish(reverb(b, 0.15, 0.8), -6)


def s_combo():
    b = buf(0.45)
    put(b, 0, xylo(G5, 0.3), 0.8)
    put(b, 0.05, xylo(C6, 0.4), 1.0)
    put(b, 0.05, pop(900, 0.05), 0.2)
    return finish(b, -8)


def s_clear():
    b = buf(1.0)
    for i, f in enumerate((C5, E5, G5, C6)):
        put(b, i * 0.055, marimba(f, 0.5, 1.2), 0.9)
    put(b, 0.22, glock(C7, 0.7), 0.35)
    put(b, 0, whoosh(0.25, 800, 6000, 2.0), 0.12)
    return finish(reverb(b, 0.15, 0.7), -5)


def s_milestone():
    b = buf(1.4)
    put(b, 0, bell(E5, 1.2), 0.9)
    put(b, 0.09, bell(midi(83), 1.2), 0.8)   # B5
    put(b, 0.09, glock(midi(95), 1.0), 0.25)
    return finish(reverb(b, 0.2, 1.0), -7)


def s_record():
    b = buf(1.8)
    notes = (81, 85, 88, 93)  # A5 C#6 E6 A6
    for i, m in enumerate(notes):
        put(b, i * 0.09, glock(midi(m), 1.2), 0.85)
        put(b, i * 0.09, marimba(midi(m - 12), 0.4), 0.45)
    put(b, 0.36, bell(midi(93), 1.3), 0.4)
    for k in range(6):  # 반짝이
        put(b, 0.4 + k * 0.05, glock(midi(100 + (k % 3) * 2), 0.3), 0.12)
    return finish(reverb(b, 0.22, 1.1), -5)


def s_reveal():
    b = buf(1.4)
    for i, m in enumerate((84, 88, 91, 96)):
        put(b, i * 0.055, glock(midi(m), 1.0), 0.8)
    for k in range(8):
        put(b, 0.2 + k * 0.04, glock(midi(98 + (k * 5) % 7), 0.25), 0.1)
    return finish(reverb(b, 0.22, 1.0), -6)


def s_escape():
    b = buf(2.0)
    seq = [(72, 0), (76, 0.09), (79, 0.18), (84, 0.27), (88, 0.45)]
    for m, t in seq:
        put(b, t, marimba(midi(m), 0.6), 0.8)
        put(b, t, glock(midi(m + 12), 0.9), 0.35)
    put(b, 0.45, bell(midi(88), 1.4), 0.5)
    return finish(reverb(b, 0.25, 1.2), -5)


def s_fever():
    b = buf(1.6)
    put(b, 0, whoosh(0.35, 400, 7000, 1.8), 0.5)
    for i, m in enumerate((76, 80, 83)):
        put(b, 0.08 + i * 0.08, xylo(midi(m), 0.3), 0.8)
    put(b, 0.32, bell(midi(88), 1.2), 0.8)
    put(b, 0.32, glock(midi(93), 1.0), 0.5)
    for k in range(10):  # 쏟아지는 금화
        put(b, 0.35 + k * 0.045 + rng.uniform(0, 0.02), glock(midi(96 + (k * 7) % 9), 0.25),
            0.18 * (1 - k / 12))
    return finish(reverb(b, 0.2, 1.0), -4)


def s_death():
    b = buf(1.4)
    put(b, 0, sweep(midi(67), midi(55), 0.5, 0.25, shape="tri") * (1 + 0.15 * np.sin(np.arange(int(0.5 * SR)) / SR * 2 * np.pi * 7)), 0.6)
    put(b, 0.25, marimba(midi(62), 0.5), 0.6)
    put(b, 0.45, marimba(midi(58), 0.6), 0.6)
    put(b, 0.7, marimba(midi(55), 0.9), 0.8)
    put(b, 0.7, thump(120, 60, 0.4, 0.12), 0.4)
    return finish(reverb(b, 0.18, 0.9), -5)


# --- 몸·블록 ---

def s_jump():
    b = buf(0.22)
    put(b, 0, sweep(330, 760, 0.16, 0.08), 0.6)
    put(b, 0, pop(500, 0.05, 1.0), 0.3)
    put(b, 0, whoosh(0.12, 1500, 5000, 2.0), 0.08)
    return finish(b, -9)


def s_walljump():
    b = buf(0.22)
    put(b, 0, knock(900, 0.05, 0.6), 0.5)
    put(b, 0.01, sweep(500, 1100, 0.15, 0.07), 0.6)
    put(b, 0, whoosh(0.12, 2000, 7000, 2.0), 0.08)
    return finish(b, -9)


def s_puff():
    b = buf(0.25)
    put(b, 0, low(noise(0.2), 2500) * env_exp(int(0.2 * SR), 0.05, 0.02), 0.5)
    put(b, 0, sweep(240, 380, 0.15, 0.06), 0.35)
    return finish(b, -12)


def s_dash():
    b = buf(0.25)
    put(b, 0, whoosh(0.22, 3500, 700, 1.6), 1.0)
    put(b, 0, sweep(700, 250, 0.14, 0.05), 0.12)
    return finish(b, -7)


def s_land():
    b = buf(0.15)
    put(b, 0, thump(160, 70, 0.12, 0.03), 0.9)
    put(b, 0, knock(500, 0.06, 0.5), 0.25)
    return finish(b, -6)


def s_lock():
    b = buf(0.14)
    put(b, 0, knock(620, 0.12, 1.0), 1.0)
    put(b, 0, thump(220, 140, 0.08, 0.02), 0.35)
    return finish(b, -6)


def s_rotate():
    b = buf(0.08)
    put(b, 0, knock(2200, 0.05, 0.4), 0.8)
    put(b, 0, whoosh(0.06, 3000, 8000, 2.0), 0.15)
    return finish(b, -12)


def s_harddrop():
    b = buf(0.2)
    put(b, 0, whoosh(0.18, 6000, 600, 1.5), 1.0)
    put(b, 0, sweep(1100, 300, 0.15, 0.06), 0.1)
    return finish(b, -8)


def s_impact():
    b = buf(0.35)
    put(b, 0, thump(130, 40, 0.3, 0.09), 1.0)
    put(b, 0, knock(420, 0.12, 1.4), 0.55)
    put(b, 0, knock(950, 0.08, 0.8), 0.25)
    return finish(soft_clip(b, 1.6), -2)


def s_shove():
    b = buf(0.2)
    put(b, 0, thump(190, 90, 0.16, 0.05), 0.9)
    put(b, 0, knock(520, 0.08, 1.0), 0.45)
    put(b, 0, whoosh(0.1, 2500, 800, 1.6), 0.15)
    return finish(b, -4)


def s_crack():
    b = buf(0.12)
    for k in range(4):
        put(b, k * 0.012 + rng.uniform(0, 0.004), band(noise(0.02), 2500, 9000) * env_exp(int(0.02 * SR), 0.003), 0.8 - k * 0.15)
    put(b, 0, knock(1300, 0.05, 0.5), 0.4)
    return finish(b, -6)


def s_break():
    b = buf(0.45)
    put(b, 0, knock(480, 0.12, 1.2), 0.8)
    put(b, 0, thump(160, 70, 0.15, 0.04), 0.5)
    for k in range(9):  # 튀어 흩어지는 조각
        t = 0.02 + k * 0.03 + rng.uniform(0, 0.02)
        put(b, t, knock(rng.uniform(1400, 3200), 0.04, 0.3), 0.35 * (1 - k / 11))
    put(b, 0, band(noise(0.15), 1500, 8000) * env_exp(int(0.15 * SR), 0.03), 0.3)
    return finish(b, -3)


def s_bomb():
    """무한 폭탄이 터진다 (2026-12-08): 낮은 쿵 + 터지는 바람 + 흩어지는 블록 조각."""
    b = buf(0.9)
    put(b, 0, thump(110, 32, 0.6, 0.18), 1.0)
    put(b, 0, low(noise(0.7), 1800) * env_exp(int(0.7 * SR), 0.16), 0.9)
    put(b, 0, band(noise(0.12), 2000, 9000) * env_exp(int(0.12 * SR), 0.02), 0.5)
    for k in range(8):
        t = 0.05 + k * 0.04 + rng.uniform(0, 0.02)
        put(b, t, knock(rng.uniform(900, 2600), 0.05, 0.4), 0.3 * (1 - k / 10))
    return finish(reverb(soft_clip(b, 1.8), 0.15, 0.6), -1)


def s_fuse():
    """폭탄 심지 째깍 (남은 1초마다)."""
    b = buf(0.12)
    put(b, 0, knock(1500, 0.06, 0.6), 0.8)
    put(b, 0, band(noise(0.05), 3000, 9000) * env_exp(int(0.05 * SR), 0.01), 0.3)
    return finish(b, -9)


def s_shutter():
    b = buf(0.75)
    n = 9
    for k in range(n):  # 칸칸이 내려오는 셔터 날
        put(b, k * 0.048, knock(700 - k * 25, 0.05, 0.6), 0.35)
    put(b, 0, whoosh(0.45, 2500, 500, 1.5), 0.25)
    put(b, 0.44, thump(150, 55, 0.3, 0.08), 1.0)
    put(b, 0.44, knock(330, 0.15, 1.5), 0.6)
    return finish(b, -3)


def s_crank():
    b = buf(0.3)
    for k in range(4):
        put(b, k * 0.035, knock(900 + k * 120, 0.03, 0.4), 0.6)
    put(b, 0.15, knock(380, 0.12, 1.2), 1.0)
    put(b, 0.15, thump(180, 90, 0.1, 0.03), 0.4)
    return finish(b, -5)


def s_capsule():
    b = buf(0.35)
    put(b, 0, pop(700, 0.1, 0.45), 1.0)
    put(b, 0.03, glock(midi(96), 0.3), 0.25)
    put(b, 0.05, glock(midi(100), 0.3), 0.15)
    return finish(reverb(b, 0.1, 0.4), -5)


SOUNDS = {k[2:]: v for k, v in globals().items() if k.startswith("s_")}


def main():
    args = sys.argv[1:]
    wav_dir = None
    if "--wav" in args:
        i = args.index("--wav")
        wav_dir = args[i + 1]
        del args[i:i + 2]
        os.makedirs(wav_dir, exist_ok=True)
    names = args or sorted(SOUNDS)
    os.makedirs(OUT, exist_ok=True)
    with tempfile.TemporaryDirectory() as td:
        for name in names:
            x = SOUNDS[name]()
            wav = os.path.join(wav_dir or td, name + ".wav")
            sf.write(wav, x.astype(np.float32), SR, subtype="PCM_16")
            dst = os.path.join(OUT, name + ".ogg")
            subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", wav,
                            "-c:a", "libvorbis", "-q:a", "5", dst], check=True)
            print(f"{name:10s} {len(x) / SR:.2f}s")


if __name__ == "__main__":
    main()
