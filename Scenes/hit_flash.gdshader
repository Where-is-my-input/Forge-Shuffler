shader_type canvas_item;
// Turns the picture white as it is hit (Enemy.showHit), keeping its outline
// and how see-through it is.
uniform float flash : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	COLOR.rgb = mix(COLOR.rgb, vec3(1.0), flash);
}
