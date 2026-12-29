// The painted-cel look: enemies, the inventory, and alien gun parts.
shader_type spatial;
render_mode specular_disabled;
uniform vec4 tint : source_color = vec4(1.0);
uniform bool use_vertex_color = true;
uniform float flash = 0.0;
uniform float dissolve = 0.0;
uniform vec4 status_color : source_color = vec4(0.0);
uniform float glow = 0.0;
uniform float shine = 0.35;
varying vec3 local;

void vertex() { local = VERTEX; }

float cells(vec3 p) { return fract(sin(dot(floor(p * 26.0), vec3(12.99, 78.23, 37.72))) * 43758.5); }

void fragment() {
	vec3 c = use_vertex_color ? pow(COLOR.rgb, vec3(2.2)) * tint.rgb : tint.rgb;
	float gap = cells(local);
	if (gap < dissolve) discard;
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	ALBEDO = mix(c, vec3(1.0), flash);
	ROUGHNESS = 0.5;
	// Violet fill, so the shadow side stays colourful even in the dark.
	EMISSION = c * vec3(0.30, 0.20, 0.42) * 0.55 + c * glow + status_color.rgb * status_color.a * (0.15 + rim) + vec3(flash * 0.8);
	EMISSION += vec3(1.0, 0.2, 0.7) * 3.0 * step(gap, dissolve + 0.07) * step(0.001, dissolve);
}

void light() {
	float d = dot(NORMAL, LIGHT) * ATTENUATION;
	float band = smoothstep(0.0, 0.04, d) * 0.55 + smoothstep(0.42, 0.47, d) * 0.45;
	float spec = smoothstep(0.94, 0.955, dot(NORMAL, normalize(LIGHT + VIEW))) * ATTENUATION * shine;
	float rim = smoothstep(0.62, 0.68, 1.0 - dot(NORMAL, VIEW)) * smoothstep(0.1, 0.2, d) * 0.5;
	DIFFUSE_LIGHT += (band + rim) * LIGHT_COLOR / PI;
	SPECULAR_LIGHT += spec * LIGHT_COLOR / PI;
}
