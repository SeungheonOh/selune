///|
fn approx_eq(a : Double, b : Double, eps : Double) -> Bool {
  (a - b).abs() <= eps
}

///|
fn vec3_len(x : Double, y : Double, z : Double) -> Double {
  (x * x + y * y + z * z).sqrt()
}

///|
fn in_unit_rgb(r : Double, g : Double, b : Double) -> Bool {
  r >= 0.0 && r <= 1.0 && g >= 0.0 && g <= 1.0 && b >= 0.0 && b <= 1.0
}

///|
test "noon, midnight, dawn, and dusk sky/fog/lighting invariants" {
  let noon = compute_sky_uniforms(0.25, 4, 0.45, false, 96.0, 12.5)
  assert_true(approx_eq(noon.day_factor, 1.0, 1.0e-9))
  assert_true(approx_eq(noon.daylight, 1.0, 1.0e-9))
  assert_true(approx_eq(noon.twilight, 0.0, 1.0e-9))
  assert_true(approx_eq(noon.sun_vis, 1.0, 1.0e-9))
  assert_true(approx_eq(noon.night_vis, 0.0, 1.0e-9))
  assert_true(noon.sun_dir_y > 0.5)
  assert_true(noon.moon_dir_y < -0.5)
  assert_true(approx_eq(noon.fog_r, DAY_FOG_R, 1.0e-9))
  assert_true(approx_eq(noon.fog_g, DAY_FOG_G, 1.0e-9))
  assert_true(approx_eq(noon.fog_b, DAY_FOG_B, 1.0e-9))
  assert_true(approx_eq(noon.fog_end, 96.0, 1.0e-9))
  assert_true(approx_eq(noon.fog_start, 96.0 * 0.52, 1.0e-9))

  let midnight_new = compute_sky_uniforms(0.75, 0, 0.15, false, 96.0, 42.0)
  assert_true(approx_eq(midnight_new.day_factor, 0.0, 1.0e-9))
  assert_true(approx_eq(midnight_new.daylight, 0.15, 1.0e-9))
  assert_true(approx_eq(midnight_new.twilight, 0.0, 1.0e-9))
  assert_true(approx_eq(midnight_new.sun_vis, 0.0, 1.0e-9))
  assert_true(approx_eq(midnight_new.night_vis, 1.0, 1.0e-9))
  assert_true(midnight_new.sun_dir_y < -0.5)
  assert_true(midnight_new.moon_dir_y > 0.5)
  assert_true(approx_eq(midnight_new.fog_r, NIGHT_FOG_R, 1.0e-9))
  assert_true(approx_eq(midnight_new.fog_g, NIGHT_FOG_G, 1.0e-9))
  assert_true(approx_eq(midnight_new.fog_b, NIGHT_FOG_B, 1.0e-9))
  assert_true(noon.fog_r > midnight_new.fog_r)
  assert_true(noon.fog_g > midnight_new.fog_g)
  assert_true(noon.fog_b > midnight_new.fog_b)
  // Viewmodel floor stays readable even at New Moon midnight
  assert_true(midnight_new.viewmodel_day_factor >= VIEWMODEL_MIN_DAY_FACTOR)
  assert_true(midnight_new.viewmodel_daylight >= VIEWMODEL_MIN_DAYLIGHT)

  // Dawn (tod = 0.0) and dusk (tod = 0.5) sit in the twilight band
  let dawn = compute_sky_uniforms(0.0, 2, 0.30, false, 96.0, 5.0)
  let dusk = compute_sky_uniforms(0.5, 2, 0.30, false, 96.0, 5.0)
  assert_true(dawn.day_factor > 0.3 && dawn.day_factor < 0.6)
  assert_true(approx_eq(dawn.day_factor, dusk.day_factor, 1.0e-9))
  assert_true(dawn.twilight > 0.8)
  assert_true(dusk.twilight > 0.8)
  assert_true(approx_eq(dawn.sun_dir_y, 0.0, 1.0e-9))
  assert_true(approx_eq(dusk.sun_dir_y, 0.0, 1.0e-9))
  // Sun rises on +X at dawn and sets on -X at dusk
  assert_true(dawn.sun_dir_x > 0.0)
  assert_true(dusk.sun_dir_x < 0.0)
  // Twilight lifts warm red component at the horizon compared to pure zenith
  assert_true(dawn.horizon_r > dawn.zenith_r + 0.3)
}

