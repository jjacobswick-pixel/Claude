// Backdrop of the inventory: an alien sunset painted like an 80s cartoon title card.
shader_type canvas_item;
uniform float aspect = 1.78;
float hash(vec2 p) { return fract(sin(dot(p, vec2(41.3, 289.1))) * 43758.5); }
float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
float fbm(vec2 p) { float v = 0.0, a = 0.5; for (int i = 0; i < 5; i++) { v += a * noise(p); p = p * 2.03 + 7.1; a *= 0.5; } return v; }
void fragment() {
	vec2 p = vec2((UV.x - 0.5) * aspect, UV.y);
	// Wobble the coordinates a little, so edges look brushed rather than ruled.
	vec2 q = p + (vec2(fbm(p * 14.0), fbm(p * 14.0 + 9.0)) - 0.5) * 0.02;
	float h = q.y + (fbm(q * vec2(3.0, 9.0)) - 0.5) * 0.10;
	vec3 c = mix(vec3(0.12, 0.04, 0.30), vec3(0.42, 0.08, 0.48), smoothstep(0.0, 0.30, h));
	c = mix(c, vec3(0.93, 0.20, 0.42), smoothstep(0.25, 0.50, h));
	c = mix(c, vec3(1.0, 0.58, 0.20), smoothstep(0.46, 0.68, h));
	c = mix(c, vec3(1.0, 0.86, 0.45), smoothstep(0.64, 0.76, h));
	vec2 sun = vec2(-0.45, 0.60);
	float a = atan(q.y - sun.y, q.x - sun.x);
	float rays = smoothstep(0.35, 0.6, sin(a * 26.0 + TIME * 0.06));
	c = mix(c, c * 1.22 + vec3(0.06, 0.02, 0.0), rays * smoothstep(0.75, 0.0, q.y) * 0.55);
	float cloud = smoothstep(0.52, 0.60, fbm(q * vec2(2.2, 7.0) + vec2(TIME * 0.008, 3.0))) * smoothstep(0.62, 0.35, q.y);
	c = mix(c, vec3(0.98, 0.42, 0.55), cloud * 0.55);
	c = mix(c, vec3(1.0, 0.93, 0.66), smoothstep(0.205, 0.200, length(q - sun)));
	vec2 mp = q - vec2(0.52, 0.20); float moon = smoothstep(0.112, 0.108, length(mp));
	float ringd = abs(length(mp * vec2(1.0, 3.6) * mat2(vec2(0.94, 0.34), vec2(-0.34, 0.94))) - 0.19);
	c = mix(c, mix(vec3(0.20, 0.75, 0.72), vec3(0.08, 0.28, 0.48), smoothstep(-0.05, 0.09, mp.x + mp.y)), moon);
	c = mix(c, vec3(1.0, 0.80, 0.52), smoothstep(0.02, 0.012, ringd) * (1.0 - moon * step(mp.y, 0.0)));
	// Far peaks, stepped pyramid, near jungle
	float peaks = 0.70 - 0.16 * abs(fract(q.x * 1.7 + 0.2) - 0.5) - 0.05 * noise(q.xx * 14.0);
	c = mix(c, mix(vec3(0.55, 0.14, 0.50), vec3(0.86, 0.30, 0.46), smoothstep(0.0, 0.10, q.y - peaks)), smoothstep(0.0, 0.004, q.y - peaks));
	float px = abs(q.x + 0.45); float py = 0.52 + floor(px / 0.055) * 0.045;
	float pyr = step(py, q.y) * step(px, 0.36);
	c = mix(c, q.x < -0.45 ? vec3(0.38, 0.09, 0.42) : vec3(0.24, 0.05, 0.36), pyr);
	float jungle = 0.86 - 0.07 * noise(q.xx * 9.0) - 0.05 * abs(sin(q.x * 31.0)) - 0.02 * abs(sin(q.x * 83.0));
	c = mix(c, vec3(0.09, 0.03, 0.20), smoothstep(0.0, 0.004, q.y - jungle));
	c *= 0.94 + 0.10 * fbm(p * vec2(60.0, 12.0));
	COLOR = vec4(c, 1.0);
}
