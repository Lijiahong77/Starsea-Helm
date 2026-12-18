shader_type spatial;
render_mode unshaded, shadows_disabled, depth_draw_never;
// Overlay on the delivered single mesh. Only paint its two outer nacelles;
// the dark centre, sensor and physical silhouette remain readable head-on.
uniform float intensity : hint_range(0.0,1.0) = 1.0;
varying vec3 local_pt;
void vertex(){local_pt=VERTEX;}
void fragment(){
	float wing=smoothstep(0.57,0.68,abs(local_pt.x));
	float band=smoothstep(-0.68,-0.54,local_pt.z);
	if(wing*band<0.01){ discard; }
	ALBEDO=mix(vec3(0.95,0.52,0.13),vec3(1.0,0.82,0.42),smoothstep(0.18,0.62,local_pt.y));
	ALPHA=wing*band*intensity;
}