///|
test "sun and moon directions are unit length and antipodal across full day sweep" {
  for step = 0; step < 240; step = step + 1 {
    let tod = step.to_double() / 240.0
    let u = compute_sky_uniforms(
      tod,
      step % 8,
      lunar_night_brightness(step % 8),
      step % 5 == 0,
      96.0,
      step.to_double() * 0.25,
    )
    let sun_len = vec3_len(u.sun_dir_x, u.sun_dir_y, u.sun_dir_z)
    let moon_len = vec3_len(u.moon_dir_x, u.moon_dir_y, u.moon_dir_z)
    assert_true(approx_eq(sun_len, 1.0, 1.0e-9))
    assert_true(approx_eq(moon_len, 1.0, 1.0e-9))
    let dot = u.sun_dir_x * u.moon_dir_x +
      u.sun_dir_y * u.moon_dir_y +
      u.sun_dir_z * u.moon_dir_z
    assert_true(approx_eq(dot, -1.0, 1.0e-9))
    assert_true(u.day_factor >= 0.0 && u.day_factor <= 1.0)
    assert_true(u.daylight >= u.night_brightness - 1.0e-12 && u.daylight <= 1.0)
    assert_true(u.twilight >= 0.0 && u.twilight <= 1.0)
    assert_true(in_unit_rgb(u.fog_r, u.fog_g, u.fog_b))
    assert_true(in_unit_rgb(u.surface_fog_r, u.surface_fog_g, u.surface_fog_b))
    assert_true(in_unit_rgb(u.horizon_r, u.horizon_g, u.horizon_b))
    assert_true(in_unit_rgb(u.zenith_r, u.zenith_g, u.zenith_b))
    assert_true(u.fog_start > 0.0 && u.fog_start < u.fog_end)
  }
}

///|
test "8 Selune lunar phases drive night brightness, star scale, halo, and moon lift" {
  assert_eq(lunar_phase_name(0), "New Moon")
  assert_eq(lunar_phase_name(1), "Waxing Crescent")
  assert_eq(lunar_phase_name(2), "First Quarter")
  assert_eq(lunar_phase_name(3), "Waxing Gibbous")
  assert_eq(lunar_phase_name(4), "Full Selûne")
  assert_eq(lunar_phase_name(5), "Waning Gibbous")
  assert_eq(lunar_phase_name(6), "Last Quarter")
  assert_eq(lunar_phase_name(7), "Waning Crescent")
  assert_eq(lunar_phase_name(-1), "Waning Crescent")
  assert_eq(lunar_phase_name(12), "Full Selûne")

  assert_true(approx_eq(lunar_night_brightness(0), 0.15, 1.0e-9))
  assert_true(approx_eq(lunar_night_brightness(4), 0.45, 1.0e-9))
  assert_true(
    approx_eq(lunar_night_brightness(1), lunar_night_brightness(7), 1.0e-9),
  )
  assert_true(
    approx_eq(lunar_night_brightness(2), lunar_night_brightness(6), 1.0e-9),
  )
  assert_true(
    approx_eq(lunar_night_brightness(3), lunar_night_brightness(5), 1.0e-9),
  )

  let new_moon = compute_sky_uniforms(0.75, 0, -1.0, false, 96.0, 10.0)
  let full_moon = compute_sky_uniforms(0.75, 4, -1.0, false, 96.0, 10.0)
  assert_true(approx_eq(new_moon.night_brightness, 0.15, 1.0e-9))
  assert_true(approx_eq(full_moon.night_brightness, 0.45, 1.0e-9))
  // Dimmer moon yields sharper starfield, weaker moonglow halo, darker night sky
  assert_true(approx_eq(new_moon.star_scale, STAR_SCALE_NEW_MOON, 1.0e-9))
  assert_true(approx_eq(full_moon.star_scale, STAR_SCALE_FULL_MOON, 1.0e-9))
  assert_true(new_moon.star_scale > full_moon.star_scale)
  assert_true(approx_eq(new_moon.moon_halo_strength, MOON_HALO_MIN, 1.0e-9))
  assert_true(approx_eq(full_moon.moon_halo_strength, MOON_HALO_MAX, 1.0e-9))
  assert_true(full_moon.moon_lift > new_moon.moon_lift)
  assert_true(full_moon.zenith_b > new_moon.zenith_b)
  assert_true(full_moon.daylight > new_moon.daylight)
}

