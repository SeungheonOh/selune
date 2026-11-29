///|
/// Pure-MoonBit 9-pass sky, sun, 8-lunar-phase Selûne moon, fog, horizon,
/// underwater, and lighting uniform kernel (ported from `web/webgl.js`).

///|
pub const PASS_COUNT : Int32 = 9

///|
pub const LUNAR_PHASE_COUNT : Int32 = 8

///|
pub const NIGHT_BRIGHTNESS_MIN : Double = 0.15

///|
pub const NIGHT_BRIGHTNESS_MAX : Double = 0.45

///|
pub const MIN_RENDER_DIST : Double = 36.0

///|
pub const MAX_RENDER_DIST : Double = 128.0

///|
pub const DEFAULT_RENDER_DIST : Double = 96.0

///|
pub const MIN_FOG_END : Double = 40.0

///|
pub const FOG_START_RATIO : Double = 0.52

///|
pub const UNDERWATER_FOG_START : Double = 6.0

///|
pub const UNDERWATER_FOG_END : Double = 28.0

///|
pub const UNDERWATER_TINT_R : Double = 0.04

///|
pub const UNDERWATER_TINT_G : Double = 0.24

///|
pub const UNDERWATER_TINT_B : Double = 0.36

///|
pub const UNDERWATER_SKY_MIX : Double = 0.74

///|
pub const DAY_FOG_R : Double = 0.74

///|
pub const DAY_FOG_G : Double = 0.87

///|
pub const DAY_FOG_B : Double = 0.98

///|
pub const NIGHT_FOG_R : Double = 0.078

///|
pub const NIGHT_FOG_G : Double = 0.133

///|
pub const NIGHT_FOG_B : Double = 0.239

///|
pub const STAR_SCALE_NEW_MOON : Double = 1.25

///|
pub const STAR_SCALE_FULL_MOON : Double = 0.78

///|
pub const MOON_HALO_MIN : Double = 0.16

///|
pub const MOON_HALO_MAX : Double = 0.48

///|
pub const VIEWMODEL_MIN_DAY_FACTOR : Double = 0.35

///|
pub const VIEWMODEL_MIN_DAYLIGHT : Double = 0.55

///|
pub const CHUNK_MIN_LIGHT_FLOOR : Double = 0.055

///|
pub const MOB_MIN_DAYLIGHT : Double = 0.32

///|
pub const ITEM_MIN_DAYLIGHT : Double = 0.38

///|
/// Length of the flat `FixedArray[Double]` returned by `pack_uniforms`.
pub const PACKED_UNIFORM_LEN : Int32 = 32

///|
pub const PACKED_SUN_DIR_X : Int32 = 0

///|
pub const PACKED_SUN_DIR_Y : Int32 = 1

///|
pub const PACKED_SUN_DIR_Z : Int32 = 2

///|
pub const PACKED_DAY_FACTOR : Int32 = 3

///|
pub const PACKED_MOON_DIR_X : Int32 = 4

///|
pub const PACKED_MOON_DIR_Y : Int32 = 5

///|
pub const PACKED_MOON_DIR_Z : Int32 = 6

///|
pub const PACKED_DAYLIGHT : Int32 = 7

///|
pub const PACKED_FOG_R : Int32 = 8

///|
pub const PACKED_FOG_G : Int32 = 9

///|
pub const PACKED_FOG_B : Int32 = 10

///|
pub const PACKED_FOG_START : Int32 = 11

///|
pub const PACKED_FOG_END : Int32 = 12

///|
pub const PACKED_LUNAR_PHASE : Int32 = 13

///|
pub const PACKED_NIGHT_BRIGHTNESS : Int32 = 14

///|
pub const PACKED_STAR_SCALE : Int32 = 15

///|
pub const PACKED_UNDERWATER_TINT_R : Int32 = 16

///|
pub const PACKED_UNDERWATER_TINT_G : Int32 = 17

///|
pub const PACKED_UNDERWATER_TINT_B : Int32 = 18

///|
pub const PACKED_UNDERWATER_TINT_ALPHA : Int32 = 19

