extends RefCounted
# Independent 235P parts. Ink and silhouette corrections are baked once per atlas.
const DIR := "res://shared/rig235/"
const VECTORS := {
 "beret": "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"220\" height=\"160\" viewBox=\"0 0 220 160\">\n<g fill=\"#e52e2d\" stroke=\"#161e44\" stroke-width=\"5.6\" stroke-linejoin=\"round\">\n<path d=\"M93 54 C88 47 91 38 99 36 C107 34 113 39 114 49 Z\"/>\n<path d=\"M40 94 C39 73 64 59 92 54 C113 50 130 44 148 45 C166 45 178 54 178 68 C178 86 154 95 119 103 C94 109 72 112 59 111 C47 110 40 105 40 94 Z\"/>\n</g>\n<ellipse cx=\"69\" cy=\"74\" rx=\"17\" ry=\"4.3\" transform=\"rotate(-27 69 74)\" fill=\"#ff8078\"/>\n</svg>\n",
 "goggles": "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"162\" height=\"74\" viewBox=\"0 0 162 74\"><g stroke=\"#161e44\" stroke-width=\"4.5\" stroke-linejoin=\"round\" stroke-linecap=\"round\" fill=\"#fffefa\"><path fill=\"#7d4321\" d=\"M24 49Q34 12 81 10Q127 12 138 49L127 60Q81 55 35 60Z\"/>\n<ellipse cx=\"81\" cy=\"10\" rx=\"8\" ry=\"7\" fill=\"#995328\"/>\n<path fill=\"#965024\" d=\"M39 36L9 44Q3 46 4 52L7 63Q9 69 15 67L43 58ZM123 36L153 44Q159 46 158 52L155 63Q153 69 147 67L119 58Z\"/>\n<path fill=\"#ad662e\" d=\"M64 37Q81 31 98 37L97 50Q81 45 65 50Z\"/><g transform=\"translate(51 43) rotate(-12)\"><ellipse rx=\"27\" ry=\"22.8\" cx=\"0\" cy=\"0\" fill=\"#fff4ce\"/><ellipse rx=\"19.2\" ry=\"15.2\" cx=\"0\" cy=\"0\" stroke-width=\"3.4\" fill=\"#60c7ef\"/><path d=\"M-12 -5 Q-8 -10 -2 -10\" stroke=\"#d9f7ff\" stroke-width=\"3\" fill=\"none\"/></g><g transform=\"translate(111 43) rotate(12)\"><ellipse rx=\"27\" ry=\"22.8\" cx=\"0\" cy=\"0\" fill=\"#fff4ce\"/><ellipse rx=\"19.2\" ry=\"15.2\" cx=\"0\" cy=\"0\" stroke-width=\"3.4\" fill=\"#60c7ef\"/><path d=\"M-12 -5 Q-8 -10 -2 -10\" stroke=\"#d9f7ff\" stroke-width=\"3\" fill=\"none\"/></g></g></svg>",
 "loft": "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"108\" height=\"59\" viewBox=\"0 0 108 59\"><path fill=\"#fffefb\" d=\"M4 39L9 18Q11 9 23 7Q54 1 85 7Q96 9 99 18L104 34Q106 40 101 42Q104 53 93 55H18Q1 55 4 39Z\"/><path fill=\"#dce8f6\" d=\"M12 43Q19 35 99 39L101 48Q55 43 12 46Z\"/><g stroke=\"#161e44\" fill=\"none\" stroke-width=\"4.6\" stroke-linejoin=\"round\" stroke-linecap=\"round\"><path d=\"M4 39L9 18Q11 9 23 7Q54 1 85 7Q96 9 99 18L104 34Q106 40 101 42Q104 53 93 55H18Q1 55 4 39Z\"/><path d=\"M14 43C15 37 22 37 32 37Q59 36 90 38Q100 38 102 41\"/></g></svg>"
}
static var cache := {}
static var textures := {}
static var atlases := {}
static var available := {}

static func has(id:String) -> bool:
	if id.length()!=6 or not id.begins_with("char") or not id.right(2).is_valid_int():
		return false
	if not available.has(id):
		available[id]=ResourceLoader.exists(DIR+id+".res")
	return available[id]

