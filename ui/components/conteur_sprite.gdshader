// Storyteller gear layer (E16-12): swaps the three key colours of the art (see docs/ART_CONTEUR.md)
// for the rarity ramp, and draws the forge glow around the opaque pixels.
shader_type canvas_item;

uniform vec4 dark : source_color;
uniform vec4 mid : source_color;
uniform vec4 light : source_color;
uniform vec4 glow : source_color = vec4(0.0);

const vec3 KEY_DARK = vec3(0.498, 0.0, 0.498);
const vec3 KEY_MID = vec3(0.749, 0.0, 0.749);
const vec3 KEY_LIGHT = vec3(1.0, 0.0, 1.0);
const float TOLERANCE = 0.02;

void fragment() {
	vec4 pixel = texture(TEXTURE, UV);
	if (pixel.a > 0.5) {
		if (distance(pixel.rgb, KEY_DARK) < TOLERANCE) {
			pixel.rgb = dark.rgb;
		} else if (distance(pixel.rgb, KEY_MID) < TOLERANCE) {
			pixel.rgb = mid.rgb;
		} else if (distance(pixel.rgb, KEY_LIGHT) < TOLERANCE) {
			pixel.rgb = light.rgb;
		}
	} else if (glow.a > 0.0) {
		vec2 step_x = vec2(TEXTURE_PIXEL_SIZE.x, 0.0);
		vec2 step_y = vec2(0.0, TEXTURE_PIXEL_SIZE.y);
		float near = max(max(texture(TEXTURE, UV + step_x).a, texture(TEXTURE, UV - step_x).a),
				max(texture(TEXTURE, UV + step_y).a, texture(TEXTURE, UV - step_y).a));
		if (near > 0.5) {
			pixel = glow;
		}
	}
	COLOR = pixel;
}
