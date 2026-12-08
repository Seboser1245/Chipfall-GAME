shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

// Painted roulette wheel face: 37 pockets, alternating red/black, green zero,
// gold separators and hub. UV on a CylinderMesh cap is a centred disc.

uniform vec3 wheel_red = vec3(0.62, 0.10, 0.10);
uniform vec3 wheel_black = vec3(0.035, 0.035, 0.045);
uniform vec3 wheel_green = vec3(0.07, 0.45, 0.18);
uniform vec3 wheel_gold = vec3(0.90, 0.70, 0.30);

void fragment() {
	vec2 p = UV - vec2(0.5);
	float r = length(p) * 2.0;
	float ang = atan(p.y, p.x);
	float t = (ang + PI) / TAU;

	float seg_f = t * 37.0;
	float seg = floor(seg_f);
	float edge = fract(seg_f);

	vec3 base = mod(seg, 2.0) < 1.0 ? wheel_red : wheel_black;
	if (seg < 1.0) {
		base = wheel_green;
	}

	// gold pocket separators
	base = mix(base, wheel_gold, step(edge, 0.035));
	base = mix(base, wheel_gold, step(0.965, edge));

	// outer rim and centre hub
	base = mix(base, wheel_gold, step(0.93, r));
	base = mix(base, wheel_gold, step(r, 0.17));

	ALBEDO = base;
	METALLIC = 0.35;
	ROUGHNESS = 0.48;
}
