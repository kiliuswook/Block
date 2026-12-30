extends SubViewportContainer
## 장비 사용 장면 (class_name 없음 — preload/new 로 쓴다). 2026-12-20 원더 "영상이 아닌 코드로 렌더링" — B안.
## 영상 대신 리플레이 기록(Weapons.clip_data, tests/weapon_clips.gd 가 만든다)을 작은 판(board.tscn)에서
## `puppet` 으로 다시 튼다 — 판·냥이·블록·장비 연출이 게임 그리기 코드 그대로 그려진다. 끝나면 처음부터 되풀이.
## 화면은 녹화 때 영상이 잡던 것과 같다: 냥이 둘레(또는 스프링·장풍은 출발 자리)를 4:3 으로 잘라 본다 (기록의 "view").
## 소리·계기판 신호는 내지 않는다(replay_driver.quiet). 냥이는 지금 대표 캐릭터로 그린다.
## 문서: docs/systems/weapons.md 9.2절

const BOARD_SCENE := preload("res://core/scenes/board.tscn")
const REPLAY_DRIVER := preload("res://core/scripts/replay_driver.gd")
const UiKit := preload("res://core/scripts/ui_kit.gd")
const Weapons := preload("res://core/scripts/weapons.gd")
## 되풀이 사이에 끝 모습을 잠깐 둔다 (초)
const LOOP_HOLD := 0.35
## 장면을 다시 그리는 횟수 / 초 — 작은 칸이라 30 이면 충분하고, 판 그리기 부담이 절반이 된다
const STEP_HZ := 30.0

var _vp: SubViewport
var _back: Node2D
var _board: EscapeBoard
var _driver: Node
var _key := ""
var _view := {}
var _acc := 0.0


func _init() -> void:
	stretch = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_vp = SubViewport.new()
	_vp.transparent_bg = false
	_vp.handle_input_locally = false
	_vp.gui_disable_input = true
	_vp.render_target_update_mode = SubViewport.UPDATE_ONCE  # 장면이 한 걸음 나갈 때만 다시 그린다 (_process)
	add_child(_vp)
	_back = Node2D.new()
	_back.draw.connect(func() -> void: UiKit.paint_backdrop(_back, Vector2(_vp.size)))
	_vp.add_child(_back)


## id 장비의 lv 단계 장면을 튼다. 같은 장면이면 그대로 둔다. 기록이 없으면 false (부르는 쪽이 그림으로 대신한다).
func play(id: String, lv: int) -> bool:
	var key := "%s_%d" % [id, lv]
	if key == _key and _board != null:
		return true
	_stop()
	var data := Weapons.clip_data(id, lv)
	if data.is_empty():
		_key = ""
		return false
	_key = key
	data = data.duplicate()
	var cat := GameState.selected_cat
	if GameState.has_cat(cat):
		data["cat"] = cat
	_view = data.get("view", {})
	_board = BOARD_SCENE.instantiate()
	_vp.add_child(_board)
	var br: Dictionary = data.get("board", {})
	for k: String in br:
		_board.set(k, br[k])
	var rules: Dictionary = data.get("rules", {})
	_board.weapons = false  # 기록된 그림(wfx)만 다시 튼다 — 스킬은 쓰지 않는다
	_board.held_weapon = str(rules.get("weapon", id))
	_board.weapon_lv = int(rules.get("weapon_lv", lv))
	_board.start_replay(data)
	# Use the same portrait pose and feet anchor as the mobile match.
	_board.player.visual_width = EscapeBoard.CELL * Player.SqueezeMotion.WIDTH_CELLS
	_driver = REPLAY_DRIVER.new()
	_driver.quiet = true
	_driver.end_hold = LOOP_HOLD
	add_child(_driver)
	_driver.set_process(false)  # STEP_HZ 로 이 노드가 직접 돌린다 (_process) — 트리에 넣은 뒤에 꺼야 한다
	_driver.setup(_board, data)
	_driver.finished.connect(_driver.restart)
	_back.queue_redraw()
	_frame()
	_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	return true


func _stop() -> void:
	if _driver != null:
		_driver.queue_free()
		_driver = null
	if _board != null:
		_board.queue_free()
		_board = null


func stop() -> void:
	_stop()
	_key = ""


func _process(delta: float) -> void:
	if _board == null or not is_visible_in_tree():
		return
	_acc += delta
	if _acc < 1.0 / STEP_HZ:
		return
	_driver._process(minf(_acc, 0.1))
	_acc = 0.0
	_frame()
	_vp.render_target_update_mode = SubViewport.UPDATE_ONCE


## 녹화 때 영상이 자르던 자리 그대로: 냥이(또는 고정 자리)를 칸의 아래 65% 에 두고, 화면 밖으로는 넘기지 않는다.
func _frame() -> void:
	var vs := Vector2(_vp.size)
	if vs.x <= 0.0 or _board.player == null:
		return
	var w := float(_view.get("w", 520.0))
	var crop := Vector2(w, w * vs.y / vs.x)
	var at: Vector2 = _view["anchor"] if _view.get("anchor") is Vector2 else _board.player.position
	var o := at - Vector2(crop.x * 0.5, crop.y * 0.65)
	if _view.get("bounds") is Rect2:
		var bd: Rect2 = _view["bounds"]
		o = o.clamp(bd.position, bd.end - crop)
	var s := vs.x / crop.x
	_board.scale = Vector2(s, s)
	_board.base_pos = -o * s
	if _board.shake_amt <= 0.01:
		_board.position = _board.base_pos
