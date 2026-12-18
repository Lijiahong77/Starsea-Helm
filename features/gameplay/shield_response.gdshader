shader_type spatial;
render_mode unshaded, shadows_disabled, cull_back;
// The mesh is the collision ellipsoid. Pattern is in its unit-sphere space,
// so a ring stays at the same location on a moving or rotating shield.
uniform vec3 source_dir = vec3(0.0);
uniform float pulse : hint_range(0.,1.) = 1.;
uniform float collapse : hint_range(0.,1.) = 0.;
uniform bool broken = false;
varying vec3 radial;
void vertex(){radial=normalize(VERTEX);}
void fragment(){
 vec3 n=normalize(radial);
 float rim=pow(1.-abs(dot(normalize(NORMAL),normalize(VIEW))),2.);
 vec3 base=vec3(.06,.59,.86);
 if(!broken){
  float d=length(n-source_dir);
  float crest=1.-smoothstep(.045,.16,abs(d-(.06+1.02*pulse)));
  float fade=1.-smoothstep(.48,1.,pulse);
  // Area damage without a resolved direct point produces only a faint edge pulse.
  float wave=(length(source_dir)>.5 ? crest : rim*.35)*fade;
  ALBEDO=mix(base,vec3(.73,1.,1.),wave);ALPHA=.08+.26*rim+.65*wave;
 }else{
  // Break into disconnected sweeping bands; not an expanding intact shield.
  vec2 grid=vec2(UV.x*12.,UV.y*7.); grid.x+=floor(grid.y)*.5;
  vec2 cell=fract(grid);float edge=min(min(cell.x,1.-cell.x),min(cell.y,1.-cell.y));
  float seed=fract(sin(dot(floor(grid),vec2(12.7,73.1)))*537.3);
  float seam=mix(.045,.32,collapse);float fragment_mask=smoothstep(seam,seam+.045,edge);
  float fade=1.-smoothstep(.13+.30*seed,.77+.23*seed,collapse);
  ALBEDO=mix(vec3(.24,.65,1.),vec3(.88,.98,1.),rim*.48+seed*.44);
  ALPHA=fragment_mask*fade*(.40+.47*rim);
 }
}
