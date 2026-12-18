shader_type spatial;
render_mode unshaded, shadows_disabled;
uniform float ignition : hint_range(0.0,1.0) = 1.0;
void vertex() {
    // Only the cross section opens; never delay or extend the real contact line.
    VERTEX.xz *= mix(0.24, 1.0, ignition);
}
void fragment() {
    float facing = abs(dot(normalize(NORMAL), normalize(VIEW)));
    ALBEDO = mix(vec3(0.04,0.47,0.52),vec3(0.90,1.0,0.87),smoothstep(0.36,0.83,facing));
}
