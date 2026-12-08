shader_type canvas_item;

// Oclusao suave (PREV-002): reduz opacidade de caixas, estantes e pilares altos quando a protagonista passa atras.
// Preserva Normal Map do CanvasTexture e alfa binario nos contornos.
uniform float fade_alpha : hint_range(0.25, 1.0) = 1.0;

void fragment() {
	vec4 tex = texture(TEXTURE, UV);
	COLOR = vec4(tex.rgb, tex.a * fade_alpha);
}
