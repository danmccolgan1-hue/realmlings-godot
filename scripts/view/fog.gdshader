// Fog of war (web: game.js renderFog): the mask is white where the land is explored (plus a band of sea along its
// coasts); everything else is dark blue with soft clouds drawn on it.
shader_type canvas_item;

uniform vec2 origin;
uniform float ms;
const vec3 FOG = vec3(0.184, 0.231, 0.333);

varying vec2 wpos;

void vertex() {
	wpos = origin + VERTEX / ms;
}

float hash(vec2 g) {
	float h = sin(g.x * 12.9898 + g.y * 78.233) * 43758.5453;
	return h - floor(h);
}

// a cloud: five puffs merged into one shape
bool in_cloud(vec2 p, vec2 c, float r, float dy) {
	vec3 puffs[5] = vec3[](vec3(0.0, 0.0, 1.0), vec3(-1.1, 0.35, 0.72), vec3(1.1, 0.3, 0.78), vec3(-0.45, -0.55, 0.75), vec3(0.55, -0.5, 0.82));
	for (int i = 0; i < 5; i++) {
		if (distance(p, c + vec2(puffs[i].x * r, puffs[i].y * r + dy)) < puffs[i].z * r) return true;
	}
	return false;
}

uniform sampler2D cloud_big : filter_nearest;
uniform sampler2D cloud_small : filter_nearest;
uniform float cloud_px = 2.0;   // world units per cloud pixel
uniform bool has_clouds = false;

// 4x4 Bayer threshold: the fog's edge is dithered in chunky pixels like the rest of the art
float bayer(vec2 p) {
	int x = int(mod(p.x, 4.0));
	int y = int(mod(p.y, 4.0));
	int m[16] = int[](0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5);
	return (float(m[y * 4 + x]) + 0.5) / 16.0;
}

void fragment() {
	// the mask is coarse: average a few taps around the spot so its edge is soft, not stepped
	vec2 pix = floor(wpos / cloud_px);              // this spot's art pixel
	vec2 uv = ((pix + 0.5) * cloud_px - origin) * ms * TEXTURE_PIXEL_SIZE;
	float m = 0.0;
	for (int i = -2; i <= 2; i++) for (int j = -2; j <= 2; j++) {
		m += texture(TEXTURE, uv + vec2(float(i), float(j)) * TEXTURE_PIXEL_SIZE * 0.9).r;
	}
	m /= 25.0;
	vec3 col = FOG;
	vec2 wp = (pix + 0.5) * cloud_px;
	float step_ = 360.0;
	vec2 cell = floor(wp / step_);
	for (int i = -1; i <= 1; i++) for (int j = -1; j <= 1; j++) {
		vec2 g = (cell + vec2(float(i), float(j))) * step_;
		float f = hash(g);
		float f2 = mod(f * 7.31, 1.0);
		float f3 = mod(f * 13.7, 1.0);
		vec2 c = g + vec2(f, f2) * step_ * 0.6;
		if (has_clouds) {   // 0.19.7: the pixel-art clouds
			bool big = f3 > 0.4;
			vec2 sz = big ? vec2(textureSize(cloud_big, 0)) : vec2(textureSize(cloud_small, 0));
			vec2 lp = floor((wp - c) / cloud_px) + sz * 0.5;
			if (lp.x >= 0.0 && lp.y >= 0.0 && lp.x < sz.x && lp.y < sz.y) {
				vec4 cc = big ? texture(cloud_big, (lp + 0.5) / sz) : texture(cloud_small, (lp + 0.5) / sz);
				col = mix(col, cc.rgb, cc.a * 0.85);
			}
		} else {
			float r = 60.0 + f3 * 40.0;
			if (in_cloud(wpos, c, r, r * 0.35)) col = mix(col, vec3(12.0, 18.0, 36.0) / 255.0, 0.22);
			if (in_cloud(wpos, c, r, 0.0)) col = mix(col, vec3(196.0, 210.0, 232.0) / 255.0, 0.20);
			if (distance(wpos, c + vec2(-r * 0.35, -r * 0.45)) < r * 0.55) col = mix(col, vec3(236.0, 242.0, 252.0) / 255.0, 0.14);
		}
	}
	float a = 1.0 - smoothstep(0.15, 0.85, m);
	if (has_clouds) {
		a = a > bayer(pix) ? 1.0 : 0.0;
	}
	COLOR = vec4(col, a);
}