static func rows(id:String,tier:int) -> Array:
	if not has(id):return []
	if id=="char08" and not cache.has(id):
		atlas(id)
	if not cache.has(id):
		cache[id]=load(DIR+id+".res").get_meta("tiers")
	return cache[id][clampi(tier,0,3)]

static func atlas(id:String) -> Texture2D:
	if not atlases.has(id):
		var resource:Resource=load(DIR+id+".res")
		cache[id]=resource.get_meta("tiers")
		var im:=Image.new()
		var err:=im.load_png_from_buffer(resource.get_meta("png"))
		assert(err==OK)
		if id=="char08":
			# The face tile is shared by the portrait, thumbnails and live rig.
			# Work on a private copy so reloading the atlas cannot extend it twice.
			cache[id]=resource.get_meta("tiers").duplicate(true)
			im=_captain_strap(im,cache[id])
		# Keep live actors' references valid without pinning all 50 textures.
		if atlases.size()>=10:atlases.erase(atlases.keys()[0])
		atlases[id]=ImageTexture.create_from_image(im)
	return atlases[id]

# Preserve the original face pivot. The extra strip goes in a padded row
# because the adjacent atlas tile belongs to the paws.
static func _captain_strap(src: Image, tiers: Array) -> Image:
	var face: Dictionary = {}
	for part in tiers[0]:
		if part.key == "Prop_Face":
			face = part.tiles[0]
			break
	if face.is_empty():
		return src
	var dst := Image.create(src.get_width(),src.get_height()+int(face.h)+12,false,src.get_format())
	dst.blit_rect(src,Rect2i(Vector2i.ZERO,src.get_size()),Vector2i.ZERO)
	var origin := Vector2i(2,src.get_height()+2)
	var start := Vector2(186,96.6)
	var end := Vector2(207,89.2)
	var axis := (end-start).normalized()
	var ink := Color("1e201d")
	for y in range(85,102):
		for x in range(185,210):
			var pos := Vector2(x+0.5,y+0.5)
			if (pos-start).dot(axis)<0 or (pos-end).dot(axis)>0:
				continue
			ink.a = clampf(4.3-absf((pos-start).cross(axis)),0,1)
			dst.set_pixelv(origin+Vector2i(x-28,y-85),ink)
	dst.blend_rect(src,Rect2i(face.u,face.v,face.w,face.h),origin+Vector2i(0,4))
	for tier in tiers:
		for part in tier:
			if part.key == "Prop_Face":
				part.tiles[0] = {"u":origin.x,"v":origin.y,"x":28,"y":85,"w":182,"h":79}
	return dst


static func tile(id:String,part:Dictionary) -> AtlasTexture:
	var a:Dictionary=part.tiles[0]
	var tex:=AtlasTexture.new()
	tex.atlas=atlas(id)
	tex.region=Rect2(a.u,a.v,a.w,a.h)
	tex.filter_clip=true
	return tex

static func approved_head(id:String,key:String)->Dictionary:
	if key!="Prop_Head" or id not in ["char33","char47"]:return {}
	var tag:="loft" if id=="char33" else "goggles"
	if not textures.has(tag):
		var img:=Image.new()
		var err:=img.load_svg_from_string(VECTORS[tag],4.0)
		assert(err==OK)
		img.resize(img.get_width()/4,img.get_height()/4,Image.INTERPOLATE_LANCZOS)
		img.fix_alpha_edges()
		textures[tag]=ImageTexture.create_from_image(img)
	var tex:Texture2D=textures[tag]
	return {"texture":tex,"at":Vector2(125-tex.get_width()/2.0,(82 if id=="char33" else 105)-tex.get_height())}

static func image(id:String,tier:int,gray:bool) -> Image:
	var im:=Image.create(398,413,false,Image.FORMAT_RGBA8)
	var src:=atlas(id).get_image()
	for p in rows(id,tier):
		var a:Dictionary=p.tiles[0]
		var head:=approved_head(id,p.key)
		if not head.is_empty():
			var sprite:Image=head.texture.get_image()
			im.blend_rect(sprite,Rect2i(Vector2i.ZERO,sprite.get_size()),Vector2i(head.at)+Vector2i(60,60))
			continue
		if guarded(id,tier) and p.key.begins_with("Cat_Tail"):
			var part:=tile(id,p)
			var clipped:=mask(id,part,Vector2(a.x,a.y),Transform2D.IDENTITY)
			var img:=clipped.get_image()
			im.blend_rect(img,Rect2i(Vector2i.ZERO,img.get_size()),Vector2i(60+int(a.x),60+int(a.y)))
			continue
		im.blend_rect(src,Rect2i(a.u,a.v,a.w,a.h),Vector2i(60+int(a.x),60+int(a.y)))
	if gray:
		for y in im.get_height():
			for x in im.get_width():
				var c:=im.get_pixel(x,y)
				if c.a==0:continue
				var v:=c.get_luminance()
				im.set_pixel(x,y,Color(v*0.70+0.10,v*0.74+0.13,v*0.79+0.17,c.a))
	return im

