// Eclipses for spheres lit by a spherical sun: how much of the sun's disc a
// point still sees past up to four occluding bodies. From any point it is two
// discs on the sky, the sun's and the occluder's, and the uncovered share of
// the sun's disc is the light that arrives: umbra, penumbra and annular
// eclipses all fall out of the one overlap below. Works at any distance,
// unlike a shadow map.
//
// Feed it from a script every frame (a material nobody feeds has no occluders
// and stays fully lit):
//   eclipse_sun_position  world-space centre of the sun
//   eclipse_sun_radius    the radius its disc is taken to have
//   eclipse_occluders[4]  world-space centre in xyz, radius in w (0 = empty)

uniform vec3 eclipse_sun_position = vec3(0.0);
uniform float eclipse_sun_radius = 1600.0;
uniform vec4 eclipse_occluders[4];

// Area of overlap of two circles of radius r1 and r2 whose centres are d
// apart (angles on the sky, treated as flat).
float eclipse_disc_overlap(float r1, float r2, float d) {
	if (d >= r1 + r2) {
		return 0.0;
	}
	float small = min(r1, r2);
	if (d <= abs(r1 - r2)) {
		return PI * small * small;
	}
	float a = r1 * r1 * acos(clamp((d * d + r1 * r1 - r2 * r2) / (2.0 * d * r1), -1.0, 1.0));
	float b = r2 * r2 * acos(clamp((d * d + r2 * r2 - r1 * r1) / (2.0 * d * r2), -1.0, 1.0));
	float c = 0.5 * sqrt(max((-d + r1 + r2) * (d + r1 - r2) * (d - r1 + r2) * (d + r1 + r2), 0.0));
	return a + b - c;
}

// Share of the sun's disc visible from world-space `point`: 1.0 in open
// sunlight, 0.0 in an umbra.
float eclipse_sunlight(vec3 point) {
	vec3 to_sun = eclipse_sun_position - point;
	float sun_distance = length(to_sun);
	float sun_angle = asin(clamp(eclipse_sun_radius / max(sun_distance, 0.0001), 0.0, 1.0));
	float sun_area = PI * sun_angle * sun_angle;
	if (sun_area <= 0.0) {
		return 1.0;
	}
	float visible = 1.0;
	for (int i = 0; i < 4; i++) {
		float radius = eclipse_occluders[i].w;
		if (radius <= 0.0) {
			continue;
		}
		vec3 to_body = eclipse_occluders[i].xyz - point;
		float body_distance = length(to_body);
		// Behind the sun, or wrapped round the point itself.
		if (body_distance >= sun_distance || body_distance <= radius) {
			continue;
		}
		float body_angle = asin(radius / body_distance);
		// atan(|cross|, dot) rather than acos(dot): exact at small angles.
		float separation = atan(length(cross(to_sun, to_body)), dot(to_sun, to_body));
		visible *= 1.0 - eclipse_disc_overlap(sun_angle, body_angle, separation) / sun_area;
	}
	return clamp(visible, 0.0, 1.0);
}

// Godot's own direct lighting (Lambert diffuse, Schlick-GGX specular) for a
// surface shader that writes its own light() to eclipse the sun: the
// directional light's share is scaled by eclipse_sunlight(world_point). Every
// argument is the light() built-in of the same name, bar `specular` (the
// material's SPECULAR, which light() is not given).
void eclipse_light(vec3 world_point, vec3 normal, vec3 view, vec3 light, vec3 light_color, float attenuation,
		bool directional, vec3 albedo, float roughness, float metallic, float specular, float specular_amount,
		inout vec3 diffuse_light, inout vec3 specular_light) {
	float n_dot_l = dot(normal, light);
	if (n_dot_l <= 0.0) {
		return;
	}
	vec3 incoming = light_color * attenuation;
	if (directional) {
		incoming *= eclipse_sunlight(world_point);
	}
	diffuse_light += incoming * n_dot_l / PI * (1.0 - metallic);
	if (specular_amount <= 0.0) {
		return;
	}
	vec3 half_vector = normalize(view + light);
	float n_dot_v = clamp(dot(normal, view), 0.0001, 1.0);
	float n_dot_h = clamp(dot(normal, half_vector), 0.0, 1.0);
	float l_dot_h = clamp(dot(light, half_vector), 0.0, 1.0);
	float alpha = roughness * roughness;
	float ggx = n_dot_h * alpha;
	float k = alpha / (1.0 - n_dot_h * n_dot_h + ggx * ggx);
	float distribution = k * k / PI;
	float visibility = 0.5 / mix(2.0 * n_dot_l * n_dot_v, n_dot_l + n_dot_v, alpha);
	vec3 f0 = mix(vec3(0.16 * specular * specular), albedo, metallic);
	vec3 fresnel = f0 + (1.0 - f0) * pow(1.0 - l_dot_h, 5.0);
	specular_light += incoming * n_dot_l * distribution * visibility * fresnel * specular_amount;
}
