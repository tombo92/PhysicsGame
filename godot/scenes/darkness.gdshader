shader_type canvas_item;
// Chapter 7: the world is dark ink. Light comes from Bob, lamps, awake
// receivers and the beams; everything else is dimmed by `darkness`.
// All positions are in the WorldView's local pixels.

uniform float darkness = 0.6;
uniform vec4 world_rect = vec4(0.0);  // x0, y0, x1, y1
uniform int n_lights = 0;
uniform vec3 lights[16];  // x, y, radius
uniform int n_segs = 0;
uniform vec4 segs[32];  // ax, ay, bx, by
uniform float seg_radius = 36.0;

varying vec2 local;

void vertex() {
	local = VERTEX;
}

void fragment() {
	if (local.x < world_rect.x || local.y < world_rect.y || local.x > world_rect.z || local.y > world_rect.w) {
		COLOR = vec4(0.0);
	} else {
		float light = 0.0;
		for (int i = 0; i < 16; i++) {
			if (i >= n_lights) {
				break;
			}
			float d = distance(local, lights[i].xy);
			light += 1.0 - smoothstep(lights[i].z * 0.25, lights[i].z, d);
		}
		for (int i = 0; i < 32; i++) {
			if (i >= n_segs) {
				break;
			}
			vec2 a = segs[i].xy;
			vec2 ab = segs[i].zw - a;
			float h = clamp(dot(local - a, ab) / max(dot(ab, ab), 1e-4), 0.0, 1.0);
			float d = distance(local, a + ab * h);
			light += 0.85 * (1.0 - smoothstep(4.0, seg_radius, d));
		}
		COLOR = vec4(0.012, 0.016, 0.04, darkness * (1.0 - clamp(light, 0.0, 1.0)));
	}
}
