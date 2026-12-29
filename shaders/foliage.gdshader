shader_type spatial;
render_mode cull_disabled, depth_prepass_alpha, diffuse_burley;
uniform sampler2D albedo_map : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D normal_map : hint_normal, filter_linear_mipmap_anisotropic, repeat_disable;
uniform float sway = 0.05;
uniform float translucency = 0.55;
uniform vec3 player_pos = vec3(0.0);
uniform float brush = 0.0;
varying float vary;
varying float weight;

void vertex() {
	vec3 origin = MODEL_MATRIX[3].xyz;
	vec3 world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	weight = COLOR.r;
	vary = fract(sin(dot(origin.xz, vec2(12.98, 78.23))) * 4375.85);
	float gust = 0.6 + 0.4 * sin(TIME * 0.35 + origin.x * 0.05);
	vec3 move = vec3(sin(TIME * 1.1 + world.x * 0.6 + vary * 6.0), sin(TIME * 2.3 + world.z * 1.7) * 0.35, cos(TIME * 0.9 + world.z * 0.5));
	world += move * sway * weight * gust;
	vec2 away = world.xz - player_pos.xz;
	float near = brush * (1.0 - smoothstep(0.2, 1.1, length(away))) * weight * step(world.y, player_pos.y + 1.4);
	world.xz += normalize(away + 0.001) * near * 0.45;
	world.y -= near * 0.25;
	VERTEX = (inverse(MODEL_MATRIX) * vec4(world, 1.0)).xyz;
}

void fragment() {
	vec4 t = texture(albedo_map, UV);
	vec3 c = t.rgb * mix(vec3(0.72, 0.82, 0.6), vec3(1.2, 1.1, 0.8), vary);
	c *= mix(0.6, 1.0, smoothstep(0.0, 0.55, weight));
	ALBEDO = c;
	ALPHA = t.a;
	ALPHA_SCISSOR_THRESHOLD = 0.42;
	NORMAL_MAP = texture(normal_map, UV).rgb;
	NORMAL_MAP_DEPTH = 0.8;
	ROUGHNESS = 0.52;
	SPECULAR = 0.18;
	BACKLIGHT = c * vec3(1.0, 1.15, 0.45) * translucency;
}
