shader_type canvas_item;

// WebGL 2 / gl_compatibility safe post-process overlay (no screen copy needed, preserves crisp 640x360 pixels).
uniform float vignette_strength : hint_range(0.0, 1.2) = 0.56;
uniform float grain_strength : hint_range(0.0, 0.12) = 0.032;
uniform float scanline_strength : hint_range(0.0, 0.15) = 0.045;
uniform float danger_pulse : hint_range(0.0, 1.0) = 0.0;
uniform float damage_flash : hint_range(0.0, 1.0) = 0.0;
uniform float aim_focus_vignette : hint_range(0.0, 1.0) = 0.0;

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

void fragment() {
	vec2 uv = UV;
	vec2 centered = (uv - 0.5) * vec2(1.18, 1.0);
	float dist = length(centered);

	// Moody cinematic vignette (tightens subtly during Paced Aiming)
	float vig_power = vignette_strength + aim_focus_vignette * 0.22;
	float vig = smoothstep(0.32, 0.92, dist) * vig_power;

	// Whisper-subtle CRT scanline matching 360px vertical height
	float scan = sin(uv.y * 360.0 * 3.14159265) * 0.5 + 0.5;
	float scan_alpha = (1.0 - scan) * scanline_strength;

	// Subtle living film grain quantized near 640x360 pixel grid (mod TIME for WebGL2 mediump precision)
	float t_wrap = mod(TIME, 120.0);
	vec2 pixel_pos = floor(uv * vec2(640.0, 360.0));
	float n = hash12(pixel_pos + floor(t_wrap * 14.0) * 17.3);
	float grain = (n - 0.5) * grain_strength;

	// Deep indigo/void vignette base + tension crimson edge pulse
	vec3 base_col = vec3(0.025, 0.04, 0.065);
	float pulse_wave = 0.5 + 0.5 * sin(t_wrap * 5.2);
	float danger_edge = smoothstep(0.36, 0.88, dist) * danger_pulse * (0.28 + 0.22 * pulse_wave);
	float hit_edge = smoothstep(0.18, 0.90, dist) * damage_flash * 0.58;

	vec3 final_col = mix(base_col, vec3(0.58, 0.11, 0.12), clamp(danger_edge + hit_edge, 0.0, 0.92));
	float alpha = clamp(vig + scan_alpha + danger_edge * 0.45 + hit_edge * 0.55 + max(0.0, grain), 0.0, 0.88);

	// Subtle phosphor highlight grain specks in dark corners
	if (grain < 0.0) {
		final_col = mix(final_col, vec3(0.45, 0.72, 0.66), min(0.18, -grain * 2.2));
	}

	COLOR = vec4(final_col, alpha);
}
