shader_type spatial;
// Field/hero chip shader. One pass per chip: baked albedo + normal, the
// MultiMesh instance tint, a warm self-glow that lifts the black faces, and a
// fresnel gold rim that reads as the chip outline without a second geometry pass.
render_mode cull_back;

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform bool has_albedo = false;
uniform vec4 albedo_color : source_color = vec4(1.0);
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap, repeat_enable;
uniform bool has_normal = false;
uniform float metallic = 0.0;
uniform float roughness = 0.42;
uniform float glow = 0.045;
uniform bool vertex_tint = true;

void fragment() {
	vec3 tint = vertex_tint ? COLOR.rgb : vec3(1.0);
	vec3 base = albedo_color.rgb * tint;
	if (has_albedo) {
		vec3 tex = texture(albedo_tex, UV).rgb;
		base = mix(base * 0.72, base * 1.18 + vec3(0.12), tex.r);
	}
	ALBEDO = base;
	METALLIC = metallic;
	ROUGHNESS = roughness;
	if (has_normal) {
		NORMAL_MAP = texture(normal_tex, UV).rgb;
		NORMAL_MAP_DEPTH = 1.0;
	}
	EMISSION = tint * glow;
}