///|
pub const PACKED_IN_WATER : Int32 = 20

///|
pub const PACKED_TWILIGHT : Int32 = 21

///|
pub const PACKED_MOON_LIFT : Int32 = 22

///|
pub const PACKED_MOON_HALO_STRENGTH : Int32 = 23

///|
pub const PACKED_TIME_SEC : Int32 = 24

///|
pub const PACKED_HORIZON_R : Int32 = 25

///|
pub const PACKED_HORIZON_G : Int32 = 26

///|
pub const PACKED_HORIZON_B : Int32 = 27

///|
pub const PACKED_ZENITH_R : Int32 = 28

///|
pub const PACKED_ZENITH_G : Int32 = 29

///|
pub const PACKED_ZENITH_B : Int32 = 30

///|
pub const PACKED_VIEWMODEL_DAYLIGHT : Int32 = 31

///|
/// Per-frame uniforms for all WebGL2 sky, terrain, entity, overlay, and water passes.
#derive(Debug, Eq)
pub(all) struct SkyFrameUniforms {
  tod : Double
  lunar_phase : Int32
  night_brightness : Double
  eye_in_water : Bool
  in_water : Double
  render_dist : Double
  time_sec : Double
  sun_dir_x : Double
  sun_dir_y : Double
  sun_dir_z : Double
  moon_dir_x : Double
  moon_dir_y : Double
  moon_dir_z : Double
  day_factor : Double
  daylight : Double
  twilight : Double
  sun_vis : Double
  night_vis : Double
  moon_lift : Double
  moon_halo_strength : Double
  star_scale : Double
  fog_r : Double
  fog_g : Double
  fog_b : Double
  fog_start : Double
  fog_end : Double
  surface_fog_r : Double
  surface_fog_g : Double
  surface_fog_b : Double
  surface_fog_start : Double
  surface_fog_end : Double
  horizon_r : Double
  horizon_g : Double
  horizon_b : Double
  zenith_r : Double
  zenith_g : Double
  zenith_b : Double
  underwater_tint_r : Double
  underwater_tint_g : Double
  underwater_tint_b : Double
  underwater_tint_alpha : Double
  viewmodel_day_factor : Double
  viewmodel_daylight : Double
  highlight_pulse : Double
}

///|
fn clamp_d(x : Double, lo : Double, hi : Double) -> Double {
  if x < lo {
    lo
  } else if x > hi {
    hi
  } else {
    x
  }
}

///|
fn lerp_d(a : Double, b : Double, t : Double) -> Double {
  a + (b - a) * t
}

///|
fn smoothstep_d(edge0 : Double, edge1 : Double, x : Double) -> Double {
  if edge1 == edge0 {
    return if x < edge0 { 0.0 } else { 1.0 }
  }
  let t = clamp_d((x - edge0) / (edge1 - edge0), 0.0, 1.0)
  t * t * (3.0 - 2.0 * t)
}

///|
/// Wraps `tod` into `[0.0, 1.0)`. Non-finite inputs fall back to noon (`0.25`).
pub fn wrap_tod(tod : Double) -> Double {
  if tod.is_nan() || tod.is_inf() {
    return 0.25
  }
  let frac = tod - @math.floor(tod)
  if frac < 0.0 {
    frac + 1.0
  } else if frac >= 1.0 {
    0.0
  } else {
    frac
  }
}

///|
/// Normalizes any signed integer lunar phase index into `0..7`.
pub fn normalize_lunar_phase(phase : Int32) -> Int32 {
  (phase % LUNAR_PHASE_COUNT + LUNAR_PHASE_COUNT) % LUNAR_PHASE_COUNT
}

///|
/// Display name for each of Selûne's 8 lunar phases (`0..7`).
pub fn lunar_phase_name(phase : Int32) -> String {
  match normalize_lunar_phase(phase) {
    0 => "New Moon"
    1 => "Waxing Crescent"
    2 => "First Quarter"
    3 => "Waxing Gibbous"
    4 => "Full Selûne"
    5 => "Waning Gibbous"
    6 => "Last Quarter"
    _ => "Waning Crescent"
  }
}

