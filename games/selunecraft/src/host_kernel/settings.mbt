///|
/// Typed, clamped user settings with JSON serialization & deserialization
/// (ported from `DEFAULT_SETTINGS`, `loadSettings`, `applySettingsToEngine`
/// in `games/selunecraft/web/main.js` and slider bounds in `web/index.html`).

///|
pub const SETTINGS_STORAGE_KEY : String = "selunecraft-settings-v2"

///|
pub const DEFAULT_SENSITIVITY : Double = 1.0

///|
pub const MIN_SENSITIVITY : Double = 0.4

///|
pub const MAX_SENSITIVITY : Double = 2.5

///|
pub const DEFAULT_FOV : Int32 = 72

///|
pub const MIN_FOV : Int32 = 60

///|
pub const MAX_FOV : Int32 = 100

///|
pub const DEFAULT_RENDER_DISTANCE : Int32 = 96

///|
pub const MIN_RENDER_DISTANCE : Int32 = 48

///|
pub const MAX_RENDER_DISTANCE : Int32 = 112

///|
pub const DEFAULT_INVERT_Y : Bool = false

///|
pub const DEFAULT_VOL_MASTER : Int32 = 100

///|
pub const DEFAULT_VOL_MUSIC : Int32 = 75

///|
pub const DEFAULT_VOL_AMBIENCE : Int32 = 80

///|
pub const DEFAULT_VOL_SFX : Int32 = 90

///|
pub const MIN_VOLUME : Int32 = 0

///|
pub const MAX_VOLUME : Int32 = 100

///|
pub const SPRINT_FOV_BOOST : Double = 5.0

///|
pub const BASE_LOOK_SENSITIVITY : Double = 0.0020

///|
pub const BASE_DRAG_SENSITIVITY : Double = 0.0032

///|
fn clamp_sensitivity(v : Double) -> Double {
  if v.is_nan() {
    DEFAULT_SENSITIVITY
  } else if v < MIN_SENSITIVITY {
    MIN_SENSITIVITY
  } else if v > MAX_SENSITIVITY {
    MAX_SENSITIVITY
  } else {
    v
  }
}

///|
fn clamp_int(v : Int32, lo : Int32, hi : Int32) -> Int32 {
  if v < lo {
    lo
  } else if v > hi {
    hi
  } else {
    v
  }
}

///|
fn clamp_double_to_int(
  v : Double,
  lo : Int32,
  hi : Int32,
  fallback : Int32,
) -> Int32 {
  if v.is_nan() {
    return fallback
  }
  if v <= lo.to_double() {
    lo
  } else if v >= hi.to_double() {
    hi
  } else {
    clamp_int(@math.round(v).to_int(), lo, hi)
  }
}

///|
/// Normalized `[0.0, 1.0]` audio bus gain multipliers derived from `HostSettings`.
#derive(Eq, Debug)
pub(all) struct AudioGains {
  master : Double
  music : Double
  ambience : Double
  sfx : Double
}

///|
/// Clamped host user preferences.
#derive(Eq, Debug)
pub struct HostSettings {
  sensitivity : Double
  invert_y : Bool
  fov : Int32
  render_distance : Int32
  vol_master : Int32
  vol_music : Int32
  vol_ambience : Int32
  vol_sfx : Int32
}

///|
/// Default user settings matching `DEFAULT_SETTINGS` in `main.js`.
pub fn HostSettings::defaults() -> HostSettings {
  {
    sensitivity: DEFAULT_SENSITIVITY,
    invert_y: DEFAULT_INVERT_Y,
    fov: DEFAULT_FOV,
    render_distance: DEFAULT_RENDER_DISTANCE,
    vol_master: DEFAULT_VOL_MASTER,
    vol_music: DEFAULT_VOL_MUSIC,
    vol_ambience: DEFAULT_VOL_AMBIENCE,
    vol_sfx: DEFAULT_VOL_SFX,
  }
}

///|
/// Construct `HostSettings` with all fields clamped to valid bounds.
pub fn HostSettings::new(
  sensitivity~ : Double = DEFAULT_SENSITIVITY,
  invert_y~ : Bool = DEFAULT_INVERT_Y,
  fov~ : Int32 = DEFAULT_FOV,
  render_distance~ : Int32 = DEFAULT_RENDER_DISTANCE,
  vol_master~ : Int32 = DEFAULT_VOL_MASTER,
  vol_music~ : Int32 = DEFAULT_VOL_MUSIC,
  vol_ambience~ : Int32 = DEFAULT_VOL_AMBIENCE,
  vol_sfx~ : Int32 = DEFAULT_VOL_SFX,
) -> HostSettings {
  {
    sensitivity: clamp_sensitivity(sensitivity),
    invert_y,
    fov: clamp_int(fov, MIN_FOV, MAX_FOV),
    render_distance: clamp_int(
      render_distance,
      MIN_RENDER_DISTANCE,
      MAX_RENDER_DISTANCE,
    ),
    vol_master: clamp_int(vol_master, MIN_VOLUME, MAX_VOLUME),
    vol_music: clamp_int(vol_music, MIN_VOLUME, MAX_VOLUME),
    vol_ambience: clamp_int(vol_ambience, MIN_VOLUME, MAX_VOLUME),
    vol_sfx: clamp_int(vol_sfx, MIN_VOLUME, MAX_VOLUME),
  }
}

