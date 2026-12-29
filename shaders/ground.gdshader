shader_type spatial;
uniform sampler2D litter : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D litter_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D soil : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D soil_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D moss : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D moss_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D vary_map : source_color, filter_linear_mipmap, repeat_enable;
varying vec3 pos;
void vertex() { pos = VERTEX; }
void fragment() {
	vec2 uv = pos.xz * 0.36;
	float detail = texture(vary_map, pos.xz * 0.11).r * 1.6;
	float path = smoothstep(0.25, 0.75, COLOR.r + (detail - 0.45) * 0.9);
	float mossy = smoothstep(0.35, 0.75, COLOR.g + (texture(vary_map, pos.zx * 0.23).g - 0.16) * 2.0);
	vec3 a = texture(litter, uv).rgb;
	vec3 n = texture(litter_n, uv).rgb;
	a = mix(a, texture(moss, uv * 1.5).rgb, mossy); n = mix(n, texture(moss_n, uv * 1.5).rgb, mossy);
	a = mix(a, texture(soil, uv * 0.8).rgb * 1.1, path * 0.85); n = mix(n, texture(soil_n, uv * 0.8).rgb, path * 0.85);
	float wet = smoothstep(0.62, 0.85, texture(vary_map, pos.xz * 0.045 + 0.3).g * 2.6) * path;
	a *= 0.75 + texture(vary_map, pos.xz * 0.027).g * 2.4;
	ALBEDO = a * mix(1.0, 0.5, wet);
	NORMAL_MAP = mix(n, vec3(0.5, 0.5, 1.0), wet * 0.8);
	ROUGHNESS = mix(0.92, 0.18, wet);
	SPECULAR = mix(0.25, 0.5, wet);
}