///|
/// Computes Selûne night brightness in `[0.15, 0.45]` from lunar phase `0..7`
/// (`0 = New Moon -> 0.15`, `4 = Full Selûne -> 0.45`).
pub fn lunar_night_brightness(phase : Int32) -> Double {
  let p = normalize_lunar_phase(phase).to_double()
  NIGHT_BRIGHTNESS_MIN +
  (NIGHT_BRIGHTNESS_MAX - NIGHT_BRIGHTNESS_MIN) *
  (1.0 - ((p - 4.0) / 4.0).abs())
}

///|
/// Clamps render distance in blocks to `[36.0, 128.0]` (default `96.0`).
pub fn clamp_render_dist(render_dist : Double) -> Double {
  if render_dist.is_nan() || render_dist.is_inf() || render_dist <= 0.0 {
    DEFAULT_RENDER_DIST
  } else {
    clamp_d(render_dist, MIN_RENDER_DIST, MAX_RENDER_DIST)
  }
}

///|
/// Computes the normalized sun direction vector for time-of-day `tod`.
/// `tod = 0.0` dawn, `0.25` noon (highest), `0.5` dusk, `0.75` midnight (lowest).
pub fn compute_sun_dir(tod : Double) -> (Double, Double, Double) {
  let angle = wrap_tod(tod) * 2.0 * @math.PI
  let sx = @math.cos(angle) * 0.82
  let sy = @math.sin(angle) * 0.64
  let sz = -0.76
  let len = (sx * sx + sy * sy + sz * sz).sqrt()
  if len <= 0.0 {
    (0.0, 1.0, 0.0)
  } else {
    (sx / len, sy / len, sz / len)
  }
}

///|
/// Computes the normalized Selûne moon direction antipodal to the sun vector.
pub fn compute_moon_dir(
  sun_dir_x : Double,
  sun_dir_y : Double,
  sun_dir_z : Double,
) -> (Double, Double, Double) {
  let mx = -sun_dir_x
  let my = -sun_dir_y
  let mz = -sun_dir_z
  let len = (mx * mx + my * my + mz * mz).sqrt()
  if len <= 0.0 {
    (0.0, -1.0, 0.0)
  } else {
    (mx / len, my / len, mz / len)
  }
}

///|
/// Computes smooth `day_factor` in `[0.0, 1.0]` from `tod`.
pub fn compute_day_factor(tod : Double) -> Double {
  let angle = wrap_tod(tod) * 2.0 * @math.PI
  clamp_d((@math.sin(angle) + 0.28) / 0.65, 0.0, 1.0)
}

///|
/// Computes horizon twilight glow intensity in `[0.0, 1.0]`, peaking at `day_factor = 0.5`.
pub fn compute_twilight(day_factor : Double) -> Double {
  let df = clamp_d(day_factor, 0.0, 1.0)
  clamp_d(1.0 - (df - 0.5).abs() * 2.2, 0.0, 1.0)
}

///|
/// Computes starfield visibility scale (`1.25` at New Moon .. `0.78` at Full Selûne).
/// Dimmer lunar phases produce sharper, brighter sky stars.
pub fn compute_star_scale(night_brightness : Double) -> Double {
  let t = clamp_d(
    (night_brightness - NIGHT_BRIGHTNESS_MIN) /
    (NIGHT_BRIGHTNESS_MAX - NIGHT_BRIGHTNESS_MIN),
    0.0,
    1.0,
  )
  lerp_d(STAR_SCALE_NEW_MOON, STAR_SCALE_FULL_MOON, t)
}

///|
/// Computes Selûne moon halo strength (`0.16` at New Moon .. `0.48` at Full Selûne).
pub fn compute_moon_halo_strength(night_brightness : Double) -> Double {
  let t = clamp_d(
    (night_brightness - NIGHT_BRIGHTNESS_MIN) /
    (NIGHT_BRIGHTNESS_MAX - NIGHT_BRIGHTNESS_MIN),
    0.0,
    1.0,
  )
  lerp_d(MOON_HALO_MIN, MOON_HALO_MAX, t)
}

