extends Node
## Replay storage: the local best-run replay per mode, plus the encoding used
## to ship replays inside leaderboard entries (var_to_bytes → gzip → base64).
## A replay is a Dictionary — see EscapeBoard.rec_export() (v2) · docs/systems/replay.md.
## 모바일은 리플레이를 실제 인게임 씬(main)에서 튼다: `open_in_game()` → main.gd 가 `take_pending()`.

const DIR := "user://"
const BmTest := preload("res://platform/bm_test.gd")


func _path(mode_key: String) -> String:
	return DIR + ("bmtest_" if BmTest.on() else "") + "replay_%s.dat" % mode_key


func save_replay(mode_key: String, data: Dictionary) -> void:
	if data.is_empty():
		return
	var f := FileAccess.open(_path(mode_key), FileAccess.WRITE)
	if f:
		f.store_var(data)


func has_replay(mode_key: String) -> bool:
	return FileAccess.file_exists(_path(mode_key))


## Deletes every saved best-run replay (시즌 · 주간). Used by 설정 > 게임 초기화.
func clear_all() -> void:
	for m: String in Ranks.MODES:
		for key: String in [m, WEEKLY_PREFIX + m]:
			if has_replay(key):
				DirAccess.remove_absolute(_path(key))


# --- 주간 최고 판 (주간 랭킹 ▶) ------------------------------------------------
# 이번 주 최고 판을 시즌 최고 판과 따로 `replay_wk_<mode>.dat` 에 둔다. 주차(`week_id`)를
# 함께 적어 두고, 주가 바뀌면 지난 주 판은 없는 것으로 본다 (주간 기록이 0 으로 돌아가는 것과 같다).
const WEEKLY_PREFIX := "wk_"


func save_weekly(mode_key: String, data: Dictionary) -> void:
	if data.is_empty():
		return
	var d := data.duplicate()
	d["week_id"] = Ranks.week_id()
	save_replay(WEEKLY_PREFIX + mode_key, d)


func load_weekly(mode_key: String) -> Dictionary:
	var d := load_replay(WEEKLY_PREFIX + mode_key)
	if d.is_empty() or int(d.get("week_id", -999)) != Ranks.week_id():
		return {}
	return d


func has_weekly(mode_key: String) -> bool:
	return not load_weekly(mode_key).is_empty()


## 보드 한 칸에 맞는 내 판 — 주간이면 이번 주 최고 판, 아니면 시즌(누적) 최고 판.
func load_for(mode_key: String, weekly: bool) -> Dictionary:
	return load_weekly(mode_key) if weekly else load_replay(mode_key)


func load_replay(mode_key: String) -> Dictionary:
	if not has_replay(mode_key):
		return {}
	var f := FileAccess.open(_path(mode_key), FileAccess.READ)
	if f == null:
		return {}
	var data: Variant = f.get_var()
	return data if data is Dictionary else {}


## 스팀 리더보드용 바이너리 형식 — UGC로 파일째 붙이므로 base64가 필요 없다.
## 저장된 리플레이가 없으면 빈 배열(첨부를 건너뛴다).
func pack(mode_key: String) -> PackedByteArray:
	var data := load_replay(mode_key)
	if data.is_empty():
		return PackedByteArray()
	return var_to_bytes(data).compress(FileAccess.COMPRESSION_GZIP)


func unpack(bytes: PackedByteArray) -> Dictionary:
	if bytes.is_empty():
		return {}
	var raw := bytes.decompress_dynamic(4 * 1024 * 1024, FileAccess.COMPRESSION_GZIP)
	if raw.is_empty():
		return {}
	var data: Variant = bytes_to_var(raw)
	return data if data is Dictionary else {}


## Compact wire format for leaderboard entries. "" when too big to attach.
## 상한을 넘으면 리플레이를 단계적으로 줄여 다시 담는다 (`slim()` — 긴 1위 판도 붙게).
func encode(data: Dictionary, max_b64 := 90000) -> String:
	if data.is_empty():
		return ""
	for lvl in SLIM_LEVELS + 1:
		var d := data if lvl == 0 else slim(data, lvl)
		if d.is_empty():
			break
		var b64 := Marshalls.raw_to_base64(var_to_bytes(d).compress(FileAccess.COMPRESSION_GZIP))
		if b64.length() <= max_b64:
			return b64
	return ""


