shader_type canvas_item;
// The character select's background (docs/specs/menus.md#character-select): a fire glow
// behind a chain-link fence, light rays from the middle, rising embers, a dark title band with
// a hot line under it and a darker strip behind the grid. Worked out per game pixel (480×270)
// so it stays pixel-crisp. Presentation only: TIME moves the embers and rays.

uniform vec4 deep : source_color = vec4(0.067, 0.043, 0.086, 1.0);
uniform vec4 mid : source_color = vec4(0.365, 0.153, 0.365, 1.0);   // #5d275d
uniform vec4 hot : source_color = vec4(0.694, 0.243, 0.325, 1.0);   // #b13e53
uniform vec4 core : source_color = vec4(0.937, 0.490, 0.341, 1.0);  // #ef7d57
uniform vec4 spark : source_color = vec4(1.0, 0.804, 0.459, 1.0);   // #ffcd75
uniform vec2 glow_center = vec2(240.0, 96.0);
uniform float title_bottom = 27.0;
uniform float grid_top = 178.0;

const vec2 RES = vec2(480.0, 270.0);
const float FENCE = 14.0;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

// Bright specks drifting up through cells of `cell` px, `speed` px a second.
float embers(vec2 px, float cell, float speed, float seed) {
	vec2 p = px + vec2(0.0, TIME * speed);
	vec2 id = floor(p / cell);
	float r = hash(id + seed);
	if (r < 0.7) {
		return 0.0;
	}
	vec2 at = vec2(hash(id + seed + 1.3), hash(id + seed + 7.1)) * (cell - 4.0) + 2.0;
	at.x += sin(TIME * 1.3 + r * 40.0) * 2.0;
	float d = length(mod(p, cell) - at);
	float flicker = 0.6 + 0.4 * sin(TIME * 6.0 + r * 90.0);
	return (1.0 - smoothstep(0.4, 1.4, d)) * flicker;
}

void fragment() {
	vec2 px = floor(UV * RES) + 0.5;

	// The fire glow: hot in the middle, out to plum and almost black at the edges.
	float d = length((px - glow_center) / vec2(250.0, 165.0));
	vec3 col = mix(core.rgb, hot.rgb, smoothstep(0.0, 0.42, d));
	col = mix(col, mid.rgb, smoothstep(0.32, 0.78, d));
	col = mix(col, deep.rgb, smoothstep(0.7, 1.25, d));

	// Light rays turning slowly round the middle.
	vec2 from = px - glow_center;
	float angle = atan(from.y, from.x);
	float rays = pow(abs(sin(angle * 9.0 + TIME * 0.15)), 10.0);
	col += core.rgb * rays * 0.22 * (1.0 - smoothstep(0.1, 1.0, d));

	// The chain-link fence: diagonal wires, dark against the glow, lit on one side.
	float a = mod(px.x + px.y, FENCE);
	float b = mod(px.x - px.y, FENCE);
	float wire = (a < 1.0 || b < 1.0) ? 1.0 : 0.0;
	float lit = (a >= 1.0 && a < 2.0) ? 1.0 : 0.0;
	float fence = 1.0 - smoothstep(0.55, 1.15, d);
	col = mix(col, deep.rgb, wire * 0.55 * (0.4 + 0.6 * fence));
	col += spark.rgb * lit * 0.10 * fence;

	// Embers, two layers.
	float e = embers(px, 22.0, 18.0, 0.0) + embers(px, 31.0, 11.0, 5.0) * 0.7;
	col = mix(col, spark.rgb, clamp(e, 0.0, 1.0));

	// Vignette.
	vec2 v = (UV - 0.5) * vec2(1.5, 1.2);
	col *= 1.0 - 0.55 * smoothstep(0.45, 1.0, length(v));

	// The title band and its hot line.
	if (px.y < title_bottom) {
		col = mix(col, deep.rgb, 0.8);
	}
	float line = abs(px.y - title_bottom);
	float across = 1.0 - smoothstep(40.0, 260.0, abs(px.x - 240.0));
	if (line < 1.0) {
		col = mix(col, spark.rgb, 0.4 + 0.6 * across);
	} else if (line < 3.0) {
		col = mix(col, core.rgb, (0.2 + 0.6 * across) * (3.0 - line) / 2.0);
	}

	// Darker behind the grid, so the cards stand out.
	col = mix(col, deep.rgb, smoothstep(grid_top - 14.0, grid_top + 6.0, px.y) * 0.6);

	COLOR = vec4(col, 1.0);
}