///|
/// Evaluates the exact Design §5 chunk lighting floor:
/// `max(0.055, max(block_light / 15, (sky_light / 15) * daylight))`.
pub fn compute_chunk_light_floor(
  block_light : Int32,
  sky_light : Int32,
  daylight : Double,
) -> Double {
  let b_light = clamp_d(block_light.to_double() / 15.0, 0.0, 1.0)
  let s_light = clamp_d(sky_light.to_double() / 15.0, 0.0, 1.0)
  let dl = clamp_d(daylight, 0.0, 1.0)
  let sky_term = s_light * dl
  let floor_val = if b_light > sky_term { b_light } else { sky_term }
  if floor_val > CHUNK_MIN_LIGHT_FLOOR {
    floor_val
  } else {
    CHUNK_MIN_LIGHT_FLOOR
  }
}

///|
/// Evaluates the Pass 1 sky dome gradient color (including twilight horizon band
/// and underwater teal veil) for vertical ray component `dir_y` in `[-1.0, 1.0]`.
pub fn compute_sky_dome_color(
  day_factor : Double,
  night_brightness : Double,
  eye_in_water : Bool,
  dir_y : Double,
) -> (Double, Double, Double) {
  let df = clamp_d(day_factor, 0.0, 1.0)
  let nb = clamp_d(night_brightness, NIGHT_BRIGHTNESS_MIN, NIGHT_BRIGHTNESS_MAX)
  let dy = clamp_d(dir_y, -1.0, 1.0)
  let h = clamp_d(dy * 0.5 + 0.5, 0.0, 1.0)
  let one_minus_abs = 1.0 - dy.abs()
  let horizon = one_minus_abs * one_minus_abs * one_minus_abs * one_minus_abs

  let day_t_hi = smoothstep_d(0.5, 0.95, h)
  let day_t_lo = smoothstep_d(0.45, 0.72, h)
  let day_r = lerp_d(0.74, lerp_d(0.39, 0.14, day_t_hi), day_t_lo)
  let day_g = lerp_d(0.87, lerp_d(0.66, 0.36, day_t_hi), day_t_lo)
  let day_b = lerp_d(0.98, lerp_d(0.92, 0.72, day_t_hi), day_t_lo)

  let moon_lift = 0.72 + nb * 0.95
  let night_t_hi = smoothstep_d(0.5, 0.95, h)
  let night_t_lo = smoothstep_d(0.42, 0.75, h)
  let night_r = lerp_d(0.076, lerp_d(0.049, 0.025, night_t_hi), night_t_lo) *
    moon_lift
  let night_g = lerp_d(0.132, lerp_d(0.080, 0.041, night_t_hi), night_t_lo) *
    moon_lift
  let night_b = lerp_d(0.238, lerp_d(0.154, 0.082, night_t_hi), night_t_lo) *
    moon_lift

  let twilight = compute_twilight(df)
  let mut r = lerp_d(night_r, day_r, df) + twilight * horizon * 0.62 * 0.78
  let mut g = lerp_d(night_g, day_g, df) + twilight * horizon * 0.29 * 0.78
  let mut b = lerp_d(night_b, day_b, df) + twilight * horizon * 0.36 * 0.78

  if eye_in_water {
    r = lerp_d(r, UNDERWATER_TINT_R, UNDERWATER_SKY_MIX)
    g = lerp_d(g, UNDERWATER_TINT_G, UNDERWATER_SKY_MIX)
    b = lerp_d(b, UNDERWATER_TINT_B, UNDERWATER_SKY_MIX)
  }

  (clamp_d(r, 0.0, 1.0), clamp_d(g, 0.0, 1.0), clamp_d(b, 0.0, 1.0))
}

