shader_type canvas_item;

uniform vec4 fur_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform vec4 secondary_color : source_color = vec4(0.22, 0.22, 0.22, 1.0);
uniform vec4 tertiary_color : source_color = vec4(0.90, 0.52, 0.20, 1.0);
uniform vec4 eye_color : source_color = vec4(0.537255, 0.858824, 1.0, 1.0);
uniform vec4 nose_color : source_color = vec4(1.0, 0.65098, 0.92549, 1.0);
uniform int pattern_mode : hint_range(0, 4) = 0; // 0=Solid, 1=Tuxedo, 2=Tabby, 3=Calico, 4=Siamese
uniform bool flip_calico = false;
uniform sampler2D pattern_mask : filter_nearest;
uniform sampler2D striped_mask : filter_nearest;

varying vec4 v_modulate;

void vertex() {
	v_modulate = COLOR;
}

bool is_mask_dark(vec2 uv, vec2 tex_pixel_size) {
	vec4 mask = texture(pattern_mask, uv);
	if (mask.a > 0.5) {
		return mask.r < 0.40;
	}
	// Fallback for tail outline pixels missing from pattern_mask
	vec4 n0 = texture(pattern_mask, uv + vec2(tex_pixel_size.x, 0.0));
	vec4 n1 = texture(pattern_mask, uv - vec2(tex_pixel_size.x, 0.0));
	vec4 n2 = texture(pattern_mask, uv + vec2(0.0, tex_pixel_size.y));
	vec4 n3 = texture(pattern_mask, uv - vec2(0.0, tex_pixel_size.y));
	return (n0.a > 0.5 && n0.r < 0.40) ||
		(n1.a > 0.5 && n1.r < 0.40) ||
		(n2.a > 0.5 && n2.r < 0.40) ||
		(n3.a > 0.5 && n3.r < 0.40);
}

bool is_siamese_point(vec2 uv, vec2 tex_pixel_size, vec2 tex_px, vec2 local_px, bool is_walk) {
	if (!is_walk) {
		bool idle_left_ear = (local_px.y <= 8.5 && local_px.x >= 9.5 && local_px.x <= 12.5)
			|| (local_px.y == 9.0 && local_px.x >= 9.5 && local_px.x <= 11.5);
		bool idle_right_ear = (local_px.y <= 8.5 && local_px.x >= 18.5 && local_px.x <= 21.5)
			|| (local_px.y == 9.0 && local_px.x >= 19.5 && local_px.x <= 21.5);
		bool idle_ears = idle_left_ear || idle_right_ear;
		bool idle_muzzle = (local_px.y == 12.0 && local_px.x >= 14.0 && local_px.x <= 16.0)
			|| (local_px.y == 13.0 && local_px.x >= 12.0 && local_px.x <= 18.0)
			|| (local_px.y == 14.0 && local_px.x >= 11.0 && local_px.x <= 19.0)
			|| (local_px.y == 15.0 && local_px.x >= 12.0 && local_px.x <= 18.0)
			|| (local_px.y == 16.0 && local_px.x >= 13.0 && local_px.x <= 17.0);
		bool idle_feet = (local_px.y >= 28.5) && !(local_px.x >= 14.5 && local_px.x <= 16.5 && local_px.y <= 30.5);
		bool idle_tail = is_mask_dark(uv, tex_pixel_size) && (local_px.x >= 22.5);
		return idle_ears || idle_muzzle || idle_feet || idle_tail;
	} else {
		float walk_frame = floor(tex_px.x / 32.0);
		float body_y = local_px.y + ((walk_frame >= 1.5 && walk_frame <= 4.5) ? 1.0 : 0.0);
		bool walk_ear = (body_y <= 10.5) && (local_px.x <= 8.5) && (local_px.x >= max(5.0, body_y - 3.0));
		bool walk_muzzle = (local_px.x <= 2.5) && (body_y >= 12.0 && body_y <= 15.0);
		bool walk_feet = (local_px.y >= 28.0) || (local_px.x <= 5.5 && local_px.y >= 25.5);
		bool walk_tail = is_mask_dark(uv, tex_pixel_size) && ((local_px.x >= 25.0) || (local_px.x >= 22.0 && body_y < 14.5));
		return walk_ear || walk_muzzle || walk_feet || walk_tail;
	}
}

