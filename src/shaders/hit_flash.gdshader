shader_type canvas_item;

// Shader leve de hit-flash 100% compativel com GL Compatibility (WebGL2)
// Preserva alfa binario (0/255) e nao interfere no Normal Map do CanvasTexture.
uniform float flash_amount : hint_range(0.0, 1.0) = 0.0;
uniform vec4 flash_color : source_color = vec4(1.0, 0.34, 0.42, 1.0);

void fragment() {
	vec4 tex = texture(TEXTURE, UV);
	vec3 mixed_rgb = mix(tex.rgb, flash_color.rgb, clamp(flash_amount, 0.0, 1.0));
	COLOR = vec4(mixed_rgb, tex.a);
}
