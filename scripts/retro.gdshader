shader_type canvas_item;
uniform sampler2D screen : hint_screen_texture, filter_nearest;
uniform float pixel = 3.0;
uniform float levels = 20.0;

void fragment() {
	vec2 cell = floor(FRAGCOORD.xy / pixel);
	vec2 uv = (cell + 0.5) * pixel * SCREEN_PIXEL_SIZE;
	vec3 c = textureLod(screen, uv, 0.0).rgb;
	// 4x4 ordered dither, then reduce the colour depth.
	vec2 p = mod(cell, 4.0);
	float a = mod(2.0 * mod(p.x, 2.0) + 3.0 * mod(p.y, 2.0), 4.0);
	float b = mod(2.0 * floor(p.x / 2.0) + 3.0 * floor(p.y / 2.0), 4.0);
	float dither = (4.0 * a + b) / 16.0 - 0.5;
	c = floor(c * levels + dither + 0.5) / levels;
	float grey = dot(c, vec3(0.3, 0.59, 0.11));
	c = mix(vec3(grey), c, 0.75) * vec3(1.06, 0.97, 0.86);
	float edge = distance(UV, vec2(0.5));
	c *= 1.0 - smoothstep(0.25, 0.75, edge) * 0.85;
	COLOR = vec4(c, 1.0);
}