## 줄이는 단계 (v2 기록만). 판·냥이·블록·계기판은 어느 단계에서도 그대로 남는다.
##   1: 먼지·냥이 떨림·블록 꼬리 자국을 뺀다
##   2: 흔들림·이동 잔상(kv)과 자잘한 소리를 뺀다 (블록 놓기·부수기·줄·사망 같은 큰 소리는 남긴다)
##   3: 2 + 상태 줄을 두 줄에 하나 (0.2초 간격 — 재생기가 사이를 메운다)
##   4: 2 + 네 줄에 하나 (0.4초)
##   5: 4 + 소리·반짝임까지 뺀다 (판·냥이·계기판·배너만)
const SLIM_LEVELS := 5
const SLIM_FX_1 := ["du", "ck"]
const SLIM_AR_1 := ["trails"]
const SLIM_FX_2 := ["du", "ck", "sh", "kv"]
const SLIM_KEEP_SOUNDS := ["lock", "impact", "harddrop", "break", "crack", "clear", "combo",
		"death", "milestone", "record", "shutter", "gold", "coin", "fever"]


static func slim(data: Dictionary, lvl: int) -> Dictionary:
	if int(data.get("v", 1)) < 2:
		return {}
	var d := normalize(data.duplicate(true))  # 원본(저장본)은 건드리지 않는다
	var fx: Array = []
	for e: Array in d.get("fx", []):
		var kind := str(e[1])
		if lvl == 1:
			if kind in SLIM_FX_1 or (kind == "ar" and str(e[2]) in SLIM_AR_1):
				continue
		elif lvl >= 5:
			if not kind in ["bus", "bn", "fp", "bm"]:  # bm = 무한 폭탄 상태 (판의 일부)
				continue
		elif kind in SLIM_FX_2 or (kind == "ar" and str(e[2]) in SLIM_AR_1) 				or (kind == "sf" and not str(e[2]) in SLIM_KEEP_SOUNDS):
			continue
		fx.append(e)
	d["fx"] = fx
	if lvl >= 3:
		_thin(d, 2 if lvl == 3 else 4)
	var stride := int(d.get("stride", EscapeBoard.REC_STRIDE))
	d["frames"] = pack_frames(d["frames"], stride)
	d["cm"] = true
	return d


## 상태 줄을 k 줄에 하나만 남긴다 (마지막 줄 — 쓰러진 모습 — 은 늘 남긴다). 격자 바뀜·연출은
## 다음에 남은 줄로 옮겨 순서를 지킨다.
static func _thin(d: Dictionary, k: int) -> void:
	var S := int(d.get("stride", EscapeBoard.REC_STRIDE))
	var rows: PackedInt32Array = d["frames"]
	var n := rows.size() / S
	if n < 3:
		return
	var keep: Array[int] = []
	for i in n:
		if i % k == 0 or i == n - 1:
			keep.append(i)
	var nn := keep.size()
	var out := PackedInt32Array()
	out.resize(nn * S)
	var ln: PackedByteArray = d.get("ln", PackedByteArray())
	var lo: PackedInt32Array = d.get("lo", PackedInt32Array())
	var at := PackedInt32Array()  # 줄마다 lo 가 시작하는 자리
	at.resize(n + 1)
	var acc := 0
	for i in n:
		at[i] = acc
		acc += (int(ln[i]) if i < ln.size() else 0) * 7
	at[n] = acc
	var ln2 := PackedByteArray()
	var lo2 := PackedInt32Array()
	for j in nn:
		var i := keep[j]
		for c in S:
			out[j * S + c] = rows[i * S + c]
		ln2.append(int(ln[i]) if i < ln.size() else 0)
		lo2.append_array(lo.slice(at[i], at[i + 1]))
	var remap := func(f: int) -> int: return mini(ceili(float(f) / k), nn - 1)
	for e: Dictionary in d.get("events", []):
		e["f"] = remap.call(int(e["f"]))
	for e: Array in d.get("fx", []):
		e[0] = remap.call(int(e[0]))
	d["frames"] = out
	d["ln"] = ln2
	d["lo"] = lo2
	d["step"] = float(d.get("step", EscapeBoard.REC_STEP)) * k


