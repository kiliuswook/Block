extends RefCounted
## 순위 창 결과 잠시 보관 (2026-12-15 원더) — 순위 창을 닫았다 바로 다시 열면 서버를 다시 부르지 않고
## 받아 둔 결과를 그대로 보여 준다. 기기 메모리에만 두고(앱을 끄면 사라진다) 저장하지 않는다.
## 보관한 값은 `key` 가 같을 때만 쓴다 — 멀티는 내 트로피, 싱글은 내 최고 층수를 key 로 넣어
## 판을 하고 와서 내 값이 바뀌었으면 바로 새로 받는다. 실패한 결과({})는 보관하지 않는다.
## docs/systems/ranking.md 7절. class_name 없음 — preload.

const KEEP_MSEC := 60000  # 보관 시간 (1분)

static var _boards := {}  # 보드 이름 → {"at": msec, "key": Variant, "d": Dictionary}


## 보관 중이고 key 가 같으면 그 결과, 아니면 {}.
static func take(board: String, key: Variant) -> Dictionary:
	var c: Variant = _boards.get(board)
	if not (c is Dictionary):
		return {}
	if c.key != key or Time.get_ticks_msec() - int(c.at) > KEEP_MSEC:
		_boards.erase(board)
		return {}
	return (c.d as Dictionary).duplicate(true)


static func keep(board: String, key: Variant, d: Dictionary) -> void:
	if d.is_empty() or not d.has("rows"):
		return
	_boards[board] = {"at": Time.get_ticks_msec(), "key": key, "d": d.duplicate(true)}


static func clear() -> void:
	_boards.clear()
