shader_type spatial;
render_mode unshaded,cull_disabled,fog_disabled;
uniform float amount=0.; uniform float drift=0.;
varying vec3 local_ray;
void vertex(){ local_ray=VERTEX; }
float hash(vec3 v){return fract(sin(dot(v,vec3(23.1,45.3,16.7)))*8273.53);}
float noise3(vec3 p){
 vec3 i=floor(p),f=fract(p); f=f*f*(3.-2.*f);
 return mix(mix(mix(hash(i),hash(i+vec3(1,0,0)),f.x),mix(hash(i+vec3(0,1,0)),hash(i+vec3(1,1,0)),f.x),f.y),mix(mix(hash(i+vec3(0,0,1)),hash(i+vec3(1,0,1)),f.x),mix(hash(i+vec3(0,1,1)),hash(i+vec3(1,1,1)),f.x),f.y),f.z);
}
void fragment(){ vec3 p=normalize(local_ray)*3.8+drift*vec3(.07,.03,.22);
 float billow=.66*noise3(p)+.34*noise3(2.2*p); float fill=smoothstep(0.,1.,amount+(billow-.5)*1.8*amount*(1.-amount));
 ALBEDO=mix(vec3(.65,.70,.73),vec3(.85,.87,.86),billow);ALPHA=fill; }
