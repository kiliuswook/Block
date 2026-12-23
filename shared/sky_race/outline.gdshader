shader_type canvas_item;
render_mode unshaded;
void fragment(){
	vec4 cat = texture(TEXTURE,UV);
	float rim = cat.a;
	for(int i=0;i<12;i++){
		float angle = float(i)*TAU/12.;
		rim = max(rim,texture(TEXTURE,UV+vec2(cos(angle),sin(angle))*TEXTURE_PIXEL_SIZE*5.95).a);
	}
	COLOR = vec4(mix(vec3(1.),cat.rgb,cat.a),rim);
}