///|
/// Return a copy with every numeric field clamped to its legal domain.
pub fn HostSettings::clamped(self : HostSettings) -> HostSettings {
  {
    sensitivity: clamp_sensitivity(self.sensitivity),
    invert_y: self.invert_y,
    fov: clamp_int(self.fov, MIN_FOV, MAX_FOV),
    render_distance: clamp_int(
      self.render_distance,
      MIN_RENDER_DISTANCE,
      MAX_RENDER_DISTANCE,
    ),
    vol_master: clamp_int(self.vol_master, MIN_VOLUME, MAX_VOLUME),
    vol_music: clamp_int(self.vol_music, MIN_VOLUME, MAX_VOLUME),
    vol_ambience: clamp_int(self.vol_ambience, MIN_VOLUME, MAX_VOLUME),
    vol_sfx: clamp_int(self.vol_sfx, MIN_VOLUME, MAX_VOLUME),
  }
}

///|
pub fn HostSettings::with_sensitivity(
  self : HostSettings,
  v : Double,
) -> HostSettings {
  { ..self, sensitivity: clamp_sensitivity(v), }
}

///|
pub fn HostSettings::with_invert_y(
  self : HostSettings,
  v : Bool,
) -> HostSettings {
  { ..self, invert_y: v, }
}

///|
pub fn HostSettings::with_fov(self : HostSettings, v : Int32) -> HostSettings {
  { ..self, fov: clamp_int(v, MIN_FOV, MAX_FOV), }
}

///|
pub fn HostSettings::with_render_distance(
  self : HostSettings,
  v : Int32,
) -> HostSettings {
  {
    ..self,
    render_distance: clamp_int(v, MIN_RENDER_DISTANCE, MAX_RENDER_DISTANCE),
  }
}

///|
pub fn HostSettings::with_vol_master(
  self : HostSettings,
  v : Int32,
) -> HostSettings {
  { ..self, vol_master: clamp_int(v, MIN_VOLUME, MAX_VOLUME), }
}

///|
pub fn HostSettings::with_vol_music(
  self : HostSettings,
  v : Int32,
) -> HostSettings {
  { ..self, vol_music: clamp_int(v, MIN_VOLUME, MAX_VOLUME), }
}

///|
pub fn HostSettings::with_vol_ambience(
  self : HostSettings,
  v : Int32,
) -> HostSettings {
  { ..self, vol_ambience: clamp_int(v, MIN_VOLUME, MAX_VOLUME), }
}

///|
pub fn HostSettings::with_vol_sfx(
  self : HostSettings,
  v : Int32,
) -> HostSettings {
  { ..self, vol_sfx: clamp_int(v, MIN_VOLUME, MAX_VOLUME), }
}

///|
/// Convert integer percentage volumes `[0..100]` to normalized `[0.0..1.0]` audio gains.
pub fn HostSettings::audio_gains(self : HostSettings) -> AudioGains {
  let s = self.clamped()
  {
    master: s.vol_master.to_double() / 100.0,
    music: s.vol_music.to_double() / 100.0,
    ambience: s.vol_ambience.to_double() / 100.0,
    sfx: s.vol_sfx.to_double() / 100.0,
  }
}

///|
pub fn HostSettings::y_sign(self : HostSettings) -> Double {
  if self.invert_y {
    -1.0
  } else {
    1.0
  }
}

///|
pub fn HostSettings::look_sensitivity(self : HostSettings) -> Double {
  BASE_LOOK_SENSITIVITY * clamp_sensitivity(self.sensitivity)
}

///|
pub fn HostSettings::drag_sensitivity(self : HostSettings) -> Double {
  BASE_DRAG_SENSITIVITY * clamp_sensitivity(self.sensitivity)
}

///|
pub fn HostSettings::target_fov(
  self : HostSettings,
  sprinting : Bool,
) -> Double {
  let base = clamp_int(self.fov, MIN_FOV, MAX_FOV).to_double()
  if sprinting {
    base + SPRINT_FOV_BOOST
  } else {
    base
  }
}

