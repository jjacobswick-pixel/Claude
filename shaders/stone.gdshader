// Weathered masonry. Projected from three sides, so no model needs unwrapping. Moss settles on ledges.
shader_type spatial;
uniform sampler2D albedo_map : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_map : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D moss_map : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D vary_map : source_color, filter_linear_mipmap, repeat_enable;
uniform float scale = 0.33;
uniform float moss_amount = 0.6;
uniform vec3 stone_tint : source_color = vec3(1.0);
varying vec3 world;
varying vec3 wn;
varying float block_tint;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize(transpose(inverse(mat3(MODEL_MATRIX))) * NORMAL);
	block_tint = fract(sin(dot(MODEL_MATRIX[3].xyz, vec3(12.98, 78.23, 37.7))) * 4375.85);
}

vec3 tri(sampler2D m, vec3 p, vec3 w) {
	return texture(m, p.zy).rgb * w.x + texture(m, p.xz).rgb * w.y + texture(m, vec2(p.x, -p.y)).rgb * w.z;
}

void fragment() {
	vec3 g = normalize(wn);
	vec3 w = pow(abs(g), vec3(5.0)); w /= w.x + w.y + w.z;
	vec3 p = world * scale + vec3(block_tint * 3.0);
	vec3 a = tri(albedo_map, p, w) * mix(0.72, 1.12, block_tint);
	vec2 nx = texture(normal_map, p.zy).xy * 2.0 - 1.0;
	vec2 ny = texture(normal_map, p.xz).xy * 2.0 - 1.0;
	vec2 nz = texture(normal_map, vec2(p.x, -p.y)).xy * 2.0 - 1.0;
	vec3 bump = vec3(0.0, nx.y, nx.x) * w.x + vec3(ny.x, 0.0, ny.y) * w.y + vec3(nz.x, nz.y, 0.0) * w.z;
	vec3 n = normalize(g + bump * 0.9);
	float patches = 0.28 + texture(vary_map, world.xz * 0.06 + world.y * 0.04).r * 2.2;
	float m = smoothstep(0.35, 0.8, n.y * 0.75 + (patches - 0.4) * 1.5 + 0.18) * moss_amount;
	m = max(m, smoothstep(0.9, 0.0, world.y) * moss_amount * 0.7 * smoothstep(0.3, 0.5, patches));
	vec3 mossy = tri(moss_map, world * 0.8, w);
	ALBEDO = mix(a * stone_tint * 1.55, mossy, m);
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	ROUGHNESS = mix(0.82, 0.95, m);
	SPECULAR = 0.3;
}
