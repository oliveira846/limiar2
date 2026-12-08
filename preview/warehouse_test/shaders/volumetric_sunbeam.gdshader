shader_type canvas_item;
render_mode blend_add, unshaded;

// Feixe solar volumetrico quente vindo da janela NW (compativel com GL Compatibility / WebGL2)
uniform vec4 beam_color : source_color = vec4(1.0, 0.84, 0.48, 0.36);
uniform float time_speed : hint_range(0.0, 2.0) = 0.35;
uniform float ray_density : hint_range(1.0, 12.0) = 5.0;

void fragment() {
	// UV.x vai da janela (0.0) ate o chao (1.0); UV.y e a largura transversal do feixe (0..1)
	float along = clamp(UV.x, 0.0, 1.0);
	float across = abs(UV.y - 0.5) * 2.0;

	// Alargamento suave do cone ao descer para o chao
	float width_fade = smoothstep(1.0, 0.18, across);
	float length_fade = smoothstep(0.0, 0.06, along) * pow(1.0 - along, 1.25);

	// Sub-raios sutis pelas grades da janela
	float shafts = 0.72 + 0.28 * sin(UV.y * ray_density * 6.28318 + sin(TIME * time_speed) * 0.4);
	float shimmer = 0.90 + 0.10 * sin(TIME * 1.4 + UV.x * 5.0);

	float alpha = width_fade * length_fade * shafts * shimmer * beam_color.a;
	COLOR = vec4(beam_color.rgb, clamp(alpha, 0.0, 0.75));
}
