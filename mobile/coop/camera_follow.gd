extends Node
## Portrait solo and survival. Leave the original Camera2D tracking target intact.
const CELL := EscapeBoard.CELL
const UP_BAND := 1.625 * CELL
const DOWN_BAND := 0.375 * CELL
const MAX_UP_LAG := 157.0
const MAX_DOWN_LAG := 78.0
const FAST_DROP := 2.25 * CELL
const FAST_SPEED := 13.0 * CELL
const REJUMP_WINDOW := 0.24
const BRAKE_TIME := 0.05

@onready var game = get_parent()
@onready var board: EscapeBoard = game.board
var watched: Player
var anchor := 0.0
var center := 0.0
var apex := 0.0
var recent_drop := 0.0
var brake_left := 0.0
var brake_gap := 0.0

func _ready() -> void:
	# Read the smoothed center after the board, camera and online follower have advanced.
	process_priority = 10
	get_viewport().size_changed.connect(_reset)

func _reset() -> void:
	watched = null
	board.follow_y = 0.0

func _process(delta: float) -> void:
	var cam := board.cam
	if cam == null or not cam.enabled or game.replaying or game.board.rules_zoom <= 0.0 or not board.playing:
		if watched != null:
			_reset()
		return
	var cat: Player = game.board.view_cat()
	if cat == null or not cat.alive or game._count > 0.0:
		_reset()
		return
	var base := board.to_local(cam.get_screen_center_position()).y - cam.offset.y
	var target := cam.position.y
	if watched != cat:
		watched = cat
		recent_drop = 0.0
		brake_left = 0.0
		anchor = target
		center = base
		apex = cat.position.y
	if not board.is_paused:
		# A short hop can move within the band without dragging the previous foothold.
		if cat.on_floor:
			anchor = target
			apex = cat.position.y
		else:
			anchor = clampf(anchor, target - DOWN_BAND, target + UP_BAND)
			apex = minf(apex, cat.position.y)
		var speed := 11.0 if anchor > center else 8.0
		var goal := anchor
		# Blend up to 80% of the fast tracker only on a sustained, fast descent.
		var descending := not cat.on_floor and cat.position.y - apex > FAST_DROP
		if descending and target > center:
			var weight := 0.8 * smoothstep(FAST_SPEED, 17.0 * CELL, cat.velocity.y)
			var lead := clampf((cat.velocity.y - 180.0) * 0.045, 0.0, 28.0)
			goal = lerpf(anchor, target + lead, weight)
			speed = lerpf(speed, 13.5, weight)
		# Brake only the residual downward motion on a quick jump after a fast drop.
		if descending and cat.velocity.y > FAST_SPEED:
			recent_drop = REJUMP_WINDOW
		recent_drop = maxf(0.0, recent_drop - delta)
		if recent_drop > 0.0 and cat.velocity.y < -300.0 and anchor > center:
			brake_gap = anchor - center
			brake_left = 1.0
			recent_drop = 0.0
		if brake_left > 0.0:
			brake_left = maxf(0.0, brake_left - delta / BRAKE_TIME)
			anchor = minf(anchor, center + brake_gap * brake_left * brake_left)
			goal = anchor
		center = lerpf(center, goal, 1.0 - exp(-speed * delta))
		center = clampf(center, target - MAX_DOWN_LAG, target + MAX_UP_LAG)
	var shift := center - base
	board.follow_y = 0.0 if absf(shift) < 0.01 else shift
	if board.follow_y != 0.0:
		# Never write cam.offset here: doing so advances Camera2D smoothing twice.
		# The viewport transform is rebuilt by Camera2D each frame, before this node.
		var vp := get_viewport()
		var xf := vp.canvas_transform
		xf.origin.y = board.get_viewport_rect().size.y * 0.5 - (cam.get_screen_center_position().y + board.follow_y) * cam.zoom.y
		vp.canvas_transform = xf