static func slot(id:String,key:String,tier:=3) -> Dictionary:
	for p in rows(id,tier):
		if p.key==key:return p
	return {}

static func piece(id:String,l:Dictionary,tier:int,tints:Dictionary) -> Dictionary:
	var p:=slot(id,l.n,tier)
	if p.is_empty():return {}
	var a:Dictionary=p.tiles[0]
	var head:=approved_head(id,l.n)
	var tex:Texture2D=tile(id,p) if head.is_empty() else head.texture
	var color:=Color.WHITE
	var face_key:bool=str(l.n).begins_with("Cat_Eyes") or l.n in ["Cat_Nose","Cat_Mouse","Cat_Whiskers","Cat_Brow","Cat_Cheek"]
	var same:=false
	if face_key and tints.has("Cat_Body_SkinFill") and tints.has(l.n):
		var base_color:Color=tints["Cat_Body_SkinFill"]
		same=base_color.is_equal_approx(tints[l.n])
	if l.recolor and tints.has(l.n) and not same:
		# Use the replacement colour only on the existing editable mask.
		color=tints[l.n]
		var k:=id+":"+str(tier)+":"+str(l.n)
		if not textures.has(k):
			var mask:=tex.get_image()
			for y in mask.get_height():
				for x in mask.get_width():
					mask.set_pixel(x,y,Color(1,1,1,mask.get_pixel(x,y).a))
			textures[k]=ImageTexture.create_from_image(mask)
		tex=textures[k]
	var copy:=l.duplicate()
	copy.at=Vector2(a.x,a.y) if head.is_empty() else head.at
	copy.texture=tex
	copy.tint=color
	return copy

# Mask the independent tail in its own space. For partial coverage use the
# prop's contribution only where the tail would otherwise replace it.
static var masks := {}
static var inputs := {}
static func guarded(id:String,tier:int)->bool:
	return tier==3 and id in ["char04","char19"]

static func mask(id:String,tex:AtlasTexture,at:Vector2,relative:Transform2D)->Texture2D:
	var key:=[id,tex.region,relative,at]
	if masks.has(key):return masks[key]
	var back:=slot(id,"Prop_Back")
	var a:Dictionary=back.tiles[0]
	if not inputs.has(id):inputs[id]=tile(id,back).get_image()
	var prop:Image=inputs[id]
	var region:=(relative.affine_inverse()*Rect2(a.x,a.y,a.w,a.h)).grow(1.0)
	region=region.intersection(Rect2(at,tex.get_size()))
	if not region.has_area():return tex
	var origin:=Vector2(a.x,a.y)
	var src_key:=[id,tex.region]
	if not inputs.has(src_key):inputs[src_key]=tex.get_image()
	var dst:Image=inputs[src_key].duplicate()
	for y in range(int(region.position.y-at.y),ceili(region.end.y-at.y)):
		for x in range(int(region.position.x-at.x),ceili(region.end.x-at.x)):
			var c:=dst.get_pixel(x,y)
			if c.a<=0.0:continue
			var point:=relative*(at+Vector2(x+0.5,y+0.5))-origin
			if point.x<0 or point.y<0 or point.x>=a.w or point.y>=a.h:continue
			var m:=prop.get_pixel(int(point.x),int(point.y))
			if m.a==0:continue
			if m.a==1:
				c.a=0
			else:
				var opacity:=c.a
				c=c.lerp(m,m.a)
				c.a=opacity
			dst.set_pixel(x,y,c)
	var result:=ImageTexture.create_from_image(dst)
	if masks.size()>=48:masks.erase(masks.keys()[0])
	masks[key]=result
	return result
