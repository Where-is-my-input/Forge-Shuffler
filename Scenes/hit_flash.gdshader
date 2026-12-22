shader_type canvas_item;
// Turns the picture white as it is hit (Enemy.showHit), or gold as its buff comes
// on (Card.gild), keeping its outline and how see-through it is.
uniform float flash : hint_range(0.0, 1.0) = 0.0;
uniform vec3 tint : source_color = vec3(1.0);

void fragment() {
	COLOR.rgb = mix(COLOR.rgb, tint, flash);
}
