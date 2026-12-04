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
uniform vec3 cdeath = vec3(0.227, 0.227, 0.243);   // Death Mountain's ash on the baked image (2026-12-04)
uniform float px = 0.6667;   // world units per texture pixel (2026-12-04: 3x finer, to match the units' pixels)
uniform float tsize = 192.0;   // the textures' size in pixels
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

float h21(vec2 q) { return fract(sin(dot(q, vec2(127.1, 311.7))) * 43758.5453); }

// 0.19.7: break the texture's repeat. The ground is cut into patches 80 world units across, each showing the
// texture from its own random offset; near a patch's edge the neighbour's offset is dithered in, so no seam shows.
vec2 bomb(vec2 p) {
	float pc = 80.0 / px;                        // a patch, in texture pixels
	float rim = 12.0 / px;                        // its dithered rim
	vec2 cell = floor(p / pc);
	vec2 f = fract(p / pc);
	vec2 o = vec2(h21(cell), h21(cell + 17.0)) * tsize;
	vec2 e = min(f, 1.0 - f) * pc;               // texture pixels to the patch's nearest edge, per axis
	float b = bayer(p);
	if (e.x < rim && b > e.x / rim) o = vec2(h21(cell + vec2(f.x < 0.5 ? -1.0 : 1.0, 0.0)), h21(cell + vec2(f.x < 0.5 ? -1.0 : 1.0, 0.0) + 17.0)) * tsize;
	else if (e.y < rim && b > e.y / rim) o = vec2(h21(cell + vec2(0.0, f.y < 0.5 ? -1.0 : 1.0)), h21(cell + vec2(0.0, f.y < 0.5 ? -1.0 : 1.0) + 17.0)) * tsize;
	return p + floor(o);
}

// slow light and dark patches across the land (in a few dithered steps)
float shade(vec2 p) {
	vec2 q = p * px / 180.0;
	vec2 i = floor(q);
	vec2 f = q - i;
	f = f * f * (3.0 - 2.0 * f);
	float n = mix(mix(h21(i), h21(i + vec2(1, 0)), f.x), mix(h21(i + vec2(0, 1)), h21(i + vec2(1, 1)), f.x), f.y);
	float lv = floor(n * 3.0 + bayer(p) * 0.99) / 3.0;   // 0, 1/3, 2/3, 1
	return 0.93 + lv * 0.12;
}

vec3 tex(int i, vec2 p) {
	vec2 uv = (bomb(p) + 0.5) / tsize;
	if (i == 0) return texture(t0, uv).rgb;
	if (i == 1) return texture(t1, uv).rgb;
	if (i == 2) return texture(t2, uv).rgb;
	return texture(t3, uv).rgb;
}

void fragment() {
	vec2 p = floor(wpos / px);
	// the baked image read smoothly (the map draws with nearest filtering, which left its texels as blocks that the
	// terrain choice turned into a checkerboard once the pixels got finer; 2026-12-04). Inline: some renderers
	// refuse TEXTURE passed to a function.
	vec2 bsz = vec2(textureSize(TEXTURE, 0));
	vec2 bq = ((p + 0.5) * px - at.xy) / at.zw * bsz - 0.5;
	vec2 bi = floor(bq);
	vec2 bf = bq - bi;
	vec3 C = mix(mix(texture(TEXTURE, (bi + vec2(0.5, 0.5)) / bsz).rgb, texture(TEXTURE, (bi + vec2(1.5, 0.5)) / bsz).rgb, bf.x),
		mix(texture(TEXTURE, (bi + vec2(0.5, 1.5)) / bsz).rgb, texture(TEXTURE, (bi + vec2(1.5, 1.5)) / bsz).rgb, bf.x), bf.y);
	vec3 cs[4] = vec3[](c0, c1, c2, c3);
	vec3 ms[4] = vec3[](m0, m1, m2, m3);
	int a = 0; int b = 1;
	float da = 9.0; float db = 9.0;
	for (int i = 0; i < 4; i++) {
		float d = distance(normalize(C + 0.001), normalize(cs[i]));   // (by hue, not brightness: a darker shading patch stays its own terrain)
		if (d < da) { db = da; b = a; da = d; a = i; }
		else if (d < db) { db = d; b = i; }
	}
	int pick = (da / max(da + db, 1e-4) > 0.5 + (bayer(p) - 0.5) * 0.36) ? b : a;
	// Death Mountain: the desert's sand in dark greys and black, dithered into its neighbours at the edge
	float dd = distance(C, cdeath);
	float dn = distance(C, cs[a]);
	if (dd / max(dd + dn, 1e-4) < 0.5 + (bayer(p) - 0.5) * 0.36) {
		float l = dot(tex(2, p), vec3(0.299, 0.587, 0.114));
		vec3 ash = mix(vec3(0.06, 0.06, 0.07), vec3(0.30, 0.30, 0.32), clamp((l - 0.55) * 2.2, 0.0, 1.0));
		COLOR = vec4(clamp(ash * shade(p) * (C.r / cdeath.r * 0.5 + 0.5), 0.0, 1.0), COLOR.a);
	} else {
		vec3 t = tex(pick, p);
		// the texture, tinted by how this spot's color differs from its terrain's
		vec3 tint = C / max(cs[pick], vec3(0.05));
		COLOR = vec4(clamp(t * tint * shade(p), 0.0, 1.0), COLOR.a);
	}
}
