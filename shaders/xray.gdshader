// The Echo Eye sight: enemies glow through walls.
shader_type spatial;
render_mode unshaded, depth_test_disabled, blend_add, shadows_disabled, fog_disabled;
uniform float amount = 0.0;
void fragment() {
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 1.6);
	ALBEDO = vec3(1.0, 0.15, 0.6) * (0.12 + rim) * amount;
}