///|
test "underwater state tightens fog range and applies deep teal tint" {
  let air = compute_sky_uniforms(0.25, 4, 0.45, false, 96.0, 3.0)
  let water = compute_sky_uniforms(0.25, 4, 0.45, true, 96.0, 3.0)

  assert_eq(air.eye_in_water, false)
  assert_true(approx_eq(air.in_water, 0.0, 1.0e-9))
  assert_true(approx_eq(air.underwater_tint_alpha, 0.0, 1.0e-9))

  assert_eq(water.eye_in_water, true)
  assert_true(approx_eq(water.in_water, 1.0, 1.0e-9))
  assert_true(approx_eq(water.fog_start, UNDERWATER_FOG_START, 1.0e-9))
  assert_true(approx_eq(water.fog_end, UNDERWATER_FOG_END, 1.0e-9))
  assert_true(approx_eq(water.fog_r, UNDERWATER_TINT_R, 1.0e-9))
  assert_true(approx_eq(water.fog_g, UNDERWATER_TINT_G, 1.0e-9))
  assert_true(approx_eq(water.fog_b, UNDERWATER_TINT_B, 1.0e-9))
  assert_true(approx_eq(water.underwater_tint_r, UNDERWATER_TINT_R, 1.0e-9))
  assert_true(approx_eq(water.underwater_tint_g, UNDERWATER_TINT_G, 1.0e-9))
  assert_true(approx_eq(water.underwater_tint_b, UNDERWATER_TINT_B, 1.0e-9))
  assert_true(
    approx_eq(water.underwater_tint_alpha, UNDERWATER_SKY_MIX, 1.0e-9),
  )
  assert_true(water.fog_end < air.fog_end)
  assert_true(water.fog_start < air.fog_start)
  // Surface fog distance preserved for chunk culling
  assert_true(approx_eq(water.surface_fog_end, air.surface_fog_end, 1.0e-9))
  assert_true(
    approx_eq(water.chunk_cull_dist_sq(), air.chunk_cull_dist_sq(), 1.0e-9),
  )
  // Sky dome shifts strongly toward underwater teal
  assert_true(water.horizon_r < air.horizon_r * 0.5)
  assert_true(water.zenith_b < air.zenith_b)
}

///|
test "render distance clamping, non-finite sanitization, and chunk light floor" {
  let tiny = compute_sky_uniforms(0.25, 0, 0.15, false, 12.0, 0.0)
  assert_true(approx_eq(tiny.render_dist, MIN_RENDER_DIST, 1.0e-9))
  assert_true(approx_eq(tiny.fog_end, MIN_FOG_END, 1.0e-9))
  assert_true(approx_eq(tiny.fog_start, MIN_FOG_END * FOG_START_RATIO, 1.0e-9))

  let huge = compute_sky_uniforms(0.25, 0, 0.15, false, 999.0, 0.0)
  assert_true(approx_eq(huge.render_dist, MAX_RENDER_DIST, 1.0e-9))
  assert_true(approx_eq(huge.fog_end, MAX_RENDER_DIST, 1.0e-9))

  let nan_val = 0.0 / 0.0
  let safe = compute_sky_uniforms(
    nan_val, -11, nan_val, false, nan_val, nan_val,
  )
  assert_true(approx_eq(safe.tod, 0.25, 1.0e-9))
  assert_eq(safe.lunar_phase, 5)
  assert_true(approx_eq(safe.render_dist, DEFAULT_RENDER_DIST, 1.0e-9))
  assert_true(approx_eq(safe.time_sec, 0.0, 1.0e-9))
  assert_true(approx_eq(safe.day_factor, 1.0, 1.0e-9))

  // Design §5 chunk lighting floor: max(0.055, max(b/15, s/15 * daylight))
  assert_true(
    approx_eq(
      compute_chunk_light_floor(0, 0, 0.15),
      CHUNK_MIN_LIGHT_FLOOR,
      1.0e-9,
    ),
  )
  assert_true(approx_eq(compute_chunk_light_floor(15, 0, 0.15), 1.0, 1.0e-9))
  assert_true(approx_eq(compute_chunk_light_floor(0, 15, 0.45), 0.45, 1.0e-9))
  assert_true(approx_eq(compute_chunk_light_floor(12, 15, 0.45), 0.8, 1.0e-9))
}