///|
/// Computes all sky, sun, 8-lunar-phase Selûne moon, fog, horizon, underwater,
/// and lighting uniforms for a single rendered frame.
pub fn compute_sky_uniforms(
  tod : Double,
  lunar_phase : Int32,
  night_brightness : Double,
  eye_in_water : Bool,
  render_dist : Double,
  time_sec : Double,
) -> SkyFrameUniforms {
  let wrapped_tod = wrap_tod(tod)
  let phase = normalize_lunar_phase(lunar_phase)
  let nb = if night_brightness.is_nan() ||
    night_brightness.is_inf() ||
    night_brightness < 0.0 {
    lunar_night_brightness(phase)
  } else {
    clamp_d(night_brightness, NIGHT_BRIGHTNESS_MIN, NIGHT_BRIGHTNESS_MAX)
  }
  let safe_rd = clamp_render_dist(render_dist)
  let safe_time = if time_sec.is_nan() || time_sec.is_inf() {
    0.0
  } else {
    time_sec
  }

  let (sun_dir_x, sun_dir_y, sun_dir_z) = compute_sun_dir(wrapped_tod)
  let (moon_dir_x, moon_dir_y, moon_dir_z) = compute_moon_dir(
    sun_dir_x, sun_dir_y, sun_dir_z,
  )

  let day_factor = compute_day_factor(wrapped_tod)
  let daylight = clamp_d(nb + (1.0 - nb) * day_factor, 0.0, 1.0)
  let twilight = compute_twilight(day_factor)
  let sun_vis = smoothstep_d(0.18, 0.62, day_factor)
  let night_vis = 1.0 - smoothstep_d(0.18, 0.70, day_factor)
  let moon_lift = 0.72 + nb * 0.95
  let moon_halo_strength = compute_moon_halo_strength(nb)
  let star_scale = compute_star_scale(nb)

  let surface_fog_r = clamp_d(
    NIGHT_FOG_R * (1.0 - day_factor) + DAY_FOG_R * day_factor,
    0.0,
    1.0,
  )
  let surface_fog_g = clamp_d(
    NIGHT_FOG_G * (1.0 - day_factor) + DAY_FOG_G * day_factor,
    0.0,
    1.0,
  )
  let surface_fog_b = clamp_d(
    NIGHT_FOG_B * (1.0 - day_factor) + DAY_FOG_B * day_factor,
    0.0,
    1.0,
  )
  let surface_fog_end = if safe_rd > MIN_FOG_END {
    safe_rd
  } else {
    MIN_FOG_END
  }
  let surface_fog_start = surface_fog_end * FOG_START_RATIO

  let in_water = if eye_in_water { 1.0 } else { 0.0 }
  let fog_r = if eye_in_water { UNDERWATER_TINT_R } else { surface_fog_r }
  let fog_g = if eye_in_water { UNDERWATER_TINT_G } else { surface_fog_g }
  let fog_b = if eye_in_water { UNDERWATER_TINT_B } else { surface_fog_b }
  let fog_start = if eye_in_water {
    UNDERWATER_FOG_START
  } else {
    surface_fog_start
  }
  let fog_end = if eye_in_water { UNDERWATER_FOG_END } else { surface_fog_end }

  let (horizon_r, horizon_g, horizon_b) = compute_sky_dome_color(
    day_factor, nb, eye_in_water, 0.0,
  )
  let (zenith_r, zenith_g, zenith_b) = compute_sky_dome_color(
    day_factor, nb, eye_in_water, 1.0,
  )

  let underwater_tint_alpha = if eye_in_water {
    UNDERWATER_SKY_MIX
  } else {
    0.0
  }
  let viewmodel_day_factor = if day_factor > VIEWMODEL_MIN_DAY_FACTOR {
    day_factor
  } else {
    VIEWMODEL_MIN_DAY_FACTOR
  }
  let viewmodel_daylight = if daylight > VIEWMODEL_MIN_DAYLIGHT {
    daylight
  } else {
    VIEWMODEL_MIN_DAYLIGHT
  }
  let highlight_pulse = 0.14 + 0.04 * @math.sin(safe_time * 4.0)

  {
    tod: wrapped_tod,
    lunar_phase: phase,
    night_brightness: nb,
    eye_in_water,
    in_water,
    render_dist: safe_rd,
    time_sec: safe_time,
    sun_dir_x,
    sun_dir_y,
    sun_dir_z,
    moon_dir_x,
    moon_dir_y,
    moon_dir_z,
    day_factor,
    daylight,
    twilight,
    sun_vis,
    night_vis,
    moon_lift,
    moon_halo_strength,
    star_scale,
    fog_r,
    fog_g,
    fog_b,
    fog_start,
    fog_end,
    surface_fog_r,
    surface_fog_g,
    surface_fog_b,
    surface_fog_start,
    surface_fog_end,
    horizon_r,
    horizon_g,
    horizon_b,
    zenith_r,
    zenith_g,
    zenith_b,
    underwater_tint_r: UNDERWATER_TINT_R,
    underwater_tint_g: UNDERWATER_TINT_G,
    underwater_tint_b: UNDERWATER_TINT_B,
    underwater_tint_alpha,
    viewmodel_day_factor,
    viewmodel_daylight,
    highlight_pulse,
  }
}

