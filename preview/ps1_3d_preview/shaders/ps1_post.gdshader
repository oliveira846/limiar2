shader_type canvas_item;

// Pos-processamento PS1 / Signalis 100% compativel com GL Compatibility (WebGL2)
uniform bool enable_dither = true;
uniform float color_levels : hint_range(8.0, 64.0) = 32.0;
uniform float dither_strength : hint_range(0.0, 1.0) = 0.55;
uniform float vignette_strength : hint_range(0.0, 0.8) = 0.28;
uniform vec2 virtual_resolution = vec2(640.0, 360.0);

float bayer4(ivec2 p) {
	int idx = (p.y & 3) * 4 + (p.x & 3);
	// Matriz Bayer 4x4 normalizada em [-0.5, 0.5]
	const float m[16] = float[16](
		 0.0,  8.0,  2.0, 10.0,
		12.0,  4.0, 14.0,  6.0,
		 3.0, 11.0,  1.0,  9.0,
		15.0,  7.0, 13.0,  5.0
	);
	return (m[idx] / 16.0) - 0.5;
}

void fragment() {
	vec4 col = texture(TEXTURE, UV);
	vec3 c = col.rgb;

	// Vinheta discreta nas bordas para clima de terror
	vec2 centered = (UV - vec2(0.5)) * vec2(1.15, 1.0);
	float vig = clamp(1.0 - dot(centered, centered) * vignette_strength, 0.55, 1.0);
	c *= vig;

	if (enable_dither) {
		ivec2 pix = ivec2(floor(UV * virtual_resolution));
		float b = bayer4(pix) * (dither_strength / color_levels);
		c = clamp(c + vec3(b), 0.0, 1.0);
		c = floor(c * color_levels + 0.5) / color_levels;
	}

	COLOR = vec4(c, col.a);
}