///|
test "pack_uniforms exports all 32 slots in exact layout with finite values" {
  let u = compute_sky_uniforms(0.48, 3, 0.375, true, 80.0, 17.25)
  let packed = u.pack_uniforms()
  assert_eq(packed.length(), PACKED_UNIFORM_LEN)
  for i = 0; i < PACKED_UNIFORM_LEN; i = i + 1 {
    assert_true(!packed[i].is_nan() && !packed[i].is_inf())
  }
  assert_eq(packed[PACKED_SUN_DIR_X], u.sun_dir_x)
  assert_eq(packed[PACKED_SUN_DIR_Y], u.sun_dir_y)
  assert_eq(packed[PACKED_SUN_DIR_Z], u.sun_dir_z)
  assert_eq(packed[PACKED_DAY_FACTOR], u.day_factor)
  assert_eq(packed[PACKED_MOON_DIR_X], u.moon_dir_x)
  assert_eq(packed[PACKED_MOON_DIR_Y], u.moon_dir_y)
  assert_eq(packed[PACKED_MOON_DIR_Z], u.moon_dir_z)
  assert_eq(packed[PACKED_DAYLIGHT], u.daylight)
  assert_eq(packed[PACKED_FOG_R], u.fog_r)
  assert_eq(packed[PACKED_FOG_G], u.fog_g)
  assert_eq(packed[PACKED_FOG_B], u.fog_b)
  assert_eq(packed[PACKED_FOG_START], u.fog_start)
  assert_eq(packed[PACKED_FOG_END], u.fog_end)
  assert_eq(packed[PACKED_LUNAR_PHASE], u.lunar_phase.to_double())
  assert_eq(packed[PACKED_NIGHT_BRIGHTNESS], u.night_brightness)
  assert_eq(packed[PACKED_STAR_SCALE], u.star_scale)
  assert_eq(packed[PACKED_UNDERWATER_TINT_R], u.underwater_tint_r)
  assert_eq(packed[PACKED_UNDERWATER_TINT_G], u.underwater_tint_g)
  assert_eq(packed[PACKED_UNDERWATER_TINT_B], u.underwater_tint_b)
  assert_eq(packed[PACKED_UNDERWATER_TINT_ALPHA], u.underwater_tint_alpha)
  assert_eq(packed[PACKED_IN_WATER], u.in_water)
  assert_eq(packed[PACKED_TWILIGHT], u.twilight)
  assert_eq(packed[PACKED_MOON_LIFT], u.moon_lift)
  assert_eq(packed[PACKED_MOON_HALO_STRENGTH], u.moon_halo_strength)
  assert_eq(packed[PACKED_TIME_SEC], u.time_sec)
  assert_eq(packed[PACKED_HORIZON_R], u.horizon_r)
  assert_eq(packed[PACKED_HORIZON_G], u.horizon_g)
  assert_eq(packed[PACKED_HORIZON_B], u.horizon_b)
  assert_eq(packed[PACKED_ZENITH_R], u.zenith_r)
  assert_eq(packed[PACKED_ZENITH_G], u.zenith_g)
  assert_eq(packed[PACKED_ZENITH_B], u.zenith_b)
  assert_eq(packed[PACKED_VIEWMODEL_DAYLIGHT], u.viewmodel_daylight)
}

