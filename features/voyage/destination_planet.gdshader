shader_type spatial;
render_mode unshaded;
// Evaluate in planet coordinates, not longitude UV: no visible texture seam
// when the landmark is viewed from a side monitor instead of the front glass.
varying vec3 planet_dir;
uniform vec4 sea : source_color;
uniform vec4 rock : source_color;
uniform vec4 highland : source_color;
uniform int geology=0;
uniform float region=0.;
void vertex() { planet_dir = normalize(VERTEX); }
float hash3(vec3 p) { return fract(sin(dot(p, vec3(17.13, 31.71, 53.19))) * 4385.531); }
float field(vec3 p) {
	vec3 i=floor(p), f=fract(p); f=f*f*(3.0-2.0*f);
	return mix(mix(mix(hash3(i),hash3(i+vec3(1,0,0)),f.x),mix(hash3(i+vec3(0,1,0)),hash3(i+vec3(1,1,0)),f.x),f.y),mix(mix(hash3(i+vec3(0,0,1)),hash3(i+vec3(1,0,1)),f.x),mix(hash3(i+vec3(0,1,1)),hash3(i+vec3(1,1,1)),f.x),f.y),f.z);
}
void fragment() {
	vec3 n=normalize(planet_dir), p=n*4.8+vec3(region,.13*region,0.);
	float land=0.62*field(p)+0.27*field(p*2.16)+0.11*field(p*5.2);

	if(geology==1){land=.52+.17*sin(n.y*23.+2.5*field(p)+region)+.13*(field(2.*p)-.5);}
	if(geology==2){land=mix(land,.89,smoothstep(.29,.71,abs(n.y)+land*.21));}
	if(geology==3){land=.32+.54*(1.-abs(2.*field(1.5*p)-1.));}
	float slope=smoothstep(.43,.52,land);
	vec3 ground=mix(sea.rgb,mix(rock.rgb,highland.rgb,smoothstep(.52,.72,land)),slope);
	float cloud=smoothstep(0.57,0.76,0.58*field(n*vec3(9.,17.,8.)+2.)+0.42*field(n*25.));
	float facing=max(dot(normalize(NORMAL), normalize(VIEW)),0.0);
	float daylight=0.18+0.82*max(dot(n,normalize(vec3(-0.64,0.72,0.44))),0.0);
	ALBEDO=mix(ground,vec3(0.81,0.81,0.73),cloud*0.70)*daylight+vec3(0.30,0.52,0.62)*pow(1.0-facing,4.0);
}
