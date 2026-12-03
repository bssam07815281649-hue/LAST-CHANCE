shader_type spatial;
varying vec3 place;
float hash(vec3 p){return fract(sin(dot(p,vec3(12.9898,78.233,39.425)))*4375.5453);}
float noise3(vec3 p){vec3 i=floor(p),f=fract(p);f=f*f*(3.0-2.0*f);return mix(mix(mix(hash(i),hash(i+vec3(1,0,0)),f.x),mix(hash(i+vec3(0,1,0)),hash(i+vec3(1,1,0)),f.x),f.y),mix(mix(hash(i+vec3(0,0,1)),hash(i+vec3(1,0,1)),f.x),mix(hash(i+vec3(0,1,1)),hash(i+vec3(1,1,1)),f.x),f.y),f.z);}
void vertex(){place=VERTEX;}
void fragment(){float grain=noise3(place*3.5);float strata=noise3(place*vec3(.9,3.8,.9));float wear=smoothstep(.44,.82,noise3(place*.7)+.18*grain);ALBEDO=pow(COLOR.rgb,vec3(1.65))*mix(vec3(.65,.67,.62),vec3(1.12,1.04,.93),strata)*(.84+.23*grain);ALBEDO=mix(ALBEDO,ALBEDO*vec3(.69,.86,.58),wear*.5);ALBEDO*=.88+.12*noise3(place*27.0);ROUGHNESS=.93;}
