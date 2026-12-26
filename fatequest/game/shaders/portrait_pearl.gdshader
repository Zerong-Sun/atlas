shader_type spatial;
render_mode unshaded;
void fragment() {
	vec3 n = normalize(NORMAL);
	float key = max(dot(n,normalize(vec3(-.48,.52,.74))),0.);
	vec3 shell = mix(vec3(.45,.30,.19),vec3(.98,.90,.72),smoothstep(.08,.88,key));
	ALBEDO = mix(vec3(.21,.14,.08),shell,smoothstep(.07,.56,n.z)) + vec3(.29)*pow(key,17.);
}
