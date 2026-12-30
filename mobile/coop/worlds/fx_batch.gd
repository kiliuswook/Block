extends RefCounted
## Shared soft-edged discs for small particles. A quad replaces per-dot tessellation.
static var _disc: ImageTexture

static func disc(target:CanvasItem, center:Vector2, radius:float, color:Color) -> void:
	if radius <= 0. or color.a <= 0.:
		return
	if not _disc:
		var image := Image.create(32,32,false,Image.FORMAT_RGBA8)
		for y in 32:
			for x in 32:
				var distance := Vector2(x-15.5,y-15.5).length()
				image.set_pixel(x,y,Color(1,1,1,1.-smoothstep(12.7,15.3,distance)))
		image.generate_mipmaps()
		_disc=ImageTexture.create_from_image(image)
	var half := Vector2.ONE*(radius*16./14.)
	target.draw_texture_rect(_disc,Rect2(center-half,half*2.),false,color)

# Two equal rows of vertices, one fixed index buffer. No triangulation per frame.
class Strip:
	var indices:=PackedInt32Array()
	var rows:Dictionary={}
	var top_colors:=PackedColorArray()
	var bottom_colors:=PackedColorArray()
	func _init(n:int) -> void:
		top_colors.resize(n)
		bottom_colors.resize(n)
		for i in n-1:
			indices.append_array(PackedInt32Array([i,i+1,i+n,i+1,i+n+1,i+n]))
	func draw(target:CanvasItem,top:PackedVector2Array,bottom_y:float,a:Color,b:Color,bottom:PackedVector2Array=PackedVector2Array()) -> void:
		# Only the moving edge varies. Append whole packed rows in native code.
		if bottom.is_empty():
			if not rows.has(bottom_y):
				var row:=PackedVector2Array()
				for pt in top:
					row.append(Vector2(pt.x,bottom_y))
				rows[bottom_y]=row
			bottom=rows[bottom_y]
		var points:=top.duplicate()
		points.append_array(bottom)
		var colors:=PackedColorArray([a])
		if a!=b:
			top_colors.fill(a)
			bottom_colors.fill(b)
			colors=top_colors.duplicate()
			colors.append_array(bottom_colors)
		RenderingServer.canvas_item_add_triangle_array(target.get_canvas_item(),indices,points,colors)

# Three bezier ribbons share the 160 B profile, in one textured draw call.
class Prominences:
	const STEPS:=24
	var points:=PackedVector2Array()
	var uvs:=PackedVector2Array()
	var indices:=PackedInt32Array()
	var profile:ImageTexture
	func _init() -> void:
		var image:=Image.create(8,128,false,Image.FORMAT_RGBA8)
		for y in 128:
			var d:=absf((y+.5)/128.-.5)*19.
			var color:=Color("ffed95").lerp(Color("ff821e"),smoothstep(2.95,3.95,d))
			color=color.lerp(Color("cc3f2b"),smoothstep(6.,7.,d))
			color.a=1.-smoothstep(8.,9.,d)
			image.fill_rect(Rect2i(0,y,8,1),color)
		image.generate_mipmaps()
		profile=ImageTexture.create_from_image(image)
		points.resize(3*(STEPS+1)*2)
		for arc in 3:
			for j in STEPS+1:
				var i:=uvs.size()
				uvs.append(Vector2(.5,0.))
				uvs.append(Vector2(.5,1.))
				if j<STEPS:
					indices.append_array(PackedInt32Array([i,i+1,i+2,i+2,i+1,i+3]))
	func update(index:int,start:Vector2,first:Vector2,last:Vector2,end:Vector2,scale:float) -> void:
		var i:=index*(STEPS+1)*2
		for j in STEPS+1:
			var u:=float(j)/STEPS
			var p:=start.bezier_interpolate(first,last,end,u)
			var normal:=start.bezier_derivative(first,last,end,u).orthogonal().normalized()*(9.5*scale)
			points[i]=p-normal
			points[i+1]=p+normal
			i+=2
	func draw(target:CanvasItem,opacity:float) -> void:
		RenderingServer.canvas_item_add_triangle_array(target.get_canvas_item(),indices,points,
			PackedColorArray([Color(1,1,1,opacity)]),uvs,PackedInt32Array(),PackedFloat32Array(),profile.get_rid())

