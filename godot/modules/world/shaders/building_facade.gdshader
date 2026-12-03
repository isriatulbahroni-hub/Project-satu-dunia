shader_type spatial;
render_mode cull_back;
// Fasad prosedural bangunan (G1-A3). Jendela, garis lantai, etalase, dan lampu malam
// digambar di shader, jadi dinding tetap murah (2 segitiga per sisi).
//
// Masukan dari mesh:
//   COLOR.rgb  warna dinding (sRGB), COLOR.a = nomor gaya / 10
//   UV         (indeks bay, indeks lantai); bilangan bulat di batas sel
//   UV2        ukuran satu sel dalam meter (lebar bay, tinggi lantai)
// Gaya: 0 polos, 1 jendela berlubang, 2 jendela pita, 3 dinding kaca, 4 etalase ruko, 5 megah.

uniform float night : hint_range(0.0, 1.0) = 0.0;
uniform vec3 lit_color : source_color = vec3(1.0, 0.80, 0.48);

vec3 to_linear(vec3 c) {
	return pow(max(c, vec3(0.0)), vec3(2.2));
}

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

float box(vec2 p, vec2 lo, vec2 hi, vec2 aa) {
	vec2 a = smoothstep(lo - aa, lo + aa, p);
	vec2 b = 1.0 - smoothstep(hi - aa, hi + aa, p);
	return a.x * a.y * b.x * b.y;
}

