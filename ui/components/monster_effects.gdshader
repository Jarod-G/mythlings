// Combat effects of one monster (E8-3): Hollow darkening, synergy pulse, hit flash and KO
// dissolve. One pass, no screen read, so it stays cheap on the Mobile renderer.
shader_type canvas_item;

// 0 to 1: how white the monster is.
uniform float flash : hint_range(0.0, 1.0) = 0.0;
// 0 to 1: how much of the monster has vanished.
uniform float dissolve : hint_range(0.0, 1.0) = 0.0;
// Whether the monster pulses with its synergy. TIME keeps all of them in step.
uniform bool glow = false;
uniform bool hollow = false;
uniform vec3 glow_color : source_color;
uniform vec3 hollow_color : source_color;
uniform vec3 edge_color : source_color;

const float PULSE_SPEED = 4.0;
const float GLOW_STRENGTH = 0.45;
// Side of a dissolving block, in sprite pixels.
const float BLOCK = 2.0;
const float EDGE = 0.12;

varying vec2 local;

void vertex() {
	local = VERTEX;
}

float noise(vec2 cell) {
	return fract(sin(dot(cell, vec2(12.9898, 78.233))) * 43758.5453);
}

void fragment() {
	if (hollow) {
		float grey = dot(COLOR.rgb, vec3(0.299, 0.587, 0.114));
		COLOR.rgb = mix(vec3(grey), hollow_color, 0.5) * (0.75 + grey * 0.5);
	}
	if (glow) {
		float pulse = 0.5 + 0.5 * sin(TIME * PULSE_SPEED);
		COLOR.rgb = mix(COLOR.rgb, glow_color, pulse * GLOW_STRENGTH);
	}
	COLOR.rgb = mix(COLOR.rgb, vec3(1.0), flash);
	if (dissolve > 0.0) {
		float value = noise(floor(local / BLOCK));
		if (value < dissolve) {
			COLOR.a = 0.0;
		} else if (value < dissolve + EDGE) {
			COLOR.rgb = edge_color;
		}
	}
}
