shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;

// Solid column body under the real chip meshes. Draws every coin layer as a
// band on the cylinder side, so no dark void shows through the pile.

uniform float coin_thick = 0.085;
uniform vec3 gold = vec3(0.83, 0.62, 0.20);
uniform vec3 red = vec3(0.68, 0.17, 0.16);
uniform vec3 blue = vec3(0.16, 0.42, 0.62);
uniform vec3 white = vec3(0.86, 0.87, 0.92);

varying vec3 world_pos;

float hash11(float p) {
	p = fract(p * 0.1031);
	p *= p + 33.33;
	p *= p + p;
	return fract(p);
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float layer = floor(world_pos.y / coin_thick);
	float f = fract(world_pos.y / coin_thick);

	// seam at the bottom and top of every coin, bright metal in the middle
	float seam = smoothstep(0.0, 0.12, f) * smoothstep(1.0, 0.88, f);

	float h = hash11(layer * 1.37 + floor(world_pos.x / 0.54) * 3.11 + floor(world_pos.z / 0.54) * 7.73);
	vec3 base = gold;
	if (h > 0.985) {
		base = white;
	} else if (h > 0.950) {
		base = blue;
	} else if (h > 0.870) {
		base = red;
	}
	base *= 0.80 + 0.28 * hash11(layer * 0.73 + 2.0);

	// notched, ridged edge texture around the coin
	float notch = step(0.42, fract(UV.x * 24.0 + layer * 0.17));
	base *= 0.93 + 0.09 * notch;

	// dark seam groove + warm rim highlight near the top bevel
	base *= mix(0.38, 1.0, seam);
	base += vec3(0.12, 0.09, 0.03) * smoothstep(0.72, 0.94, f);

	ALBEDO = base;
	METALLIC = 0.42;
	ROUGHNESS = 0.44;
}
