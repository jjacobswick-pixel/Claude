// Heavy ink line: the back of the model, slightly inflated.
shader_type spatial;
render_mode unshaded, cull_front, shadows_disabled;
uniform float width = 0.011;
uniform float dissolve = 0.0;
varying vec3 local;
void vertex() {
	local = VERTEX;
	float dist = length((MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz);
	VERTEX += NORMAL * width * clamp(dist * 0.32, 0.25, 3.0);
}
void fragment() {
	if (dissolve > 0.0 && fract(sin(dot(floor(local * 26.0), vec3(12.99, 78.23, 37.72))) * 43758.5) < dissolve) discard;
	ALBEDO = vec3(0.012, 0.004, 0.022);
}