///|
fn lookup_field(
  obj : Map[String, Json],
  camel : String,
  snake : String,
) -> Json? {
  match obj.get(camel) {
    Some(v) => Some(v)
    None => obj.get(snake)
  }
}

///|
fn json_double_clamped(
  val : Json?,
  lo : Double,
  hi : Double,
  fallback : Double,
) -> Double {
  match val {
    Some(Number(n, ..)) =>
      if n.is_nan() {
        fallback
      } else if n < lo {
        lo
      } else if n > hi {
        hi
      } else {
        n
      }
    _ => fallback
  }
}

///|
fn json_int_clamped(
  val : Json?,
  lo : Int32,
  hi : Int32,
  fallback : Int32,
) -> Int32 {
  match val {
    Some(Number(n, ..)) => clamp_double_to_int(n, lo, hi, fallback)
    _ => fallback
  }
}

///|
fn json_bool_or(val : Json?, fallback : Bool) -> Bool {
  match val {
    Some(True) => true
    Some(False) => false
    _ => fallback
  }
}

///|
/// Serialize clamped settings to compact JSON wire-compatible with `localStorage["selunecraft-settings-v2"]`.
pub fn HostSettings::to_json_string(self : HostSettings) -> String {
  let s = self.clamped()
  let buf = StringBuilder(capacity=160)
  buf.write_string("{\"sensitivity\":")
  buf.write_string(s.sensitivity.to_string())
  buf.write_string(",\"invertY\":")
  buf.write_string(if s.invert_y { "true" } else { "false" })
  buf.write_string(",\"fov\":")
  buf.write_string(s.fov.to_string())
  buf.write_string(",\"renderDistance\":")
  buf.write_string(s.render_distance.to_string())
  buf.write_string(",\"volMaster\":")
  buf.write_string(s.vol_master.to_string())
  buf.write_string(",\"volMusic\":")
  buf.write_string(s.vol_music.to_string())
  buf.write_string(",\"volAmbience\":")
  buf.write_string(s.vol_ambience.to_string())
  buf.write_string(",\"volSfx\":")
  buf.write_string(s.vol_sfx.to_string())
  buf.write_char('}')
  buf.to_string()
}

///|
/// Deserialize settings from a JSON object string (accepts both camelCase and snake_case keys).
/// Returns `None` if `raw` is not valid JSON or not a JSON object; otherwise merges over defaults
/// and clamps every field into its valid range.
pub fn HostSettings::try_from_json(raw : String) -> HostSettings? {
  let parsed = @json.parse(raw) catch { _ => return None }
  let obj = match parsed {
    Object(m) => m
    _ => return None
  }
  Some({
    sensitivity: json_double_clamped(
      obj.get("sensitivity"),
      MIN_SENSITIVITY,
      MAX_SENSITIVITY,
      DEFAULT_SENSITIVITY,
    ),
    invert_y: json_bool_or(
      lookup_field(obj, "invertY", "invert_y"),
      DEFAULT_INVERT_Y,
    ),
    fov: json_int_clamped(obj.get("fov"), MIN_FOV, MAX_FOV, DEFAULT_FOV),
    render_distance: json_int_clamped(
      lookup_field(obj, "renderDistance", "render_distance"),
      MIN_RENDER_DISTANCE,
      MAX_RENDER_DISTANCE,
      DEFAULT_RENDER_DISTANCE,
    ),
    vol_master: json_int_clamped(
      lookup_field(obj, "volMaster", "vol_master"),
      MIN_VOLUME,
      MAX_VOLUME,
      DEFAULT_VOL_MASTER,
    ),
    vol_music: json_int_clamped(
      lookup_field(obj, "volMusic", "vol_music"),
      MIN_VOLUME,
      MAX_VOLUME,
      DEFAULT_VOL_MUSIC,
    ),
    vol_ambience: json_int_clamped(
      lookup_field(obj, "volAmbience", "vol_ambience"),
      MIN_VOLUME,
      MAX_VOLUME,
      DEFAULT_VOL_AMBIENCE,
    ),
    vol_sfx: json_int_clamped(
      lookup_field(obj, "volSfx", "vol_sfx"),
      MIN_VOLUME,
      MAX_VOLUME,
      DEFAULT_VOL_SFX,
    ),
  })
}

///|
/// Deserialize settings from JSON, falling back to `HostSettings::defaults()` on
/// empty, corrupt, or non-object input (matching `loadSettings()` in `main.js`).
pub fn HostSettings::from_json(raw : String) -> HostSettings {
  match HostSettings::try_from_json(raw) {
    Some(s) => s
    None => HostSettings::defaults()
  }
}
