// 0.19.7 pixel art: the land in its terrain's ground texture. The baked terrain image (soft blends between
// provinces, its variants' colors and the shading patches) says which terrain each spot is closest to; where two meet
// they are dithered in chunky pixels. The texture is tinted by how the spot's color differs from that terrain's own,
// so a golden Drylands or a dark Fae Forest keep their colors.
shader_type canvas_item;

uniform sampler2D t0 : filter_nearest, repeat_enable;   // grassland
uniform sampler2D t1 : filter_nearest, repeat_enable;   // forest
uniform sampler2D t2 : filter_nearest, repeat_enable;   // desert
uniform sampler2D t3 : filter_nearest, repeat_enable;   // swamp
uniform vec3 c0; uniform vec3 c1; uniform vec3 c2; uniform vec3 c3;   // their colors on the baked image
uniform vec3 m0; uniform vec3 m1; uniform vec3 m2; uniform vec3 m3;   // each texture's average color
uniform float px = 2.0;
uniform vec4 at;     // the baked image's rectangle in the world (x, y, w, h)

varying vec2 wpos;

void vertex() {
	wpos = VERTEX;
}

float bayer(vec2 p) {
	int x = int(mod(p.x, 4.0));
	int y = int(mod(p.y, 4.0));
	int m[16] = int[](0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5);
	return (float(m[y * 4 + x]) + 0.5) / 16.0;
}

vec3 tex(int i, vec2 p) {
	vec2 uv = (p + 0.5) / 64.0;
	if (i == 0) return texture(t0, uv).rgb;
	if (i == 1) return texture(t1, uv).rgb;
	if (i == 2) return texture(t2, uv).rgb;
	return texture(t3, uv).rgb;
}

void fragment() {
	vec2 p = floor(wpos / px);
	vec3 C = texture(TEXTURE, ((p + 0.5) * px - at.xy) / at.zw).rgb;
	vec3 cs[4] = vec3[](c0, c1, c2, c3);
	vec3 ms[4] = vec3[](m0, m1, m2, m3);
	int a = 0; int b = 1;
	float da = 9.0; float db = 9.0;
	for (int i = 0; i < 4; i++) {
		float d = distance(C, cs[i]);
		if (d < da) { db = da; b = a; da = d; a = i; }
		else if (d < db) { db = d; b = i; }
	}
	int pick = (da / max(da + db, 1e-4) > 0.5 + (bayer(p) - 0.5) * 0.36) ? b : a;
	vec3 t = tex(pick, p);
	// the texture, tinted by how this spot's color differs from its terrain's
	vec3 tint = C / max(cs[pick], vec3(0.05));
	COLOR = vec4(clamp(t * tint, 0.0, 1.0), COLOR.a);
}
