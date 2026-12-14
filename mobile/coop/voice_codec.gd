extends RefCounted
## 음성 채팅 코덱 (2026-12-14, docs/systems/voice_chat.md) — 외부 플러그인 없이 GDScript 로만.
##  - 마이크 소리를 16 kHz 모노로 줄이고(상자 평균 — 접힘 소리를 막는 가장 싼 저역 거르기),
##  - 40 ms(640 샘플)씩 IMA ADPCM 4비트로 눌러 보낸다. 한 묶음 = 머리 3바이트(첫 샘플 int16 · 단계 번호) + 320바이트.
##    묶음마다 처음부터 다시 시작해(상태를 넘기지 않는다) 하나를 잃어도 다음 묶음은 멀쩡하다.
##  - 64 kbps(묶음 머리 포함 64.6 kbps). 음질은 전화(8 kHz)보다 낫고 Opus(16~24 kbps)보다 3배쯤 무겁다.
## class_name 없음 — preload.

const RATE := 16000  # 보내는 표본율
const FRAME := 640  # 한 묶음 샘플 수 (40 ms)
const FRAME_SEC := float(FRAME) / RATE

const STEPS := [7, 8, 9, 10, 11, 12, 13, 14, 16, 17, 19, 21, 23, 25, 28, 31, 34, 37, 41, 45, 50, 55, 60, 66,
	73, 80, 88, 97, 107, 118, 130, 143, 157, 173, 190, 209, 230, 253, 279, 307, 337, 371, 408, 449, 494,
	544, 598, 658, 724, 796, 876, 963, 1060, 1166, 1282, 1411, 1552, 1707, 1878, 2066, 2272, 2499, 2749,
	3024, 3327, 3660, 4026, 4428, 4871, 5358, 5894, 6484, 7132, 7845, 8630, 9493, 10442, 11487, 12635,
	13899, 15289, 16818, 18500, 20350, 22385, 24623, 27086, 29794, 32767]
const INDEX_ADJ := [-1, -1, -1, -1, 2, 4, 6, 8]


## 소리 한 묶음(-1~1 실수) → ADPCM 바이트.
static func encode(pcm: PackedFloat32Array) -> PackedByteArray:
	var n := pcm.size()
	var out := PackedByteArray()
	out.resize(3 + (n + 1) / 2)
	var pred := clampi(int(pcm[0] * 32767.0), -32768, 32767) if n > 0 else 0
	var idx := _start_index(pcm)
	out.encode_s16(0, pred)
	out[2] = idx
	var byte := 0
	for i in n:
		var s := clampi(int(pcm[i] * 32767.0), -32768, 32767)
		var step: int = STEPS[idx]
		var diff := s - pred
		var code := 0
		if diff < 0:
			code = 8
			diff = -diff
		var dq := step >> 3
		if diff >= step:
			code |= 4
			diff -= step
			dq += step
		if diff >= step >> 1:
			code |= 2
			diff -= step >> 1
			dq += step >> 1
		if diff >= step >> 2:
			code |= 1
			dq += step >> 2
		pred = clampi(pred - dq if code & 8 else pred + dq, -32768, 32767)
		idx = clampi(idx + int(INDEX_ADJ[code & 7]), 0, 88)
		if i & 1 == 0:
			byte = code
		else:
			out[3 + (i >> 1)] = byte | (code << 4)
	if n & 1 == 1:
		out[3 + (n >> 1)] = byte
	return out


## 묶음마다 처음부터 시작하니 첫 단계 크기를 앞 샘플들의 기울기에 맞춘다(0 에서 시작하면 앞 몇 ms 가 뭉개진다).
static func _start_index(pcm: PackedFloat32Array) -> int:
	var m := mini(pcm.size(), 17)
	var d := 0.0
	for i in range(1, m):
		d += absf(pcm[i] - pcm[i - 1])
	var want := d / maxf(m - 1, 1) * 32767.0
	var idx := 0
	while idx < 88 and STEPS[idx] < want:
		idx += 1
	return idx


## ADPCM 바이트 → 소리 한 묶음. 망가진 묶음이면 빈 배열.
static func decode(data: PackedByteArray) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	if data.size() < 4:
		return out
	var pred := data.decode_s16(0)
	var idx := clampi(data[2], 0, 88)
	var n := (data.size() - 3) * 2
	out.resize(n)
	for i in n:
		var b: int = data[3 + (i >> 1)]
		var code := (b & 15) if i & 1 == 0 else (b >> 4)
		var step: int = STEPS[idx]
		var dq := step >> 3
		if code & 4:
			dq += step
		if code & 2:
			dq += step >> 1
		if code & 1:
			dq += step >> 2
		pred = clampi(pred - dq if code & 8 else pred + dq, -32768, 32767)
		idx = clampi(idx + int(INDEX_ADJ[code & 7]), 0, 88)
		out[i] = pred / 32768.0
	return out


## 마이크 표본율 → 16 kHz 줄이기 (상자 평균). 묶음 사이에 남은 몫을 들고 있다.
class Down:
	var step := 1.0  # 입력 샘플 몇 개가 출력 하나인가
	var _pos := 0.0
	var _acc := 0.0
	var _n := 0

	func _init(src_rate: float) -> void:
		step = maxf(src_rate / float(RATE), 1.0)

	## 스테레오 프레임(마이크) → 16 kHz 모노
	func feed(frames: PackedVector2Array) -> PackedFloat32Array:
		var out := PackedFloat32Array()
		for f in frames:
			_acc += (f.x + f.y) * 0.5
			_n += 1
			_pos += 1.0
			if _pos >= step:
				_pos -= step
				out.append(_acc / _n)
				_acc = 0.0
				_n = 0
		return out


## 소리 세기 (제곱 평균 제곱근)
static func rms(pcm: PackedFloat32Array) -> float:
	if pcm.is_empty():
		return 0.0
	var s := 0.0
	for v in pcm:
		s += v * v
	return sqrt(s / pcm.size())