func decode(b64: String) -> Dictionary:
	if b64 == "":
		return {}
	var packed := Marshalls.base64_to_raw(b64)
	if packed.is_empty():
		return {}
	var raw := packed.decompress_dynamic(4 * 1024 * 1024, FileAccess.COMPRESSION_GZIP)
	if raw.is_empty():
		return {}
	var data: Variant = bytes_to_var(raw)
	return data if data is Dictionary else {}


# --- v2 기록 형식 -------------------------------------------------------------

## 열마다 앞 줄과의 차이로 바꿔 열 순서로 늘어놓는다 — 대부분 0 이라 gzip 이 잘 줄인다.
static func pack_frames(rows: PackedInt32Array, stride: int) -> PackedInt32Array:
	var n := rows.size() / stride
	var out := PackedInt32Array()
	out.resize(n * stride)
	for c in stride:
		var prev := 0
		for i in n:
			var v := rows[i * stride + c]
			out[c * n + i] = v - prev
			prev = v
	return out


static func unpack_frames(cols: PackedInt32Array, stride: int) -> PackedInt32Array:
	var n := cols.size() / stride
	var out := PackedInt32Array()
	out.resize(n * stride)
	for c in stride:
		var acc := 0
		for i in n:
			acc += cols[c * n + i]
			out[i * stride + c] = acc
	return out


## 재생용으로 펼친 v2 기록. v1(예전 8칸 기록)도 v2 모양으로 옮긴다 — 없는 값은 기본값.
static func normalize(data: Dictionary) -> Dictionary:
	if data.is_empty() or not data.has("frames"):
		return {}
	if int(data.get("v", 1)) >= 2:
		var d := data.duplicate()
		var stride := int(d.get("stride", EscapeBoard.REC_STRIDE))
		if bool(d.get("cm", false)):
			d["frames"] = unpack_frames(d["frames"], stride)
			d["cm"] = false
		return d
	return _from_v1(data)


static func _from_v1(data: Dictionary) -> Dictionary:
	const RC := EscapeBoard.Rc
	var S := EscapeBoard.REC_STRIDE
	var old: PackedInt32Array = data.get("frames", PackedInt32Array())
	var n := old.size() / 8
	var endless := int(data.get("mode", 0)) == EscapeBoard.Mode.ENDLESS
	var rows := int(data.get("rows", 20))
	var f := PackedInt32Array()
	f.resize(n * S)
	var fx: Array = []
	var best := 0
	var score := -1
	for i in n:
		var o := i * S
		var v := i * 8
		f[o + RC.PX] = old[v]
		f[o + RC.PY] = old[v + 1]
		f[o + RC.CF] = EscapeBoard.RCF_FLOOR | EscapeBoard.RCF_VISIBLE 				| (EscapeBoard.RCF_ALIVE if i < n - 1 else 0)
		f[o + RC.PT] = old[v + 2]
		f[o + RC.PR] = old[v + 3]
		f[o + RC.PPX] = old[v + 4]
		f[o + RC.PPY] = old[v + 5]
		f[o + RC.PS] = old[v + 6]
		f[o + RC.PO] = -1
		f[o + RC.NEXT] = -1
		f[o + RC.LEVEL] = int(data.get("level", 1))
		if endless:
			f[o + RC.LAVA] = old[v + 7]
			var h := maxi(int(round((rows * 64.0 - (old[v + 1] + 25.0)) / 64.0)), 0)
			if h > best:
				best = h
				fx.append([i, "bus", "height_changed", [best]])
			f[o + RC.BEST] = best
		else:
			f[o + RC.SCORE] = old[v + 7]
			if old[v + 7] != score:
				score = old[v + 7]
				fx.append([i, "bus", "score_changed", [score]])
	var events: Array = []
	for e: Dictionary in data.get("events", []):
		var a: PackedInt32Array = (e.get("a", PackedInt32Array()) as PackedInt32Array).duplicate()
		for k in range(2, a.size(), 3):
			if a[k] < 0:
				a[k] = 7  # 예전 기록의 방해 줄(-1)
		events.append({"f": e.get("f", 0), "a": a, "d": e.get("d", PackedInt32Array())})
	return {"v": 2, "mode": data.get("mode", 0), "cat": data.get("cat", "cream"),
			"rows": rows, "level": data.get("level", 1), "step": 0.1, "stride": S,
			"frames": f, "events": events, "fx": fx, "ln": PackedByteArray(),
			"lo": PackedInt32Array()}


