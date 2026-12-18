shader_type spatial;
render_mode unshaded, shadows_disabled, cull_back, depth_draw_never;
// Keep the physical radius legible from any seat, without tinting the aircraft
// inside the blast. Time only fades the shell; it never drives damage timing.
uniform float strength : hint_range(0.0,1.0) = 1.0;
void fragment() {
	float facing = abs(dot(normalize(NORMAL), normalize(VIEW)));
	float rim = 1.0 - smoothstep(0.10, 0.48, facing);
	ALBEDO = vec3(1.0, 0.46, 0.10);
	ALPHA = strength * (0.018 + 0.55 * rim);
}
