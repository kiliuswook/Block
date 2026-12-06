"""생성한 배경음악(mp3)을 끊김 없이 도는 OGG 루프로 만든다.

    python tools/make_bgm_loop.py <입력.mp3> <출력.ogg> [--min 60] [--quality 4]

1. 박자를 찾고(librosa beat_track), 앞 인트로·끝 페이드를 피해 루프 시작 S·끝 E 후보를
   4마디(16박) 배수 간격으로 고른다.
2. S 뒤 두 박과 E 뒤 두 박의 멜 스펙트럼이 가장 닮은 쌍을 고른다(이어 붙였을 때 티가 덜 나는 자리).
3. 출력 = 원본[S:E], 맨 앞 한 박은 원본[E:E+한 박](페이드 아웃)과 원본[S:S+한 박](페이드 인)을
   같은 파워로 겹친다. 그래서 끝 → 처음으로 넘어가는 순간이 원본의 E 지점 그대로 이어진다.
4. ffmpeg 로 OGG Vorbis(44.1kHz 스테레오)로 저장한다. 게임은 loop=true 로 처음부터 다시 돈다.
"""
import argparse
import subprocess
import sys
import tempfile
import os

import numpy as np
import librosa
import soundfile as sf


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("src")
    ap.add_argument("dst")
    ap.add_argument("--min", type=float, default=60.0, help="루프 최소 길이(초)")
    ap.add_argument("--quality", type=int, default=4, help="ogg vorbis -q")
    a = ap.parse_args()

    y, sr = librosa.load(a.src, sr=44100, mono=False)
    if y.ndim == 1:
        y = np.stack([y, y])
    mono = librosa.to_mono(y)
    n = mono.shape[0]

    tempo, beats = librosa.beat.beat_track(y=mono, sr=sr, hop_length=512)
    bt_raw = librosa.frames_to_samples(beats, hop_length=512).astype(float)
    # 생성 음악은 박자가 고르다: 박 위치에 직선을 맞춰 정확한 박 길이·격자를 얻는다
    # (beat_track 이 박을 빼먹거나 더 찍어도 마디가 어긋나지 않게)
    med = np.median(np.diff(bt_raw))
    idx = np.round((bt_raw - bt_raw[0]) / med)
    period, origin = np.polyfit(idx, bt_raw, 1)
    bt = np.array([int(round(origin + k * period)) for k in range(int((n - origin) / period))])
    beat_len = int(round(period))

    # 소리가 충분히 큰 구간만(앞 인트로의 작은 소리·끝 페이드 제외)
    rms = librosa.feature.rms(y=mono, hop_length=512)[0]
    loud = rms > rms.max() * 0.25
    first_loud = librosa.frames_to_samples(np.argmax(loud), hop_length=512)
    last_loud = librosa.frames_to_samples(len(loud) - 1 - np.argmax(loud[::-1]), hop_length=512)

    mel = librosa.power_to_db(librosa.feature.melspectrogram(y=mono, sr=sr, hop_length=512, n_mels=64))

    def window(s: int) -> np.ndarray:
        f0 = s // 512
        f1 = f0 + (2 * beat_len) // 512
        return mel[:, f0:f1]

    best = None
    for i, s in enumerate(bt):
        if s < first_loud or s > n * 0.4:
            continue
        for j in range(i + 16, len(bt), 16):
            e = int(round(s + (j - i) * period))
            if e + 2 * beat_len > last_loud:
                break
            if (e - s) / sr < a.min:
                continue
            ws, we = window(s), window(e)
            m = min(ws.shape[1], we.shape[1])
            d = float(np.mean(np.abs(ws[:, :m] - we[:, :m])))
            # 길수록 조금 낫다(반복이 덜 들린다)
            score = d - 0.002 * (e - s) / sr
            if best is None or score < best[0]:
                best = (score, s, e, d)
    if best is None:
        sys.exit("루프 자리를 찾지 못했다")
    _, s, e, d = best
    # 박 격자가 몇 ms 어긋나도 타악기가 두 번 들린다: E 를 ±0.1박 안에서 온셋 곡선이
    # S 뒤 네 박과 가장 잘 겹치는 자리로 맞춘다
    hop = 64
    onset = librosa.onset.onset_strength(y=mono, sr=sr, hop_length=hop)
    span = (4 * beat_len) // hop
    a0 = onset[s // hop: s // hop + span]
    reach = int(0.1 * beat_len) // hop
    best_off, best_c = 0, -1e9
    for off in range(-reach, reach + 1):
        f = e // hop + off
        b0 = onset[f: f + span]
        if len(b0) < len(a0):
            continue
        c = float(np.dot(a0 - a0.mean(), b0 - b0.mean()))
        if c > best_c:
            best_off, best_c = off, c
    e += best_off * hop
    x = beat_len
    out = y[:, s:e].copy()
    t = np.linspace(0, np.pi / 2, x)
    fin, fout = np.sin(t), np.cos(t)
    out[:, :x] = y[:, s:s + x] * fin + y[:, e:e + x] * fout
    # 곡마다 크기를 맞춘다: 평균 -16 dBFS 쪽으로, 피크는 -0.5 dBFS 를 넘지 않게
    peak = np.max(np.abs(out))
    rms = np.sqrt(np.mean(out ** 2))
    out *= min(10 ** (-16 / 20) / rms, 0.95 / peak)

    print(f"{os.path.basename(a.src)}: tempo {float(np.atleast_1d(tempo)[0]):.1f}  "
          f"loop {s / sr:.2f}s ~ {e / sr:.2f}s ({(e - s) / sr:.1f}s, {(e - s) / period:.2f} beats)  "
          f"mel diff {d:.2f} dB, fine {best_off * hop / sr * 1000:+.0f} ms")
    with tempfile.TemporaryDirectory() as td:
        wav = os.path.join(td, "loop.wav")
        sf.write(wav, out.T, sr, subtype="PCM_16")
        subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", wav,
                        "-c:a", "libvorbis", "-q:a", str(a.quality), a.dst], check=True)


if __name__ == "__main__":
    main()
