shader_type canvas_item;
// Michael's sunburn (docs/specs/characters/michael.md#michaels-sun): his skin colors, and only
// those exact colors, shifted toward a burnt red by `burn` (0 = as drawn, 1 = fully burnt).
// Untextured drawing (the sun, the aura) samples white, so it is never changed.

uniform float burn : hint_range(0.0, 1.0) = 0.0;
uniform vec3 skin[4];
uniform vec3 burnt[4];

varying vec4 modulate;

void vertex() {
	modulate = COLOR;
}

void fragment() {
	vec4 drawn = texture(TEXTURE, UV);
	for (int i = 0; i < 4; i++) {
		if (distance(drawn.rgb, skin[i]) < 0.01) {
			drawn.rgb = mix(skin[i], burnt[i], burn);
			break;
		}
	}
	COLOR = drawn * modulate;
}
