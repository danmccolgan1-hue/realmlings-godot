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

void fragment() {
	vec2 p = floor(wpos / px);
	vec3 t = texture(tile, (p + 0.5) / vec2(textureSize(tile, 0))).rgb;
	COLOR = vec4(clamp(t * COLOR.rgb / max(base, vec3(0.05)), 0.0, 1.0), COLOR.a);
}