void fragment() {
	vec4 tex = texture(TEXTURE, UV);
	if (tex.a < 0.01) {
		discard;
	}

	float max_c = max(tex.r, max(tex.g, tex.b));
	float min_c = min(tex.r, min(tex.g, tex.b));
	float sat = max_c - min_c;

	vec3 out_rgb = tex.rgb;

	if (sat > 0.15) {
		// Chromatic pixels: blue eyes (#89dbff) or pink nose (#ffa6ec)
		if (tex.b > tex.r) {
			out_rgb = eye_color.rgb;
		} else {
			out_rgb = nose_color.rgb;
		}
	} else {
		float lum = tex.r;
		if (lum < 0.50) {
			// Dark eye pupil/lash (#737373) — preserve
			out_rgb = tex.rgb;
		} else {
			vec3 active_fur = fur_color.rgb;
			vec3 outline_fur = fur_color.rgb;

			vec2 tex_px = floor(UV / TEXTURE_PIXEL_SIZE + 0.0001);
			vec2 local_px = mod(tex_px, vec2(32.0, 32.0));
			bool is_walk = tex_px.y >= 32.0;

			if (pattern_mode == 1) {
				// Tuxedo: use cat_black_and_white.png dark patches as mask
				if (is_mask_dark(UV, TEXTURE_PIXEL_SIZE)) {
					active_fur = secondary_color.rgb;
					outline_fur = secondary_color.rgb;
				}
			} else if (pattern_mode == 2) {
				// Tabby: apply pure stripes (R) and light chest/belly (G) from cat_striped_mask.png;
				// all shadows (ear holes, paw shadows, space between paws, chin) come cleanly from cat_white.png's lum
				vec4 sm = texture(striped_mask, UV);
				if (sm.r > 0.5) {
					active_fur = secondary_color.rgb;
				} else if (sm.g > 0.5) {
					active_fur = tertiary_color.rgb;
				}
			} else if (pattern_mode == 3) {
				// Calico: split Tuxedo mask patches between secondary and tertiary colors
				if (is_mask_dark(UV, TEXTURE_PIXEL_SIZE)) {
					bool use_secondary = (local_px.x + local_px.y * 0.6 < 24.0);
					if (is_walk) {
						float walk_frame = floor(tex_px.x / 32.0);
						float body_y = local_px.y + ((walk_frame >= 1.5 && walk_frame <= 4.5) ? 1.0 : 0.0);
						bool is_walk_tail = (local_px.x >= 25.0) || (local_px.x >= 22.0 && body_y < 14.5);
						if (is_walk_tail) {
							// Black tip on the tail, consistent facing both directions
							use_secondary = (body_y <= 5.5);
						} else if (flip_calico) {
							use_secondary = !use_secondary;
						}
					} else if (local_px.x >= 23.5 && local_px.y >= 15.5 && local_px.y <= 20.5) {
						// Matching black tip on the sitting idle tail
						use_secondary = true;
					}
					if (use_secondary) {
						active_fur = secondary_color.rgb;
						outline_fur = secondary_color.rgb;
					} else {
						active_fur = tertiary_color.rgb;
						outline_fur = tertiary_color.rgb;
					}
				}
			} else if (pattern_mode == 4) {
				// Siamese (Colorpoint): triangular dark ears, wide face mask, dark feet, dark tail
				// with a soft 1px 50%-blend gradient border around the dark points
				if (is_siamese_point(UV, TEXTURE_PIXEL_SIZE, tex_px, local_px, is_walk)) {
					active_fur = secondary_color.rgb;
					outline_fur = secondary_color.rgb;
				} else {
					bool in_belly_gap = !is_walk && (local_px.x >= 14.5 && local_px.x <= 16.5 && local_px.y >= 28.5 && local_px.y <= 30.5);
					if (!in_belly_gap) {
						bool near_point = false;
						vec2 offsets[4] = vec2[4](vec2(-1.0, 0.0), vec2(1.0, 0.0), vec2(0.0, -1.0), vec2(0.0, 1.0));
						for (int i = 0; i < 4; i++) {
							vec2 nl = local_px + offsets[i];
							if (nl.x >= 0.0 && nl.x <= 31.0 && nl.y >= 0.0 && nl.y <= 31.0) {
								if (is_siamese_point(UV + offsets[i] * TEXTURE_PIXEL_SIZE, TEXTURE_PIXEL_SIZE, tex_px + offsets[i], nl, is_walk)) {
									near_point = true;
									break;
								}
							}
						}
						if (near_point) {
							vec3 grad_col = mix(fur_color.rgb, secondary_color.rgb, 0.5);
							active_fur = grad_col;
							outline_fur = grad_col;
						}
					}
				}
			}

			if (lum < 0.68) {
				// Outline (#979797 = 0.59215686)
				float fur_luma = dot(outline_fur, vec3(0.299, 0.587, 0.114));
				out_rgb = outline_fur * mix(0.36, 0.59215686, fur_luma);
			} else {
				// Fur highlight + shading (#c6c6c6..#ffffff)
				out_rgb = active_fur * lum;
			}
		}
	}

	COLOR = vec4(out_rgb, tex.a) * v_modulate;
}