///|
test "all WebGL2 shaders start with #version 300 es and pass full validation" {
  let all = all_shader_programs()
  let uniq = unique_shader_programs()
  assert_eq(all.length(), 11)
  assert_eq(uniq.length(), 6)

  for spec in all {
    assert_true(spec.vertex_source.has_prefix("#version 300 es\n"))
    assert_true(spec.fragment_source.has_prefix("#version 300 es\n"))
    let res = validate_shader_program(spec)
    assert_eq(res.errors, [])
    assert_true(res.ok)
  }

  let reg = validate_all_shaders()
  assert_eq(reg.errors, [])
  assert_true(reg.ok)

  // Typed accessors and pass_mode bindings
  assert_eq(sky_vertex_shader(), shader_program(Sky).vertex_source)
  assert_eq(sky_fragment_shader(), shader_program(Sky).fragment_source)
  assert_eq(terrain_vertex_shader(), shader_program(Terrain).vertex_source)
  assert_eq(terrain_fragment_shader(), shader_program(Terrain).fragment_source)
  assert_eq(cutout_fragment_shader(), shader_program(Cutout).fragment_source)
  assert_eq(water_fragment_shader(), shader_program(Water).fragment_source)
  assert_eq(glass_fragment_shader(), shader_program(Glass).fragment_source)
  assert_eq(
    crack_overlay_fragment_shader(),
    shader_program(CrackOverlay).fragment_source,
  )
  assert_eq(
    viewmodel_fragment_shader(),
    shader_program(Viewmodel).fragment_source,
  )
  assert_eq(
    entities_mob_vertex_shader(),
    shader_program(EntitiesMob).vertex_source,
  )
  assert_eq(
    entities_mob_fragment_shader(),
    shader_program(EntitiesMob).fragment_source,
  )
  assert_eq(
    entities_item_vertex_shader(),
    shader_program(EntitiesItem).vertex_source,
  )
  assert_eq(
    entities_item_fragment_shader(),
    shader_program(EntitiesItem).fragment_source,
  )
  assert_eq(wireframe_vertex_shader(), shader_program(Wireframe).vertex_source)
  assert_eq(
    wireframe_fragment_shader(),
    shader_program(Wireframe).fragment_source,
  )
  assert_eq(particle_vertex_shader(), shader_program(Particles).vertex_source)
  assert_eq(
    particle_fragment_shader(),
    shader_program(Particles).fragment_source,
  )

  assert_eq(shader_program(Terrain).pass_mode, PASS_MODE_SOLID)
  assert_eq(shader_program(Water).pass_mode, PASS_MODE_WATER)
  assert_eq(shader_program(Glass).pass_mode, PASS_MODE_GLASS)
  assert_eq(shader_program(Viewmodel).pass_mode, PASS_MODE_VIEWMODEL)
  assert_eq(shader_program(Cutout).pass_mode, PASS_MODE_CUTOUT)
  assert_eq(shader_program(CrackOverlay).pass_mode, PASS_MODE_CRACK_OVERLAY)
}

