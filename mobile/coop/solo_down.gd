extends "res://mobile/coop/solo_card.gd"
## 싱글 무한모드 쓰러짐 창 — 쓰러졌다는 것과 까닭을 보여 주고, [부활하기](광고, VIP 는 무료)로 이어 한다.
## 한 판에 한 번 (2026-12-20 원더 "사망후 한번 부활을 할수있어 · 광고를 보고 부활. VIP는 무료", docs/systems/solo_endless.md 1.2절).
## 광고·부활은 coop_main 과 Bm 이 맡고 여기는 화면만 그린다. (class_name 없음 — preload)

signal revive_pressed
signal quit_pressed

## 쓰러진 까닭(coop_board.down_why) → 글. 모르는 까닭은 깔림.
const WHY := {"crush": "SOLO_DOWN_CRUSH", "lava": "SOLO_DOWN_LAVA", "wipe": "SOLO_DOWN_TOP",
		"jam": "SOLO_DOWN_JAM", "bomb": "SOLO_DOWN_BOMB", "spike": "SOLO_DOWN_SPIKE",
		"bolt": "SOLO_DOWN_BOLT", "fire": "SOLO_DOWN_FIRE"}
const Rules := preload("res://mobile/coop/coop_rules.gd")
const Solo := preload("res://mobile/coop/solo_rules.gd")
var ghost := preload("res://core/scripts/ghost_e2.gd").new()
var _why := Label.new()
var revive_btn: Button
var quit_btn: Button
var floors := 0
var _claiming := false

static func reason(node: Node, why: String) -> String:
	var line := node.tr(str(WHY.get(why, WHY.crush)))
	if not F.ko(): return line
	return {"wipe":"블록이 꼭대기까지 쌓였어요","crush":"블록에 깔렸어요","lava":"용암에 빠졌어요",
			"bolt":"벼락에 맞았어요","spike":"가시 블록에 닿았어요","fire":"불덩이에 맞았어요",
			"bomb":"폭발에 휘말렸어요","jam":"방해 막대에 맞았어요"}.get(why,line)

func _ready() -> void:
	super()
	hide()
	mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(ghost)
	add_child(_why)
	_why.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_why.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_why.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_why.clip_text = true
	_why.add_theme_font_override("font",F.font())
	_why.add_theme_color_override("font_color",F.Ink)
	quit_btn = left_key
	revive_btn = right_key
	quit_btn.text = tr("BATTLE_SEE_RESULT")
	quit_btn.pressed.connect(_pick.bind(false))
	revive_btn.pressed.connect(_pick.bind(true))
	Bm.changed.connect(_refresh)

func _pick(revive: bool) -> void:
	if not visible or _claiming or Bm.busy: return
	if revive and not Bm.revive_ready(): return
	Sfx.play("click")
	if revive:
		_claiming = true
		_refresh()
		revive_pressed.emit()
	else:
		close()
		quit_pressed.emit()

func _refresh() -> void:
	if not visible: return
	var vip := Bm.vip_on()
	var wait := _claiming or Bm.busy
	revive_btn.disabled = wait or not Bm.revive_ready()
	quit_btn.disabled = wait
	revive_btn.set_meta("label",tr("REVIVE_VIP" if vip else "REVIVE_YES"))
	revive_btn.set_meta("ad",not vip)
	if revive_btn.disabled:
		revive_btn.text = tr("BM_AD_WAIT")
	elif vip:
		revive_btn.text = "무료 부활" if F.ko() else tr("REVIVE_VIP")
	else:
		revive_btn.text = "▶ 광고 보고 부활" if F.ko() else "▶ "+tr("REVIVE_YES")
	for b: Button in [revive_btn,quit_btn]:
		b.modulate = Color("c2cce1") if b.disabled else Color.WHITE
	_place()

func _place() -> void:
	super()
	ghost.position = origin+Vector2(25,45)*unit
	ghost.size = Vector2.ONE*112*unit
	_why.position = origin+Vector2(18,196)*unit
	_why.add_theme_font_size_override("font_size",F.UI.fit_size(F.font(),_why.text,316*unit,roundi(22*unit),roundi(11*unit)))
	_why.size = Vector2(318,36)*unit

func close() -> void:
	hide()
	set_process(false)

func open(why: String, height := 0) -> void:
	_claiming = false
	floors = height
	_why.text = reason(self,why)
	present(382)
	_refresh()

func _draw() -> void:
	draw_rect(Rect2(-size,size*3),Color("06133ab8"))
	var p := _paper()
	var ko := F.ko()
	p.box(183,59,104,30,12,F.Sun,2)
	p.text(("이번 판 " if ko else "")+tr("HUD_FLOOR").format({"n":floors}),190,74,90,17)
	p.text("다시 일어날까냥?" if ko else tr("REVIVE_YES"),138,114,190,25,Color.WHITE)
	p.text("한 판에 한 번만 부활할 수 있어요" if ko and Solo.revives==1 else tr("REVIVE_DESC"),18,245,318,17,F.Muted)
	var sec := ceili(Rules.INVULN_TIME)
	p.text(("부활하면 %d초 동안 무적이에요" if ko else "Invincible for %ds after revival")%sec,18,270,318,17,F.Muted)
	p.finish()
