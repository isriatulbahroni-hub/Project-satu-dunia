shader_type sky;

uniform float daylight = 0.0;
uniform float sun_strength = 0.0;
uniform float moon_strength = 0.0;
uniform vec3 sun_direction = vec3(0.0, 1.0, 0.0);
uniform vec3 moon_direction = vec3(0.0, 1.0, 0.0);

void sky() {
	float sky_height = clamp(EYEDIR.y, -0.15, 1.0);
	float gradient = smoothstep(-0.15, 0.9, sky_height);
	vec3 night_color = mix(vec3(0.12, 0.16, 0.20), vec3(0.025, 0.045, 0.09), gradient);
	vec3 day_color = mix(vec3(0.58, 0.68, 0.72), vec3(0.16, 0.37, 0.58), gradient);
	COLOR = mix(night_color, day_color, daylight);

	float sun_alignment = dot(normalize(EYEDIR), normalize(sun_direction));
	float sun_disc = smoothstep(cos(0.009), cos(0.004), sun_alignment);
	COLOR += vec3(1.0, 0.78, 0.52) * sun_disc * sun_strength;

	float moon_alignment = dot(normalize(EYEDIR), normalize(moon_direction));
	float moon_disc = smoothstep(cos(0.007), cos(0.003), moon_alignment);
	COLOR += vec3(0.72, 0.82, 1.0) * moon_disc * moon_strength;
}
