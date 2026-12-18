shader_type spatial;
render_mode unshaded,cull_disabled;
uniform vec4 dust : source_color = vec4(1.,0.78,0.57,1.);
void fragment(){
 float r=length(UV*2.0-1.0);
 float broad=smoothstep(.66,.69,r)*(1.-smoothstep(.96,.99,r));
 float gap=smoothstep(.018,.027,abs(r-.845));
 float streak=.78+.22*sin(r*253.);
 ALBEDO=dust.rgb*(.77+.23*smoothstep(.7,.96,r)); ALPHA=broad*gap*streak*.91;
}
