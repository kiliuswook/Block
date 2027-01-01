extends Node
## Run with --headless --path dev res://tests/test_235q.tscn
const Art = preload("res://core/scripts/pieces235.gd")
const Sprite = preload("res://core/scripts/cat_sprite.gd")
const Gear = preload("res://core/scripts/gear_pose.gd")
var failures := 0

func check(ok:bool, label:String) -> void:
	if not ok:
		push_error(label)
		failures += 1

func _ready() -> void:
	GameState.save_enabled = false
	var seen := {}
	var stages := 0
	for cat in GameState.CATS:
		var id := str(cat.get("char",""))
		if not id.begins_with("char"):continue
		check(Art.has(id),id+" resource")
		if not Art.has(id):continue
		seen[id] = true
		var tex := Art.atlas(id)
		var previous := {}
		for tier in 4:
			var skin := GameState.cat_skin(cat.id,tier)
			check(skin.get("sprite","")==id and skin.get("tier",-1)==tier,id+" routing")
			var current := {}
			for layer:Dictionary in Art.rows(id,tier):
				current[layer.key]=true
				if id=="char08" and layer.key=="Prop_Face":
					var face := Art.tile(id,layer).get_image()
					var at: Dictionary = layer.tiles[0]
					for x in range(188,207):
						var y := roundi(96.6-(x-186)*7.4/21.0)
						check(face.get_pixel(x-int(at.x),y-int(at.y)).a>0.9,"Captain strap gap at "+str(x))
				for tile:Dictionary in layer.tiles:
					check(tile.w>0 and tile.h>0 and tile.u>=0 and tile.v>=0 and tile.u+tile.w<=tex.get_width() and tile.v+tile.h<=tex.get_height(),id+" "+layer.key)
			check(current.has_all(previous.keys()) and current.size()>previous.size(),id+" unlocks")
			previous=current
			stages+=1
	check(seen.size()==50 and stages==200,"235P roster")
	var tint := Color("69dacd")
	var eyes := Sprite.find_layer("char01","Cat_Eyes_Color")
	var part := Art.piece("char01",eyes,3,{"Cat_Eyes_Color":tint,"Cat_Body_SkinFill":tint})
	check(part.get("tint")==Color.WHITE,"keep eye contrast")
	var samples := 0
	for id:String in Gear.SETUP:
		for lv in range(1,5):
			for face in [-1,1]:
				for drop in [0.0,1.0]:
					for side in [-1,0,1]:
						var w := Gear.new()
						w.gameplay_pose=true
						var rest := w.pose_transform(id,face,247,0,drop,0)
						w.start(id,lv,side,face,[3,Vector2.ZERO,Vector2(side,-1)])
						for tick in 73:
							var xf := w.pose_transform(id,face,247,0,drop,0)
							check(xf.is_finite() and absf(xf.determinant())>0.001,id+" pose")
							if Gear.PORT.has(id):check(w.socket(id,xf).is_finite(),id+" socket")
							if tick==72:check(xf.is_equal_approx(rest),id+" recovery")
							w.step(1.0/60)
							samples+=1
	print("235Q stages=",stages," gear samples=",samples," failures=",failures)
	get_tree().quit(1 if failures else 0)