void fragment() {
	float style = floor(COLOR.a * 10.0 + 0.5);
	vec3 wall = to_linear(COLOR.rgb);
	vec2 size = max(UV2, vec2(0.5));
	vec2 id = floor(UV);
	vec2 m = fract(UV) * size;
	vec2 aa = clamp(fwidth(UV) * size * 0.75, vec2(0.004), size * 0.5);
	float bw = size.x;
	float fh = size.y;
	float seed = hash12(id + vec2(3.7, 9.1));
	float seed2 = hash12(id.yx + vec2(41.3, 7.7));
	bool ground = id.y < 0.5;

	vec3 albedo = wall;
	float rough = 0.92;
	float spec = 0.35;
	float metal = 0.0;
	vec3 emit = vec3(0.0);

	float glass = 0.0;
	float trim = 0.0;
	vec3 accent = vec3(0.0);
	float accent_mask = 0.0;
	float door = 0.0;
	vec2 wlo = vec2(0.0);
	vec2 whi = vec2(0.0);

	if (style < 0.5) {
		// polos: panel horizontal tipis (seng gelombang / beton cetak)
		float line = smoothstep(0.02, 0.0, abs(fract(m.y / 1.1) - 0.5) - 0.47);
		albedo *= 1.0 - 0.10 * line;
	} else if (style < 1.5) {
		// jendela berlubang (rumah, apartemen)
		float ww = min(1.15, bw * 0.42);
		float wh = min(1.35, fh * 0.46);
		float cx = bw * 0.5;
		wlo = vec2(cx - ww * 0.5, 0.95);
		whi = vec2(cx + ww * 0.5, 0.95 + wh);
		if (ground && seed < 0.34) {
			float dw = min(1.0, bw * 0.34);
			wlo = vec2(cx - dw * 0.5, 0.0);
			whi = vec2(cx + dw * 0.5, min(2.1, fh - 0.4));
			door = box(m, wlo, whi, aa);
		} else {
			glass = box(m, wlo, whi, aa);
			trim = box(m, wlo - vec2(0.09, 0.09), whi + vec2(0.09, 0.05), aa) - glass;
			trim += box(m, vec2(wlo.x - 0.2, wlo.y - 0.16), vec2(whi.x + 0.2, wlo.y - 0.08), aa);
		}
	} else if (style < 2.5) {
		// jendela pita (kantor, rumah sakit)
		float bandh = min(1.55, fh - 1.35);
		wlo = vec2(0.08, 0.9);
		whi = vec2(bw - 0.08, 0.9 + bandh);
		if (ground) {
			wlo = vec2(0.1, 0.25);
			whi = vec2(bw - 0.1, fh - 0.55);
		}
		glass = box(m, wlo, whi, aa);
		trim = box(m, wlo - vec2(0.06), whi + vec2(0.06), aa) - glass;
	} else if (style < 3.5) {
		// dinding kaca (menara)
		wlo = vec2(0.045, 0.62);
		whi = vec2(bw - 0.045, fh - 0.06);
		if (ground) {
			wlo.y = 0.15;
		}
		glass = box(m, wlo, whi, aa);
		trim = 1.0 - glass;
		albedo = wall * 0.55;
	} else if (style < 4.5) {
		// etalase ruko
		if (ground) {
			wlo = vec2(0.22, 0.12);
			whi = vec2(bw - 0.22, fh - 0.85);
			float shutter = step(seed2, 0.28);
			glass = box(m, wlo, whi, aa) * (1.0 - shutter);
			float roll = box(m, wlo, whi, aa) * shutter;
			float stripes = smoothstep(0.03, 0.0, abs(fract(m.y / 0.12) - 0.5) - 0.44);
			albedo = mix(albedo, vec3(0.34, 0.36, 0.37) * (1.0 - 0.18 * stripes), roll);
			accent_mask = box(m, vec2(0.05, fh - 0.78), vec2(bw - 0.05, fh - 0.16), aa);
			vec3 palette[5] = vec3[5](vec3(0.72, 0.10, 0.10), vec3(0.08, 0.30, 0.62), vec3(0.86, 0.66, 0.08), vec3(0.10, 0.45, 0.22), vec3(0.88, 0.88, 0.84));
			accent = palette[int(floor(seed * 4.99))];
		} else {
			float ww = min(1.9, bw * 0.55);
			wlo = vec2(bw * 0.5 - ww * 0.5, 0.85);
			whi = vec2(bw * 0.5 + ww * 0.5, min(2.35, fh - 0.45));
			glass = box(m, wlo, whi, aa);
			trim = box(m, wlo - vec2(0.08), whi + vec2(0.08), aa) - glass;
		}
	} else {
		// megah (gedung pemerintah, sekolah, masjid): jendela tinggi berlengkung, pilaster
		float ww = min(1.25, bw * 0.36);
		float cx = bw * 0.5;
		wlo = vec2(cx - ww * 0.5, 0.7);
		whi = vec2(cx + ww * 0.5, fh - 0.55);
		float top = whi.y - ww * 0.5;
		float arch_r = ww * 0.5;
		float in_arch = step(top, m.y) * smoothstep(arch_r + aa.x, arch_r - aa.x, length(vec2(m.x - cx, m.y - top)));
		float body = box(m, wlo, vec2(whi.x, top), aa);
		glass = max(body, in_arch);
		trim = box(m, vec2(0.0), vec2(0.3, fh), aa) + box(m, vec2(bw - 0.3, 0.0), vec2(bw, fh), aa);
		trim = clamp(trim, 0.0, 1.0);
	}

	// garis lantai (lis beton)
	float slab = smoothstep(0.10 + aa.y, 0.10 - aa.y, abs(m.y - fh) ) + smoothstep(0.10 + aa.y, 0.10 - aa.y, m.y);
	slab = clamp(slab, 0.0, 1.0);

	// kotor dan lembap di dasar, variasi tipis per dinding
	float height_m = UV.y * fh;
	float grime = mix(0.80, 1.0, smoothstep(0.0, 2.6, height_m));
	albedo *= grime * (0.95 + 0.05 * seed2);

	vec3 trim_col = min(wall * 1.18 + 0.03, vec3(1.0));
	albedo = mix(albedo, trim_col, clamp(trim, 0.0, 1.0));
	albedo = mix(albedo, wall * 0.78, slab * 0.65);
	albedo = mix(albedo, to_linear(vec3(0.33, 0.22, 0.14)), door);
	albedo = mix(albedo, accent, accent_mask);

	// kaca jendela
	float sky_lift = smoothstep(0.0, 1.0, (m.y - wlo.y) / max(whi.y - wlo.y, 0.1));
	vec3 glass_col = mix(vec3(0.045, 0.07, 0.09), vec3(0.16, 0.22, 0.27), sky_lift * (0.4 + 0.6 * seed));
	glass_col *= 0.8 + 0.4 * seed2;
	if (style > 2.5 && style < 3.5) {
		glass_col = mix(glass_col, wall * 0.9, 0.35);
	}
	// tirai: sebagian jendela tampak terang kekuningan di siang hari
	float blind = step(0.93, seed2) * (style > 2.5 && style < 3.5 ? 0.0 : 1.0);
	glass_col = mix(glass_col, vec3(0.36, 0.32, 0.27), blind * 0.55 * (1.0 - night));
	albedo = mix(albedo, glass_col, glass);
	rough = mix(rough, 0.22, glass);
	spec = mix(spec, 0.8, glass);
	metal = mix(metal, 0.15, glass);

	// lampu malam: sebagian jendela menyala
	float lit_prob = ground ? 0.55 : 0.34;
	float lit = step(seed, lit_prob) * glass;
	emit = lit_color * lit * night * (0.55 + 0.5 * seed2);
	emit += accent * accent_mask * night * 0.35;

	ALBEDO = albedo;
	ROUGHNESS = rough;
	SPECULAR = spec;
	METALLIC = metal;
	EMISSION = emit;
}
