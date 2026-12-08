shader_type canvas_item;

// Hit flash leve 100% compativel com GL Compatibility (WebGL2) e CanvasTexture Normal Map.
uniform float flash_amount : hint_range(0.0, 1.0) = 0.0;
uniform vec4 flash_color : source_color = vec4(1.0, 0.36, 0.42, 1.0);

void fragment() {
	vec4 tex = texture(TEXTURE, UV);
	vec3 mixed_rgb = mix(tex.rgb, flash_color.rgb, clamp(flash_amount, 0.0, 1.0));
	COLOR = vec4(mixed_rgb, tex.a);
}
