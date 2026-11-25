shader_type canvas_item;
// A player's big portrait on the character select (docs/specs/menus.md#character-select): the
// cut-out person with a glowing rim in the player's color, flashing white on lock-in, or a flat
// shape (not chosen yet). Presentation only.

uniform vec4 rim : source_color = vec4(1.0);
// Rim width, in texture pixels.
uniform float rim_width = 5.0;
// 0..1: how white the person is (the lock-in flash).
uniform float flash = 0.0;
// 1 = drawn as a flat `flat_color` shape.
uniform float flat_shape = 0.0;
uniform vec4 flat_color : source_color = vec4(0.0, 0.0, 0.0, 1.0);
// The bottom fades out from this far down (0..1).
uniform float fade_from = 0.72;
// Below `side_fade_from` (0..1 down), the left and right edges fade out over `side_fade` (0..1
// across): the art's frame cuts the shoulders off there in a straight line.
uniform float side_fade_from = 0.42;
uniform float side_fade = 0.16;

void fragment() {
	vec4 c = texture(TEXTURE, UV);
	float outer = 0.0;
	float inner = 0.0;
	for (int i = 0; i < 16; i++) {
		float a = float(i) * TAU / 16.0;
		vec2 dir = vec2(cos(a), sin(a)) * TEXTURE_PIXEL_SIZE;
		outer = max(outer, texture(TEXTURE, UV + dir * rim_width).a);
		inner = max(inner, texture(TEXTURE, UV + dir * rim_width * 0.45).a);
	}
	vec3 body = mix(c.rgb, flat_color.rgb, flat_shape);
	body = mix(body, vec3(1.0), flash);
	// A hard bright edge right at the outline, a softer glow beyond it.
	vec4 glow = vec4(mix(rim.rgb, vec3(1.0), inner * 0.6), max(inner, outer * 0.55) * rim.a);
	vec4 result = mix(glow, vec4(body, 1.0), c.a);
	result.a *= 1.0 - smoothstep(fade_from, 1.0, UV.y);
	float side = min(UV.x, 1.0 - UV.x);
	result.a *= mix(1.0, smoothstep(0.0, side_fade, side), smoothstep(side_fade_from, 0.75, UV.y));
	COLOR = result;
}
