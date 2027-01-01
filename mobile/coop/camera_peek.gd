extends Node
## Drag the board, not the HUD. Only the held pointer owns the drag.
const HOLD_MS := 250
const RETURN_TIME := 17.0 / 60.0
const LIMIT := 2.0 * EscapeBoard.CELL
const NONE := -1
const MOUSE := -2

@onready var game = get_parent()
@onready var board: EscapeBoard = game.board
var finger := NONE
var origin := Vector2.ZERO
var ready_at := 0
var target := 0.0
var return_from := 0.0
var return_elapsed := 0.0

func _ready() -> void:
	get_viewport().size_changed.connect(_reset)
	set_process(false)

func _available() -> bool:
	return board.playing and not board.is_paused and game._count <= 0.0 and not game._coop_done \
			and game._play_buttons() and game.board.me != null and game.board.me.alive \
			and not game.settings_panel.visible and board.cam != null and board.cam.enabled

func _inside(p: Vector2) -> bool:
	var vp := board.get_viewport_rect().size
	if p.y <= board.portrait_top or p.y >= vp.y - board.portrait_deck:
		return false
	if absf(p.x - vp.x * 0.5) >= EscapeBoard.COLS * EscapeBoard.CELL * board.cam.zoom.x * 0.5:
		return false
	# Custom controls can overlap the board.
	for control in game.get_node("TouchControls").get_children():
		if control is Control and control.is_visible_in_tree() and control.has_method("_hit") and control._hit(p):
			return false
	return true

func _release() -> void:
	return_from = board.peek_y if is_instance_valid(board) else 0.0
	return_elapsed = 0.0
	finger = NONE
	target = 0.0

func _reset() -> void:
	_release()
	if is_instance_valid(board):
		board.peek_y = 0.0
	set_process(false)

func _notification(what: int) -> void:
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_WM_WINDOW_FOCUS_OUT, NOTIFICATION_APPLICATION_PAUSED]:
		_reset()

func _input(event: InputEvent) -> void:
	var touch := event is InputEventScreenTouch or event is InputEventScreenDrag
	if not touch:
		if not (event is InputEventMouseButton or event is InputEventMouseMotion):
			return
		if event.device == InputEvent.DEVICE_ID_EMULATION:
			return
		if event is InputEventMouseButton and event.button_index != MOUSE_BUTTON_LEFT:
			return
	var id: int = event.index if touch else MOUSE
	if event is InputEventScreenTouch or event is InputEventMouseButton:
		if not event.pressed or event.canceled:
			if id == finger:
				_release()
		elif finger == NONE and _available() and _inside(event.position):
			finger = id
			origin = event.position
			ready_at = Time.get_ticks_msec() + HOLD_MS
			set_process(true)
		return
	if finger != id:
		return
	if not _available():
		_reset()
		return
	var zoom := maxf(board.cam.zoom.y, 0.05)
	if Time.get_ticks_msec() < ready_at:
		if origin.distance_to(event.position) > EscapeBoard.CELL * zoom / 3.0:
			_release()
		return
	target = clampf((origin.y - event.position.y) / zoom, -LIMIT, LIMIT)
	# Do not slide this finger into the movement pad while looking around.
	get_viewport().set_input_as_handled()

func _process(delta: float) -> void:
	if not _available():
		_reset()
		return
	var y: float
	if finger == NONE:
		# Ease the manual offset only, keeping automatic tracking live.
		return_elapsed += delta
		y = return_from * (1.0 - smoothstep(0.0, RETURN_TIME, return_elapsed))
	else:
		y = lerpf(board.peek_y, target, 1.0 - exp(-23.0 * delta))
	board.peek_y = target if absf(target - y) < 0.25 else y
	if finger == NONE and board.peek_y == 0.0:
		set_process(false)