///|
/// Samples the sky dome color for any view ray Y component `dir_y` in `[-1.0, 1.0]`.
pub fn SkyFrameUniforms::sample_sky_color(
  self : SkyFrameUniforms,
  dir_y : Double,
) -> (Double, Double, Double) {
  compute_sky_dome_color(
    self.day_factor,
    self.night_brightness,
    self.eye_in_water,
    dir_y,
  )
}

///|
/// Squared horizontal chunk culling distance matching `webgl.js`: `(fogEnd + 24)^2`.
pub fn SkyFrameUniforms::chunk_cull_dist_sq(self : SkyFrameUniforms) -> Double {
  let d = self.surface_fog_end + 24.0
  d * d
}

///|
/// Packs all frame uniforms into a flat 32-element `FixedArray[Double]` for
/// zero-allocation transfer across the JS/Wasm-GC WebGL2 boundary.
pub fn SkyFrameUniforms::pack_uniforms(
  self : SkyFrameUniforms,
) -> FixedArray[Double] {
  let out = FixedArray::make(PACKED_UNIFORM_LEN, 0.0)
  out[PACKED_SUN_DIR_X] = self.sun_dir_x
  out[PACKED_SUN_DIR_Y] = self.sun_dir_y
  out[PACKED_SUN_DIR_Z] = self.sun_dir_z
  out[PACKED_DAY_FACTOR] = self.day_factor
  out[PACKED_MOON_DIR_X] = self.moon_dir_x
  out[PACKED_MOON_DIR_Y] = self.moon_dir_y
  out[PACKED_MOON_DIR_Z] = self.moon_dir_z
  out[PACKED_DAYLIGHT] = self.daylight
  out[PACKED_FOG_R] = self.fog_r
  out[PACKED_FOG_G] = self.fog_g
  out[PACKED_FOG_B] = self.fog_b
  out[PACKED_FOG_START] = self.fog_start
  out[PACKED_FOG_END] = self.fog_end
  out[PACKED_LUNAR_PHASE] = self.lunar_phase.to_double()
  out[PACKED_NIGHT_BRIGHTNESS] = self.night_brightness
  out[PACKED_STAR_SCALE] = self.star_scale
  out[PACKED_UNDERWATER_TINT_R] = self.underwater_tint_r
  out[PACKED_UNDERWATER_TINT_G] = self.underwater_tint_g
  out[PACKED_UNDERWATER_TINT_B] = self.underwater_tint_b
  out[PACKED_UNDERWATER_TINT_ALPHA] = self.underwater_tint_alpha
  out[PACKED_IN_WATER] = self.in_water
  out[PACKED_TWILIGHT] = self.twilight
  out[PACKED_MOON_LIFT] = self.moon_lift
  out[PACKED_MOON_HALO_STRENGTH] = self.moon_halo_strength
  out[PACKED_TIME_SEC] = self.time_sec
  out[PACKED_HORIZON_R] = self.horizon_r
  out[PACKED_HORIZON_G] = self.horizon_g
  out[PACKED_HORIZON_B] = self.horizon_b
  out[PACKED_ZENITH_R] = self.zenith_r
  out[PACKED_ZENITH_G] = self.zenith_g
  out[PACKED_ZENITH_B] = self.zenith_b
  out[PACKED_VIEWMODEL_DAYLIGHT] = self.viewmodel_daylight
  out
}
