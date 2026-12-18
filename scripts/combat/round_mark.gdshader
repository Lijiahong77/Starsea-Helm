shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
uniform bool impact = false;
uniform bool hull_spark = false;
uniform vec4 ink : source_color = vec4(1.0, 0.37, 0.10, 1.0);
// Face each observing camera independently (including physical bridge monitors).
void vertex() {
    float s = length(MODEL_MATRIX[0].xyz);
    vec4 origin = MODELVIEW_MATRIX[3];
    MODELVIEW_MATRIX = mat4(vec4(s,0.,0.,0.), vec4(0.,s,0.,0.), vec4(0.,0.,s,0.), origin);
    // A small view-depth bias surfaces contact glyphs buried in a mesh by its
    // approximate hit sphere; nearby cockpit structure still occludes the mark.
    if (impact) { MODELVIEW_MATRIX[3].xyz *= max(0.2, 1.0 - 4.0 / max(length(origin.xyz), 0.01)); }
    // A hit on our own mount can be just outside the bridge window. Cap its
    // apparent height after depth bias, separately in each observing camera.
    // Keep distant hits world-sized; the incoming round itself is untouched.
    if (impact && !hull_spark) {
        float max_height = 0.17 * 2.0 * abs(MODELVIEW_MATRIX[3].z) / PROJECTION_MATRIX[1][1];
        float cap = min(1.0, max_height / max(2.4 * s, 0.001));
        VERTEX.xy *= cap;
    }
}
void fragment() {
    vec2 p = abs(UV * 2.0 - 1.0);
    float d = p.x + p.y;
    float mark;
    if (hull_spark) {
        vec2 q=UV*2.-1.; float r=length(q); float a=atan(q.y,q.x+0.00001);
        float teeth=pow(max(0.,cos(5.*a+.8)),5.);
        mark=max(.22-r,.18+teeth*(.58+.17*sin(2.*a))-r);
    } else if (impact) {
        float rays = min(p.x + p.y * 0.12, p.y + p.x * 0.12);
        mark = max(0.12 - rays, 0.07 - abs(d - 0.42));
    } else {
        // The warning is hollow; the physical projectile supplies the center.
        mark = 0.16 - abs(d - 0.71);
    }
    float edge = max(fwidth(mark), 0.001);
    ALPHA = smoothstep(-edge, edge, mark);
    ALBEDO = mix(ink.rgb, vec3(1.0, 0.96, 0.81), 1.0 - smoothstep(0.25, 0.35, d));
}