## 예전 간이 재생기(replay_viewer.gd — PC 타이틀이 아직 쓴다)가 읽는 8칸 모양.
static func legacy(data: Dictionary) -> Dictionary:
	if int(data.get("v", 1)) < 2:
		return data
	var d := normalize(data)
	if d.is_empty():
		return {}
	const RC := EscapeBoard.Rc
	var S := int(d.get("stride", EscapeBoard.REC_STRIDE))
	var f: PackedInt32Array = d["frames"]
	var n := f.size() / S
	var endless := int(d.get("mode", 0)) == EscapeBoard.Mode.ENDLESS
	var out := PackedInt32Array()
	for i in n:
		var o := i * S
		var pt := f[o + RC.PT]
		out.append_array(PackedInt32Array([f[o + RC.PX], f[o + RC.PY], pt if pt < 7 else -1,
				f[o + RC.PR], f[o + RC.PPX], f[o + RC.PPY], f[o + RC.PS],
				f[o + RC.LAVA] if endless else f[o + RC.SCORE]]))
	var events: Array = []
	for e: Dictionary in d.get("events", []):
		var a: PackedInt32Array = (e.get("a", PackedInt32Array()) as PackedInt32Array).duplicate()
		for k in range(2, a.size(), 3):
			a[k] = mini(a[k] & 15, 6)
		events.append({"f": e.get("f", 0), "a": a, "d": e.get("d", PackedInt32Array())})
	return {"v": 1, "mode": d.get("mode", 0), "cat": d.get("cat", "cream"),
			"rows": d.get("rows", 20), "level": d.get("level", 1), "frames": out, "events": events}


# --- 인게임 씬에서 틀기 (모바일) ------------------------------------------------

var _pending := {}
var _pending_head := ""
var _pending_mode := -1  # 리플레이를 열기 전 GameState.mode — 나갈 때 되돌린다


## 리플레이를 실제 인게임 씬으로 튼다: 기록을 맡겨 두고 판 씬을 연다 (main.gd 가 받아 간다).
func open_in_game(tree: SceneTree, data: Dictionary, header: String, scene: String) -> bool:
	var d := normalize(data)
	if d.is_empty() or (d["frames"] as PackedInt32Array).is_empty():
		return false
	_pending = d
	_pending_head = header
	_pending_mode = GameState.mode
	GameState.mode = int(d.get("mode", GameState.MODE_CLASSIC))
	tree.change_scene_to_file(scene)
	return true


func has_pending() -> bool:
	return not _pending.is_empty()


## main.gd 가 한 번 받아 간다: {"data", "header"}.
func take_pending() -> Dictionary:
	if _pending.is_empty():
		return {}
	var p := {"data": _pending, "header": _pending_head}
	_pending = {}
	return p


## 리플레이 씬을 닫는다 — 모드를 되돌리고 타이틀로.
func close_game(tree: SceneTree) -> void:
	Sfx.live_mute = false
	if _pending_mode >= 0:
		GameState.mode = _pending_mode
		_pending_mode = -1
	tree.change_scene_to_file("res://core/scenes/boot.tscn")