///|
test "shader sanity checker rejects malformed headers, delimiters, legacy ES1, and linkage errors" {
  // Missing #version 300 es on line 1 (leading newline is illegal in GLSL ES 3.00)
  let bad_header = validate_shader_source(
    "\n#version 300 es\nprecision highp float;\nvoid main() { gl_Position = vec4(0.0); }\n",
    Vertex,
  )
  assert_true(!bad_header.ok)

  // Unbalanced brace
  let bad_brace = validate_shader_source(
    "#version 300 es\nprecision highp float;\nout vec4 fragColor;\nvoid main() { fragColor = vec4(1.0);\n",
    Fragment,
  )
  assert_true(!bad_brace.ok)

  // Legacy GLSL ES 1.00 gl_FragColor and varying
  let legacy_fs = validate_shader_source(
    "#version 300 es\nprecision highp float;\nvarying vec2 v_uv;\nvoid main() { gl_FragColor = vec4(1.0); }\n",
    Fragment,
  )
  assert_true(!legacy_fs.ok)
  assert_true(legacy_fs.errors.length() >= 3)

  // Unterminated block comment
  let bad_comment = validate_shader_source(
    "#version 300 es\nprecision highp float;\n/* unterminated\nvoid main() { gl_Position = vec4(0.0); }\n",
    Vertex,
  )
  assert_true(!bad_comment.ok)

  // Mismatched VS out -> FS in varying and missing required uniform
  let broken_prog : ShaderProgramSpec = {
    id: Wireframe,
    name: "broken_test",
    pass_index: 6,
    pass_mode: 0.0,
    vertex_source: "#version 300 es\nprecision highp float;\nvoid main() { gl_Position = vec4(0.0); }\n",
    fragment_source: "#version 300 es\nprecision highp float;\nin float v_missing;\nout vec4 fragColor;\nvoid main() { fragColor = vec4(v_missing); }\n",
    required_uniforms: ["u_notDeclared"],
  }
  let prog_res = validate_shader_program(broken_prog)
  assert_true(!prog_res.ok)
  assert_eq(prog_res.errors.length(), 2)

  // Missing gl_Position in vertex shader & deprecated attribute
  let bad_vs = validate_shader_source(
    "#version 300 es\nprecision highp float;\nattribute vec3 a_pos;\nvoid main() {}\n",
    Vertex,
  )
  assert_true(!bad_vs.ok)
  assert_true(bad_vs.errors.length() >= 2)
}

///|
test "peak twilight, sky dome sampling, and highlight pulse bounds" {
  // Exact peak twilight occurs where sin(angle) = 0.045 => day_factor = 0.5, twilight = 1.0
  let peak_tod = @math.asin(0.045) / (2.0 * @math.PI)
  let peak = compute_sky_uniforms(peak_tod, 4, 0.45, false, 96.0, 0.0)
  assert_true(approx_eq(peak.day_factor, 0.5, 1.0e-9))
  assert_true(approx_eq(peak.twilight, 1.0, 1.0e-9))

  let (hr, hg, hb) = peak.sample_sky_color(0.0)
  let (zr, zg, zb) = peak.sample_sky_color(1.0)
  let (nr, ng, nb) = peak.sample_sky_color(-1.0)
  assert_true(approx_eq(hr, peak.horizon_r, 1.0e-9))
  assert_true(approx_eq(hg, peak.horizon_g, 1.0e-9))
  assert_true(approx_eq(hb, peak.horizon_b, 1.0e-9))
  assert_true(approx_eq(zr, peak.zenith_r, 1.0e-9))
  assert_true(approx_eq(zg, peak.zenith_g, 1.0e-9))
  assert_true(approx_eq(zb, peak.zenith_b, 1.0e-9))
  assert_true(in_unit_rgb(nr, ng, nb))

  // Highlight face pulse stays within [0.10, 0.18] over all time_sec
  for k = 0; k < 64; k = k + 1 {
    let t = k.to_double() * 0.125
    let u = compute_sky_uniforms(0.25, 1, 0.225, false, 96.0, t)
    assert_true(u.highlight_pulse >= 0.10 - 1.0e-9)
    assert_true(u.highlight_pulse <= 0.18 + 1.0e-9)
  }
}

///|
test "shader sources preserve key SeluneCraft v2 GLSL ES 3.00 features" {
  let sky_fs = sky_fragment_shader()
  assert_true(sky_fs.contains("lunarPhaseMask"))
  assert_true(sky_fs.contains("cloudFbm"))
  assert_true(sky_fs.contains("starScale"))
  assert_true(sky_fs.contains("u_lunarPhase"))
  assert_true(sky_fs.contains("u_nightBrightness"))

  let chunk_fs = terrain_fragment_shader()
  assert_true(chunk_fs.contains("textureGrad"))
  assert_true(chunk_fs.contains("u_passMode"))
  assert_true(chunk_fs.contains("edgeFog"))
  assert_true(chunk_fs.contains("fresnel"))

  assert_true(entities_mob_fragment_shader().contains("max(0.32, u_daylight)"))
  assert_true(entities_item_fragment_shader().contains("max(0.38, u_daylight)"))
}
