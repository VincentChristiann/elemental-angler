shader_type canvas_item;
// Moving water drawn over the sea tiles: swells, crests, whitecaps, rain rings
// and surf. Everything snaps to whole world pixels so it stays pixel art.

uniform sampler2D mask : filter_linear, repeat_disable;  // r: open water, g: distance to land / 6 tiles
uniform vec2 map_size;
uniform float rough = 0.25;   // 0 glassy .. 1 storm
uniform float phase = 0.0;    // wave time, advances faster in a gale
uniform float rain = 0.0;     // 0 none .. 1 downpour
uniform vec4 foam_color : source_color = vec4(0.88, 0.95, 1.0, 1.0);
uniform vec4 crest_color : source_color = vec4(0.45, 0.68, 0.95, 1.0);
uniform vec4 trough_color : source_color = vec4(0.03, 0.08, 0.2, 1.0);

varying vec2 world;

void vertex() {
	world = VERTEX;
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x),
			mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

// Height of the swell, -1 .. 1. Long rollers running towards the south-east,
// broken up by noise so the crests are never ruler straight.
float swell(vec2 p) {
	float bend = noise(p / 46.0 + vec2(phase * 0.11, 0.0)) * 5.0;
	float a = sin(dot(p, vec2(0.035, 0.105)) - phase * 2.1 + bend);
	float b = sin(dot(p, vec2(-0.062, 0.071)) - phase * 1.5 + bend * 1.7);
	float c = sin(dot(p, vec2(0.14, 0.19)) - phase * 3.2 + bend * 2.3);
	return a * 0.55 + b * 0.3 + c * 0.15;
}

void fragment() {
	vec2 p = floor(world);
	vec4 m = texture(mask, (p + 0.5) / map_size);
	float water = smoothstep(0.62, 0.9, m.r);
	float shore = m.g * 6.0;  // tiles from land
	vec4 col = vec4(0.0);
	if (water > 0.0) {
		float h = swell(p);
		float above = swell(p - vec2(0.0, 3.0 + rough * 3.0));
		// Shaded backs and lit fronts give the swell its height.
		float dark = smoothstep(0.0, -0.75, h) * (0.1 + 0.45 * rough);
		float lit = smoothstep(0.15, 0.85, h) * (0.06 + 0.3 * rough);
		col = vec4(trough_color.rgb, floor(dark * 6.0) / 6.0);
		if (lit > 0.02) {
			col = vec4(crest_color.rgb, floor(lit * 8.0) / 8.0);
		}
		// The lip of each roller, broken into dashes.
		float line = 0.62 - rough * 0.18;
		float ragged = noise(p / vec2(7.0, 3.0) + vec2(phase * 0.6, 0.0));
		if (h > line && above <= line && ragged > 0.42 - rough * 0.12) {
			col = vec4(mix(crest_color.rgb, foam_color.rgb, 0.35 + rough * 0.65), 0.45 + 0.45 * rough);
		}
		// Whitecaps tumbling off the biggest waves.
		float cap = noise(p / vec2(9.0, 5.0) - vec2(phase * 0.9, phase * 0.3));
		if (rough > 0.45 && h > 0.55 && cap > 0.86 - rough * 0.22 && hash(p + floor(phase * 6.0)) > 0.28) {
			col = vec4(foam_color.rgb, 0.92);
		}
	}
	// Surf: a band that washes in and out where the sea meets the land.
	float wash = 0.5 + 0.5 * sin(phase * 2.4 - (p.x + p.y) * 0.02 + noise(p / 24.0) * 4.0);
	float reach = 0.62 + wash * (0.18 + rough * 0.75);
	if (m.r > 0.55 && shore > 0.45 && shore < reach) {
		float lace = hash(floor(p / 2.0) + floor(phase * 3.0) * 0.37);
		if (shore > reach - 0.16 || lace > 0.78 - rough * 0.3) {
			col = vec4(foam_color.rgb, (0.35 + 0.55 * rough) * water + 0.3 * (1.0 - water));
		}
	}
	// Rain hitting the water.
	if (rain > 0.0 && water > 0.5) {
		vec2 cell = floor(p / 14.0);
		float seed = hash(cell);
		float t = fract(TIME * (1.3 + seed) + seed * 7.0);
		vec2 centre = cell * 14.0 + 3.0 + floor(vec2(hash(cell + floor(TIME * (1.3 + seed) + seed * 7.0)),
				hash(cell.yx - floor(TIME * (1.3 + seed) + seed * 7.0))) * 8.0);
		float d = length((p - centre) * vec2(1.0, 1.8));
		if (t < 0.5 && abs(d - t * 9.0) < 0.8 && hash(cell * 3.1) < rain) {
			col = vec4(foam_color.rgb, 0.55 * (1.0 - t * 2.0));
		}
	}
	COLOR = col;
}
