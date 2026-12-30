shader_type canvas_item;
render_mode unshaded;
uniform float radius = 3.42;
varying vec4 tint;

void vertex() {
	tint = COLOR;
}

void fragment() {
	vec4 cat = texture(TEXTURE, UV);
	float cover = cat.a;
	for (int i = 0; i < 12; i++) {
		float a = float(i) * TAU / 12.0;
		cover = max(cover, texture(TEXTURE, UV + vec2(cos(a), sin(a)) * TEXTURE_PIXEL_SIZE * radius).a);
	}
	// SubViewport stores premultiplied RGB. Fill only the uncovered fraction.
	vec3 rgb = (cat.rgb + vec3(cover - cat.a)) / max(cover, 0.0001);
	COLOR = vec4(rgb, cover) * tint;
}
