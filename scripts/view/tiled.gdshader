// 0.19.7 pixel art: whatever a layer draws is painted with a ground texture (assets/art/ground/common/), tinted by
// how its color differs from the texture's own (base): the sea and lakes in their water, the shallows in theirs.
// Ink edges and foam come out dark and bright versions of the texture.
shader_type canvas_item;

uniform sampler2D tile : filter_nearest, repeat_enable;
uniform vec3 base = vec3(0.5);
uniform float px = 2.0;          // world units per texture pixel

varying vec2 wpos;

void vertex() {
	wpos = VERTEX;
}

float h21(vec2 q) { return fract(sin(dot(q, vec2(127.1, 311.7))) * 43758.5453); }

float bayer(vec2 p) {
	int x = int(mod(p.x, 4.0));
	int y = int(mod(p.y, 4.0));
	int m[16] = int[](0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5);
	return (float(m[y * 4 + x]) + 0.5) / 16.0;
}

// 0.19.7: patches of the texture from random offsets, their edges dithered together, so the repeat doesn't show
vec2 bomb(vec2 p, float S) {
	vec2 cell = floor(p / S);
	vec2 f = fract(p / S);
	vec2 o = vec2(h21(cell), h21(cell + 17.0)) * 64.0;
	vec2 e = min(f, 1.0 - f) * S;
	float b = bayer(p);
	if (e.x < 5.0 && b > e.x / 5.0) { vec2 c2 = cell + vec2(f.x < 0.5 ? -1.0 : 1.0, 0.0); o = vec2(h21(c2), h21(c2 + 17.0)) * 64.0; }
	else if (e.y < 5.0 && b > e.y / 5.0) { vec2 c2 = cell + vec2(0.0, f.y < 0.5 ? -1.0 : 1.0); o = vec2(h21(c2), h21(c2 + 17.0)) * 64.0; }
	return p + floor(o);
}

void fragment() {
	vec2 p = floor(wpos / px);
	vec2 ts = vec2(textureSize(tile, 0));
	vec3 t = texture(tile, (bomb(p, ts.x * 0.7) + 0.5) / ts).rgb;
	COLOR = vec4(clamp(t * COLOR.rgb / max(base, vec3(0.05)), 0.0, 1.0), COLOR.a);
}
