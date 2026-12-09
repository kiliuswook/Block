extends Control
## 협동 판 위에 뜨는 것 — docs/systems/coop.md 3절.
##  - 팀 줄: 덱 바로 위에 자리 넷(얼굴 · 이름 · 살아 있음 / 부활까지 n초). 누르면 내가 쓰러졌을 때 그 동료를 본다.
##  - 시작 전 3·2·1 (우물 가운데 큰 숫자).
##  - 내가 쓰러졌을 때: 가운데 "부활까지 n" + "동료를 보는 중".
## 그림은 _draw() 하나. 자리(strip)는 coop_main 이 정한다.

const UiKit := preload("res://core/scripts/ui_kit.gd")
const CoopRules := preload("res://mobile/coop/coop_rules.gd")

signal seat_pressed(seat: int)

var board: Node  # coop_board
var strip := Rect2()  # 팀 줄 자리 (화면 좌표)
var center := Vector2()  # 우물 가운데 (화면 좌표) — 3·2·1 · 부활 카운트
var count := 0.0  # 남은 3·2·1 (0 = 끝)


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)


func _process(_delta: float) -> void:
	queue_redraw()


## 팀 줄의 i 번째 칸 (화면 좌표).
func slot_rect(i: int, n: int) -> Rect2:
	var gap := 12.0
	var w := (strip.size.x - gap * float(n - 1)) / float(n)
	return Rect2(strip.position + Vector2((w + gap) * float(i), 0.0), Vector2(w, strip.size.y))


func _gui_input(_e: InputEvent) -> void:
	pass


## 팀 줄 칸을 누르면 그 동료를 본다 — coop_main._unhandled_input 이 부른다.
func try_press(at: Vector2) -> bool:
	if board == null or not strip.has_point(at):
		return false
	var n: int = board.cats.size()
	for i in n:
		if slot_rect(i, n).has_point(at):
			seat_pressed.emit(i)
			return true
	return false


func _draw() -> void:
	if board == null:
		return
	_draw_strip()
	if count > 0.0:
		var n := int(ceil(count))
		UiKit.text(self, str(n), center + Vector2(0.0, 70.0), 220, UiKit.WHITE, true, 1)
		UiKit.text(self, tr("COOP_TOGETHER"), center + Vector2(0.0, 150.0), 44, UiKit.CREAM, true, 1)
		return
	var me: Player = board.me
	if me != null and not me.alive and board.playing:
		var box := Rect2(center + Vector2(-300.0, -150.0), Vector2(600.0, 220.0))
		draw_style_box(_dim_box(), box)
		if bool(me.get("out")):
			# 부활을 다 썼다 — 탈락, 순위는 그때 남은 인원
			var place := int(board.out_place.get(int(me.get("seat")), 0))
			UiKit.text(self, tr("COOP_OUT"), box.position + Vector2(300.0, 64.0), 40, UiKit.CREAM, true, 1)
			UiKit.text(self, tr("RANK_POSITION").format({"rank": place}), box.position + Vector2(300.0, 160.0), 80,
					UiKit.WHITE, true, 1)
		else:
			var left := maxf(float(me.get("revive_left")), 0.0)
			UiKit.text(self, tr("COOP_REVIVE_IN"), box.position + Vector2(300.0, 64.0), 40, UiKit.CREAM, true, 1)
			UiKit.text(self, str(int(ceil(left))), box.position + Vector2(300.0, 160.0), 96, UiKit.WHITE, true, 1)
		UiKit.text(self, tr("COOP_WATCHING"), box.position + Vector2(300.0, 206.0), 28, UiKit.CREAM, false, 1)


var _dim: StyleBoxFlat
func _dim_box() -> StyleBoxFlat:
	if _dim == null:
		_dim = StyleBoxFlat.new()
		_dim.bg_color = Color(0.09, 0.13, 0.18, 0.72)
		_dim.set_corner_radius_all(36)
	return _dim


var _card: StyleBoxFlat
var _card_down: StyleBoxFlat
func _slot_box(down: bool) -> StyleBoxFlat:
	if _card == null:
		_card = StyleBoxFlat.new()
		_card.bg_color = Color(1, 1, 1, 0.94)
		_card.set_corner_radius_all(22)
		_card.border_color = UiKit.INK
		_card.set_border_width_all(3)
		_card_down = _card.duplicate()
		_card_down.bg_color = Color(0.82, 0.84, 0.88, 0.94)
	return _card_down if down else _card


func _draw_strip() -> void:
	if strip.size.x <= 0.0:
		return
	var n: int = board.cats.size()
	for i in n:
		var c: Player = board.cats[i]
		var r := slot_rect(i, n)
		var down := not c.alive
		draw_style_box(_slot_box(down), r)
		if bool(c.get("mine")):
			var ring := StyleBoxFlat.new()
			ring.draw_center = false
			ring.set_corner_radius_all(24)
			ring.border_color = UiKit.YELLOW
			ring.set_border_width_all(5)
			draw_style_box(ring, r.grow(3.0))
		# 얼굴
		var face_c := r.position + Vector2(r.size.y * 0.5, r.size.y * 0.5)
		var face_s := r.size.y * 0.62
		var skin_id: String = c.skin_override if c.skin_override != "" else GameState.selected_cat
		Player.paint_cat(self, face_c, face_s, 0.0, not down, false, GameState.cat_skin(skin_id))
		# 이름 + 상태
		var tx := r.position.x + r.size.y * 0.98
		var tw := r.end.x - tx - 8.0
		var nick := str(c.get("nick"))
		if bool(c.get("mine")):
			nick = tr("BATTLE_ME")
		UiKit.text(self, nick, Vector2(tx, r.position.y + r.size.y * 0.42), 24, UiKit.TEXT, true, 0, tw)
		var seat := int(c.get("seat"))
		if bool(c.get("out")):
			# 탈락 — 순위만
			UiKit.text(self, tr("COOP_OUT_PLACE").format({"rank": int(board.out_place.get(seat, 0))}),
					Vector2(tx, r.position.y + r.size.y * 0.8), 22, UiKit.MUTED, true, 0, tw)
		elif down:
			var left := maxf(float(c.get("revive_left")), 0.0)
			var frac := clampf(1.0 - left / CoopRules.REVIVE_TIME, 0.0, 1.0)
			var bar := Rect2(tx, r.position.y + r.size.y * 0.6, tw, 14.0)
			UiKit.progress_bar(self, bar, frac, UiKit.ORANGE)
			UiKit.text(self, tr("COOP_SEC").format({"n": int(ceil(left))}),
					Vector2(tx, r.position.y + r.size.y * 0.92), 22, UiKit.ORANGE_DEEP, true, 0, tw)
		else:
			var dot := Vector2(tx + 9.0, r.position.y + r.size.y * 0.72)
			draw_circle(dot, 8.0, UiKit.GREEN_DEEP)
			var lives := int(board.revives[seat]) if seat < board.revives.size() else 0
			UiKit.text(self, tr("COOP_LIVES").format({"n": lives}), Vector2(tx + 24.0, r.position.y + r.size.y * 0.8),
					22, UiKit.GREEN_INK, true, 0, tw - 24.0)
