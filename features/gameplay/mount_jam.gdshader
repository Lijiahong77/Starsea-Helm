shader_type spatial;
render_mode unshaded, shadows_disabled;
// Measured from the mount centre in each observing camera; a close cannon
// seat can see through the rings without dimming another monitor's view.
varying float opacity;
void vertex(){ opacity=mix(0.075,1.0,smoothstep(4.0,10.0,length(MODELVIEW_MATRIX[3].xyz))); }
void fragment(){ ALBEDO=vec3(1.0,0.12,0.85); ALPHA=opacity; }
