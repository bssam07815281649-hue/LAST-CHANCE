shader_type sky;
float h(vec2 p){return fract(sin(dot(p,vec2(17.123,79.321)))*43758.5453);}
float n(vec2 p){vec2 k=floor(p),f=fract(p);f=f*f*(3.0-2.0*f);return mix(mix(h(k),h(k+vec2(1,0)),f.x),mix(h(k+vec2(0,1)),h(k+1.0),f.x),f.y);}
void sky(){
	float alt=max(EYEDIR.y,0.0);
	vec2 uv=EYEDIR.xz/(alt+.12);
	float cloud=n(uv*1.5)*.54+n(uv*3.3)*.28+n(uv*7.1)*.13+n(uv*15.4)*.05;
	vec3 base=mix(vec3(.98,.78,.52),vec3(.16,.49,.76),smoothstep(0.0,.65,alt));
	float haze=smoothstep(.40,.74,cloud)*smoothstep(-.05,.15,EYEDIR.y);
	vec3 sunlight=normalize(vec3(.73,.17,-.67));
	float sun=max(dot(EYEDIR,sunlight),0.0);
	COLOR=mix(base,vec3(.97,.91,.82),haze*.8)+vec3(.55,.34,.12)*pow(sun,42.0)+vec3(1.,.87,.57)*smoothstep(.9990,.9996,sun);
}
