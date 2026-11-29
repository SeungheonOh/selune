///|
/// Pure-MoonBit spatial audio mixer kernel for SelûneCraft (`SC2-015`).
/// Owns all non-WebAudio-node state, math, routing, LUFS gain normalization,
/// underwater low-pass filter transitions, 4-second dusk/dawn crossfade state,
/// ambience proximity curves, footstep stride accumulation, and cue planning so
/// browser `audio.js` remains a thin Web Audio API driver.

///|
pub const SHRINE_POS_X : Double = 56.5

///|
pub const SHRINE_POS_Y : Double = 20.0

///|
pub const SHRINE_POS_Z : Double = 56.5

///|
pub const UNDERWATER_CUTOFF_HZ : Double = 800.0

///|
pub const AIR_CUTOFF_HZ : Double = 22000.0

///|
pub const UNDERWATER_FILTER_Q : Double = 0.75

///|
pub const UNDERWATER_RAMP_TAU_SEC : Double = 0.08

///|
pub const COMPRESSOR_THRESHOLD_DB : Double = -6.0

///|
pub const COMPRESSOR_KNEE_DB : Double = 12.0

///|
pub const COMPRESSOR_RATIO : Double = 6.0

///|
pub const COMPRESSOR_ATTACK_SEC : Double = 0.003

///|
pub const COMPRESSOR_RELEASE_SEC : Double = 0.15

///|
pub const MUSIC_CROSSFADE_SEC : Double = 4.0

///|
pub const FOOTSTEP_STRIDE_BLOCKS : Double = 0.45

///|
pub const FOOTSTEP_GAIN : Double = 0.62

///|
pub const FOOTSTEP_PITCH_MIN : Double = 0.92

///|
pub const FOOTSTEP_PITCH_SPAN : Double = 0.16

///|
pub const STEP_INTERVAL_WATER_MS : Double = 390.0

///|
pub const STEP_INTERVAL_SPRINT_MS : Double = 250.0

///|
pub const STEP_INTERVAL_WALK_MS : Double = 330.0

///|
pub const BUS_BASE_GAIN_MUSIC : Double = 1.45

///|
pub const BUS_BASE_GAIN_AMBIENCE : Double = 1.35

///|
pub const BUS_BASE_GAIN_SFX : Double = 1.65

///|
pub const BUS_REF_LUFS_MUSIC : Double = -22.0

///|
pub const BUS_REF_LUFS_AMBIENCE : Double = -24.0

///|
pub const BUS_REF_LUFS_SFX : Double = -16.0

///|
pub const LUFS_TRIM_MIN : Double = 0.18

///|
pub const LUFS_TRIM_MAX : Double = 1.5

///|
pub const DEFAULT_VOL_MASTER : Double = 1.0

///|
pub const DEFAULT_VOL_MUSIC : Double = 0.75

///|
pub const DEFAULT_VOL_AMBIENCE : Double = 0.80

///|
pub const DEFAULT_VOL_SFX : Double = 0.90

///|
pub const DEFAULT_BUS_VOL_TAU_SEC : Double = 0.04

///|
pub const DEFAULT_PANNER_REF_DIST : Double = 4.5

///|
pub const DEFAULT_PANNER_MAX_DIST : Double = 48.0

///|
pub const SHRINE_PANNER_REF_DIST : Double = 3.5

///|
pub const SHRINE_PANNER_MAX_DIST : Double = 28.0

///|
pub const PANNER_ROLLOFF_FACTOR : Double = 0.85

///|
pub const SHRINE_PROXIMITY_RADIUS : Double = 24.0

///|
pub const CAVE_MAX_PLAYER_Y : Double = 24.0

///|
pub const CAVE_MAX_SKY_LIGHT : Int32 = 6

///|
pub const DEEP_CAVE_PLAYER_Y : Double = 16.0

///|
pub const AMBIENCE_WIND_TAU_SEC : Double = 0.35

///|
pub const AMBIENCE_CAVE_TAU_SEC : Double = 0.35

///|
pub const AMBIENCE_SHRINE_TAU_SEC : Double = 0.25

///|
pub const AMBIENCE_PROC_TAU_SEC : Double = 0.25

///|
pub const MIN_DB_FLOOR : Double = -120.0

///|
pub const AUDIBLE_RMS_THRESHOLD : Double = 0.001

///|
#derive(Eq, Debug)
pub(all) enum AudioBus {
  Music
  Ambience
  Sfx
}

///|
pub fn AudioBus::name(self : AudioBus) -> String {
  match self {
    Music => "music"
    Ambience => "ambience"
    Sfx => "sfx"
  }
}

///|
pub fn AudioBus::from_name(name : String) -> AudioBus {
  match name {
    "music" => Music
    "ambience" => Ambience
    _ => Sfx
  }
}

///|
#derive(Eq, Debug)
pub(all) struct BusScalarTable {
  music : Double
  ambience : Double
  sfx : Double
}

///|
/// Calibrated per-bus base gains protecting against clipping behind the master soft-limiter.
pub fn bus_base_gains() -> BusScalarTable {
  {
    music: BUS_BASE_GAIN_MUSIC,
    ambience: BUS_BASE_GAIN_AMBIENCE,
    sfx: BUS_BASE_GAIN_SFX,
  }
}

///|
/// Reference integrated loudness (LUFS) per audio bus.
pub fn bus_ref_lufs_table() -> BusScalarTable {
  {
    music: BUS_REF_LUFS_MUSIC,
    ambience: BUS_REF_LUFS_AMBIENCE,
    sfx: BUS_REF_LUFS_SFX,
  }
}

///|
pub fn bus_base_gain(bus : AudioBus) -> Double {
  match bus {
    Music => BUS_BASE_GAIN_MUSIC
    Ambience => BUS_BASE_GAIN_AMBIENCE
    Sfx => BUS_BASE_GAIN_SFX
  }
}

///|
pub fn bus_ref_lufs(bus : AudioBus) -> Double {
  match bus {
    Music => BUS_REF_LUFS_MUSIC
    Ambience => BUS_REF_LUFS_AMBIENCE
    Sfx => BUS_REF_LUFS_SFX
  }
}

///|
pub fn cue_bus_from_meta(category : String, kind : String) -> AudioBus {
  if category == "music" || kind == "music" {
    Music
  } else if category == "ambience" {
    Ambience
  } else {
    Sfx
  }
}

///|
/// Clamps a finite scalar to `[0.0, 1.0]`; non-finite inputs default to `1.0`.
pub fn clamp01(v : Double) -> Double {
  if v.is_nan() || v.is_inf() {
    1.0
  } else if v < 0.0 {
    0.0
  } else if v > 1.0 {
    1.0
  } else {
    v
  }
}

///|
fn clamp_range(v : Double, lo : Double, hi : Double) -> Double {
  if v < lo {
    lo
  } else if v > hi {
    hi
  } else {
    v
  }
}

///|
/// Converts cue `target_lufs` relative to its bus reference LUFS into a linear trim
/// gain clamped to `[0.18, 1.5]`. Non-finite `target_lufs` falls back to bus reference (`1.0`).
pub fn lufs_to_trim_gain(target_lufs : Double, bus : AudioBus) -> Double {
  let ref_lufs = bus_ref_lufs(bus)
  let lufs = if target_lufs.is_nan() || target_lufs.is_inf() {
    ref_lufs
  } else {
    target_lufs
  }
  let db_delta = lufs - ref_lufs
  let linear = @math.pow(10.0, db_delta / 20.0)
  clamp_range(linear, LUFS_TRIM_MIN, LUFS_TRIM_MAX)
}

///|
/// Converts linear RMS amplitude to dBFS with `-120.0` silence floor.
pub fn rms_to_db(rms : Double) -> Double {
  if rms.is_nan() || rms.is_inf() || rms <= 0.000001 {
    MIN_DB_FLOOR
  } else {
    20.0 * @math.log10(rms)
  }
}

///|
pub fn is_rms_audible(rms : Double) -> Bool {
  !rms.is_nan() && !rms.is_inf() && rms > AUDIBLE_RMS_THRESHOLD
}

///|
#derive(Eq, Debug)
pub(all) struct Vec3 {
  x : Double
  y : Double
  z : Double
}

///|
pub fn shrine_pos() -> Vec3 {
  { x: SHRINE_POS_X, y: SHRINE_POS_Y, z: SHRINE_POS_Z, }
}

///|
/// Euclidean distance from a world point to the Moonstone Shrine `(56.5, 20.0, 56.5)`.
pub fn distance_to_shrine(pos : Vec3) -> Double {
  let dx = pos.x - SHRINE_POS_X
  let dy = pos.y - SHRINE_POS_Y
  let dz = pos.z - SHRINE_POS_Z
  (dx * dx + dy * dy + dz * dz).sqrt()
}

///|
#derive(Eq, Debug)
pub(all) struct ListenerPose {
  x : Double
  y : Double
  z : Double
  forward_x : Double
  forward_y : Double
  forward_z : Double
  up_x : Double
  up_y : Double
  up_z : Double
}

///|
/// Computes Web Audio `AudioListener` position and forward/up orientation vectors
/// from camera position and `(yaw, pitch)` radians.
pub fn compute_listener_pose(
  x : Double,
  eye_y : Double,
  z : Double,
  yaw : Double,
  pitch : Double,
) -> ListenerPose {
  let cp = @math.cos(pitch)
  {
    x,
    y: eye_y,
    z,
    forward_x: @math.sin(yaw) * cp,
    forward_y: @math.sin(pitch),
    forward_z: @math.cos(yaw) * cp,
    up_x: 0.0,
    up_y: 1.0,
    up_z: 0.0,
  }
}

///|
#derive(Eq, Debug)
pub(all) struct SpatialPannerConfig {
  x : Double
  y : Double
  z : Double
  ref_distance : Double
  max_distance : Double
  rolloff_factor : Double
}

///|
pub fn default_panner_config(pos : Vec3) -> SpatialPannerConfig {
  {
    x: pos.x,
    y: pos.y,
    z: pos.z,
    ref_distance: DEFAULT_PANNER_REF_DIST,
    max_distance: DEFAULT_PANNER_MAX_DIST,
    rolloff_factor: PANNER_ROLLOFF_FACTOR,
  }
}

///|
pub fn shrine_panner_config() -> SpatialPannerConfig {
  {
    x: SHRINE_POS_X,
    y: SHRINE_POS_Y,
    z: SHRINE_POS_Z,
    ref_distance: SHRINE_PANNER_REF_DIST,
    max_distance: SHRINE_PANNER_MAX_DIST,
    rolloff_factor: PANNER_ROLLOFF_FACTOR,
  }
}

///|
#derive(Eq, Debug)
pub(all) struct CueMeta {
  id : String
  filename : String
  category : String
  kind : String
  looping : Bool
  spatial : Bool
  target_lufs : Double
  bus : AudioBus
  trim_gain : Double
}

///|
pub fn CueMeta::new(
  id : String,
  filename : String,
  category : String,
  kind : String,
  looping : Bool,
  spatial : Bool,
  target_lufs : Double,
) -> CueMeta {
  let bus = cue_bus_from_meta(category, kind)
  let trim_gain = lufs_to_trim_gain(target_lufs, bus)
  {
    id,
    filename,
    category,
    kind,
    looping,
    spatial,
    target_lufs,
    bus,
    trim_gain,
  }
}

///|
/// Seeded 23-cue fallback manifest matching `web/audio.js` `FALLBACK_MANIFEST_CUES`.
pub fn fallback_manifest_cues() -> Array[CueMeta] {
  [
    CueMeta::new(
      "music_day_meadow", "music_day_meadow.mp3", "music", "music", true, false,
      -22.0,
    ),
    CueMeta::new(
      "music_astral_midnight", "music_astral_midnight.mp3", "music", "music", true,
      false, -22.0,
    ),
    CueMeta::new(
      "amb_wind_meadow", "amb_wind_meadow.mp3", "ambience", "sfx", true, false, -24.0,
    ),
    CueMeta::new(
      "amb_cave_depths", "amb_cave_depths.mp3", "ambience", "sfx", true, false, -24.0,
    ),
    CueMeta::new(
      "amb_shrine_hum", "amb_shrine_hum.mp3", "ambience", "sfx", true, true, -24.0,
    ),
    CueMeta::new(
      "step_grass", "step_grass.mp3", "footstep", "sfx", false, false, -20.0,
    ),
    CueMeta::new(
      "step_stone", "step_stone.mp3", "footstep", "sfx", false, false, -20.0,
    ),
    CueMeta::new(
      "step_sand", "step_sand.mp3", "footstep", "sfx", false, false, -20.0,
    ),
    CueMeta::new(
      "step_water", "step_water.mp3", "footstep", "sfx", false, false, -20.0,
    ),
    CueMeta::new(
      "mine_stone", "mine_stone.mp3", "mining", "sfx", false, true, -15.0,
    ),
    CueMeta::new(
      "mine_wood", "mine_wood.mp3", "mining", "sfx", false, true, -15.0,
    ),
    CueMeta::new(
      "mine_crystal", "mine_crystal.mp3", "mining", "sfx", false, true, -15.0,
    ),
    CueMeta::new(
      "place_block", "place_block.mp3", "building", "sfx", false, true, -16.0,
    ),
    CueMeta::new(
      "craft_anvil", "craft_anvil.mp3", "crafting", "sfx", false, false, -15.0,
    ),
    CueMeta::new(
      "smelt_fire", "smelt_fire.mp3", "crafting", "sfx", false, true, -16.0,
    ),
    CueMeta::new(
      "splash_water", "splash_water.mp3", "movement", "sfx", false, true, -15.0,
    ),
    CueMeta::new(
      "hurt_impact", "hurt_impact.mp3", "combat", "sfx", false, false, -14.0,
    ),
    CueMeta::new(
      "eat_food", "eat_food.mp3", "survival", "sfx", false, false, -16.0,
    ),
    CueMeta::new("mob_slime", "mob_slime.mp3", "mob", "sfx", false, true, -16.0),
    CueMeta::new(
      "mob_stalker", "mob_stalker.mp3", "mob", "sfx", false, true, -15.0,
    ),
    CueMeta::new(
      "shrine_chime", "shrine_chime.mp3", "world", "sfx", false, true, -16.0,
    ),
    CueMeta::new("ui_click", "ui_click.mp3", "ui", "sfx", false, false, -18.0),
    CueMeta::new(
      "chest_open", "chest_open.mp3", "container", "sfx", false, true, -16.0,
    ),
  ]
}

///|
#derive(Eq, Debug)
pub(all) struct ProceduralToneSpec {
  start_hz : Double
  end_hz : Double
  duration_sec : Double
  amplitude : Double
  waveform : String
}

///|
/// Zero-error procedural oscillator synthesis parameters for offline/headless playback.
pub fn procedural_fallback_tone(cue_id : String) -> ProceduralToneSpec {
  let waveform = if cue_id == "shrine_chime" || cue_id == "ui_click" {
    "sine"
  } else {
    "triangle"
  }
  match cue_id {
    "ui_click" =>
      {
        start_hz: 540.0,
        end_hz: 660.0,
        duration_sec: 0.04,
        amplitude: 0.05,
        waveform,
      }
    "craft_anvil" =>
      {
        start_hz: 740.0,
        end_hz: 980.0,
        duration_sec: 0.14,
        amplitude: 0.09,
        waveform,
      }
    "shrine_chime" =>
      {
        start_hz: 880.0,
        end_hz: 1320.0,
        duration_sec: 0.28,
        amplitude: 0.07,
        waveform,
      }
    "mine_crystal" =>
      {
        start_hz: 1200.0,
        end_hz: 1760.0,
        duration_sec: 0.18,
        amplitude: 0.08,
        waveform,
      }
    "mine_wood" =>
      {
        start_hz: 210.0,
        end_hz: 120.0,
        duration_sec: 0.08,
        amplitude: 0.09,
        waveform,
      }
    "mine_stone" =>
      {
        start_hz: 165.0,
        end_hz: 80.0,
        duration_sec: 0.09,
        amplitude: 0.09,
        waveform,
      }
    "place_block" =>
      {
        start_hz: 180.0,
        end_hz: 250.0,
        duration_sec: 0.06,
        amplitude: 0.08,
        waveform,
      }
    "hurt_impact" =>
      {
        start_hz: 120.0,
        end_hz: 52.0,
        duration_sec: 0.12,
        amplitude: 0.12,
        waveform,
      }
    "eat_food" =>
      {
        start_hz: 380.0,
        end_hz: 260.0,
        duration_sec: 0.09,
        amplitude: 0.07,
        waveform,
      }
    "chest_open" =>
      {
        start_hz: 260.0,
        end_hz: 190.0,
        duration_sec: 0.12,
        amplitude: 0.08,
        waveform,
      }
    "smelt_fire" =>
      {
        start_hz: 240.0,
        end_hz: 360.0,
        duration_sec: 0.16,
        amplitude: 0.07,
        waveform,
      }
    "splash_water" =>
      {
        start_hz: 310.0,
        end_hz: 140.0,
        duration_sec: 0.18,
        amplitude: 0.08,
        waveform,
      }
    "mob_slime" =>
      {
        start_hz: 290.0,
        end_hz: 420.0,
        duration_sec: 0.14,
        amplitude: 0.08,
        waveform,
      }
    "mob_stalker" =>
      {
        start_hz: 110.0,
        end_hz: 70.0,
        duration_sec: 0.22,
        amplitude: 0.09,
        waveform,
      }
    _ =>
      {
        start_hz: 320.0,
        end_hz: 220.0,
        duration_sec: 0.06,
        amplitude: 0.05,
        waveform,
      }
  }
}

///|
/// Maps `(block_id, in_water)` to one of the 4 material footstep cues:
/// `step_water`, `step_sand` (Sand=4, Snow=23, Sandstone=26, Starlight Sand=27),
/// `step_stone` (Stone=3, Marble=8, Bedrock=12, Cobblestone=13, Coal/Iron/Moonsteel Ore=15..17, Furnace=19),
/// or `step_grass` (default).
pub fn footstep_cue_for_block(block_id : Int32, in_water : Bool) -> String {
  if in_water {
    "step_water"
  } else {
    match block_id {
      4 | 23 | 26 | 27 => "step_sand"
      3 | 8 | 12 | 13 | 15 | 16 | 17 | 19 => "step_stone"
      _ => "step_grass"
    }
  }
}

///|
/// Maps broken `block_id` to its mining cue:
/// `mine_crystal` (Glass=9, Lantern=10, Tears Crystal=11, Torch=21),
/// `mine_wood` (Wood=6, Planks=14, Crafting Table=18, Chest=20, Door=22, Silverpine Log=24),
/// or `mine_stone` (default).
pub fn break_cue_for_block(block_id : Int32) -> String {
  match block_id {
    9 | 10 | 11 | 21 => "mine_crystal"
    6 | 14 | 18 | 20 | 22 | 24 => "mine_wood"
    _ => "mine_stone"
  }
}

///|
/// Maps placed `block_id` to `shrine_chime` (Lantern=10, Tears Crystal=11) or `place_block`.
pub fn place_cue_for_block(block_id : Int32) -> String {
  match block_id {
    10 | 11 => "shrine_chime"
    _ => "place_block"
  }
}

///|
/// Maps a unit value `u in [0.0, 1.0]` to footstep pitch jitter in `[0.92, 1.08]`.
/// Non-finite inputs evaluate to neutral `1.0`.
pub fn footstep_pitch_rate(unit_jitter : Double) -> Double {
  let u = if unit_jitter.is_nan() || unit_jitter.is_inf() {
    0.5
  } else {
    clamp_range(unit_jitter, 0.0, 1.0)
  }
  FOOTSTEP_PITCH_MIN + u * FOOTSTEP_PITCH_SPAN
}

///|
/// Minimum millisecond cadence between rate-limited `play_step` footsteps.
pub fn step_interval_ms(in_water : Bool, sprinting : Bool) -> Double {
  if in_water {
    STEP_INTERVAL_WATER_MS
  } else if sprinting {
    STEP_INTERVAL_SPRINT_MS
  } else {
    STEP_INTERVAL_WALK_MS
  }
}

///|
/// Computes `(cue_id, playback_rate, gain_scale)` for landing impact speed.
pub fn land_cue_params(impact_speed : Double) -> (String, Double, Double) {
  let spd = if impact_speed.is_nan() ||
    impact_speed.is_inf() ||
    impact_speed < 0.0 {
    0.0
  } else {
    impact_speed
  }
  if spd > 7.5 {
    ("hurt_impact", 1.0, clamp_range(spd / 14.0, 0.0, 1.0))
  } else {
    ("step_stone", 0.85, clamp_range(spd / 9.0, 0.0, 1.0))
  }
}

///|
#derive(Eq, Debug)
pub(all) enum MusicBed {
  Day
  Night
}

///|
pub fn MusicBed::name(self : MusicBed) -> String {
  match self {
    Day => "day"
    Night => "night"
  }
}

///|
pub fn MusicBed::from_tod(tod : Double) -> MusicBed {
  if !tod.is_nan() && !tod.is_inf() && tod >= 0.5 {
    Night
  } else {
    Day
  }
}

///|
#derive(Eq, Debug)
pub(all) enum RampKind {
  Hold
  ExponentialTarget(Double)
  LinearRamp(Double)
}

///|
#derive(Eq, Debug)
pub(all) struct MusicBedCommand {
  active_bed : MusicBed
  music_active : Bool
  day_target : Double
  night_target : Double
  ramp : RampKind
  crossfading_until : Double
  crossfade_started : Bool
  changed : Bool
}

///|
#derive(Eq, Debug)
pub(all) struct VolumeSettings {
  mut master : Double
  mut music : Double
  mut ambience : Double
  mut sfx : Double
}

///|
pub fn VolumeSettings::default() -> VolumeSettings {
  {
    master: DEFAULT_VOL_MASTER,
    music: DEFAULT_VOL_MUSIC,
    ambience: DEFAULT_VOL_AMBIENCE,
    sfx: DEFAULT_VOL_SFX,
  }
}

///|
#derive(Eq, Debug)
pub(all) struct BusGainTargets {
  master : Double
  music : Double
  ambience : Double
  sfx : Double
  tau_sec : Double
}

///|
#derive(Eq, Debug)
pub(all) struct FilterTarget {
  eye_underwater : Bool
  cutoff_hz : Double
  q : Double
  tau_sec : Double
  changed : Bool
}

///|
#derive(Eq, Debug)
pub(all) struct AmbienceInput {
  dist_to_shrine : Double
  is_night : Bool
  eye_in_water : Bool
  player_y : Double
  sky_light : Int32
  active : Bool
}

///|
pub fn AmbienceInput::default() -> AmbienceInput {
  {
    dist_to_shrine: 30.0,
    is_night: false,
    eye_in_water: false,
    player_y: 20.0,
    sky_light: 15,
    active: true,
  }
}

///|
#derive(Eq, Debug)
pub(all) struct AmbienceGainTargets {
  in_cave : Bool
  shrine_proximity : Double
  wind_raw : Double
  cave_raw : Double
  shrine_raw : Double
  wind_gain : Double
  cave_gain : Double
  shrine_gain : Double
  proc_wind_gain : Double
  proc_shrine_gain : Double
  wind_tau_sec : Double
  cave_tau_sec : Double
  shrine_tau_sec : Double
  proc_tau_sec : Double
}

///|
/// Computes looping wind, cave, spatial shrine, and procedural fallback ambience gain targets.
pub fn compute_ambience_targets(
  input : AmbienceInput,
  muted : Bool,
  wind_trim~ : Double = 1.0,
  cave_trim~ : Double = 1.0,
  shrine_trim~ : Double = 1.0,
) -> AmbienceGainTargets {
  let in_cave = input.player_y < CAVE_MAX_PLAYER_Y &&
    input.sky_light < CAVE_MAX_SKY_LIGHT
  let dist = if input.dist_to_shrine.is_nan() || input.dist_to_shrine.is_inf() {
    SHRINE_PROXIMITY_RADIUS
  } else if input.dist_to_shrine < 0.0 {
    0.0
  } else {
    input.dist_to_shrine
  }
  let shrine_prox = clamp_range(1.0 - dist / SHRINE_PROXIMITY_RADIUS, 0.0, 1.0)
  let silenced = !input.active || muted

  let wind_raw = if silenced {
    0.0
  } else if in_cave {
    0.08
  } else if input.eye_in_water {
    0.22
  } else if input.is_night {
    0.55
  } else {
    0.85
  }

  let cave_raw = if silenced {
    0.0
  } else if in_cave {
    0.90
  } else if input.player_y < DEEP_CAVE_PLAYER_Y {
    0.35
  } else {
    0.0
  }

  let shrine_raw = if silenced {
    0.0
  } else {
    shrine_prox * (if input.is_night { 1.0 } else { 0.72 })
  }

  let proc_wind_gain = if silenced {
    0.0
  } else if input.eye_in_water {
    0.04
  } else {
    0.024
  }

  let proc_shrine_gain = if silenced {
    0.0
  } else {
    shrine_prox * shrine_prox * (if input.is_night { 0.022 } else { 0.012 })
  }

  {
    in_cave,
    shrine_proximity: shrine_prox,
    wind_raw,
    cave_raw,
    shrine_raw,
    wind_gain: wind_raw * wind_trim,
    cave_gain: cave_raw * cave_trim,
    shrine_gain: shrine_raw * shrine_trim,
    proc_wind_gain,
    proc_shrine_gain,
    wind_tau_sec: AMBIENCE_WIND_TAU_SEC,
    cave_tau_sec: AMBIENCE_CAVE_TAU_SEC,
    shrine_tau_sec: AMBIENCE_SHRINE_TAU_SEC,
    proc_tau_sec: AMBIENCE_PROC_TAU_SEC,
  }
}

///|
#derive(Eq, Debug)
pub(all) struct CueCommand {
  cue_id : String
  bus : AudioBus
  gain : Double
  playback_rate : Double
  spatial : Bool
  panner : SpatialPannerConfig?
  fallback_tone : ProceduralToneSpec
}

///|
#derive(Eq, Debug)
pub(all) struct FrameAudioCommands {
  filter : FilterTarget
  music : MusicBedCommand
  ambience : AmbienceGainTargets
  ost_action : OstPlaybackAction
}

///|
/// Stateful pure-MoonBit spatial audio mixer kernel combining bus gain calculation,
/// underwater low-pass state, 4-second dusk/dawn music crossfades, biome/shrine ambience
/// gain curves, footstep accumulation, cue planning, and the 10-track OST state machine.
pub(all) struct AudioMixerKernel {
  volumes : VolumeSettings
  mut muted : Bool
  mut eye_underwater : Bool
  cue_meta : Map[String, CueMeta]
  mut music_started : Bool
  mut music_active : Bool
  mut active_music_bed : MusicBed
  mut last_music_crossfade_at : Double
  mut music_crossfading_until : Double
  mut ambience_started : Bool
  mut walk_accum : Double
  mut last_step_at_ms : Double
  mut last_cue : String?
  mut events_played : Int32
  mut fallback_count : Int32
  mut rng_state : UInt64
  ost : OstPlaylistState
}

///|
pub fn AudioMixerKernel::new() -> AudioMixerKernel {
  let cue_meta : Map[String, CueMeta] = Map([])
  for c in fallback_manifest_cues() {
    cue_meta[c.id] = c
  }
  {
    volumes: VolumeSettings::default(),
    muted: false,
    eye_underwater: false,
    cue_meta,
    music_started: false,
    music_active: false,
    active_music_bed: Day,
    last_music_crossfade_at: 0.0,
    music_crossfading_until: 0.0,
    ambience_started: false,
    walk_accum: 0.0,
    last_step_at_ms: 0.0,
    last_cue: None,
    events_played: 0,
    fallback_count: 0,
    rng_state: 0x9E3779B97F4A7C15UL,
    ost: OstPlaylistState::new(),
  }
}

///|
/// Deterministic unit jitter in `[0.0, 1.0)` for pure footstep pitch variation.
pub fn AudioMixerKernel::next_unit_jitter(self : AudioMixerKernel) -> Double {
  let mut x = self.rng_state
  x = x ^ (x >> 12)
  x = x ^ (x << 25)
  x = x ^ (x >> 27)
  self.rng_state = x
  let mixed = (x * 0x2545F4914F6CDD1DUL) >> 40
  mixed.to_double() / 16777216.0
}

///|
/// Registers or updates a manifest cue entry and recomputes its LUFS trim gain.
pub fn AudioMixerKernel::register_cue(
  self : AudioMixerKernel,
  id : String,
  filename : String,
  category : String,
  kind : String,
  looping : Bool,
  spatial : Bool,
  target_lufs : Double,
) -> CueMeta {
  let meta = CueMeta::new(
    id, filename, category, kind, looping, spatial, target_lufs,
  )
  self.cue_meta[id] = meta
  meta
}

///|
pub fn AudioMixerKernel::cue_count(self : AudioMixerKernel) -> Int32 {
  self.cue_meta.length()
}

///|
pub fn AudioMixerKernel::cue_trim_gain(
  self : AudioMixerKernel,
  cue_id : String,
) -> Double {
  match self.cue_meta.get(cue_id) {
    Some(meta) => meta.trim_gain
    None => 1.0
  }
}

///|
pub fn AudioMixerKernel::bus_gain_targets(
  self : AudioMixerKernel,
  tau_sec~ : Double = DEFAULT_BUS_VOL_TAU_SEC,
) -> BusGainTargets {
  let master_val = if self.muted { 0.0 } else { clamp01(self.volumes.master) }
  {
    master: master_val,
    music: BUS_BASE_GAIN_MUSIC * clamp01(self.volumes.music),
    ambience: BUS_BASE_GAIN_AMBIENCE * clamp01(self.volumes.ambience),
    sfx: BUS_BASE_GAIN_SFX * clamp01(self.volumes.sfx),
    tau_sec,
  }
}

///|
/// Updates any supplied user volume sliders (clamped to `[0.0, 1.0]`) and returns
/// the new numeric gain targets for all 4 bus gain nodes.
pub fn AudioMixerKernel::set_volumes(
  self : AudioMixerKernel,
  master~ : Double? = None,
  music~ : Double? = None,
  ambience~ : Double? = None,
  sfx~ : Double? = None,
  tau_sec~ : Double = DEFAULT_BUS_VOL_TAU_SEC,
) -> BusGainTargets {
  match master {
    Some(v) => self.volumes.master = clamp01(v)
    None => ()
  }
  match music {
    Some(v) => self.volumes.music = clamp01(v)
    None => ()
  }
  match ambience {
    Some(v) => self.volumes.ambience = clamp01(v)
    None => ()
  }
  match sfx {
    Some(v) => self.volumes.sfx = clamp01(v)
    None => ()
  }
  self.bus_gain_targets(tau_sec~)
}

///|
pub fn AudioMixerKernel::toggle_mute(
  self : AudioMixerKernel,
  tau_sec~ : Double = DEFAULT_BUS_VOL_TAU_SEC,
) -> BusGainTargets {
  self.muted = !self.muted
  self.bus_gain_targets(tau_sec~)
}

///|
pub fn AudioMixerKernel::set_muted(
  self : AudioMixerKernel,
  muted : Bool,
  tau_sec~ : Double = DEFAULT_BUS_VOL_TAU_SEC,
) -> BusGainTargets {
  self.muted = muted
  self.bus_gain_targets(tau_sec~)
}

///|
pub fn AudioMixerKernel::current_filter_target(
  self : AudioMixerKernel,
) -> FilterTarget {
  {
    eye_underwater: self.eye_underwater,
    cutoff_hz: if self.eye_underwater {
      UNDERWATER_CUTOFF_HZ
    } else {
      AIR_CUTOFF_HZ
    },
    q: UNDERWATER_FILTER_Q,
    tau_sec: UNDERWATER_RAMP_TAU_SEC,
    changed: false,
  }
}

///|
/// Updates eye-submerged state and emits a `FilterTarget` (`800 Hz` underwater vs `22000 Hz` air).
pub fn AudioMixerKernel::set_underwater(
  self : AudioMixerKernel,
  is_eye_underwater : Bool,
) -> FilterTarget {
  let changed = is_eye_underwater != self.eye_underwater
  self.eye_underwater = is_eye_underwater
  {
    eye_underwater: self.eye_underwater,
    cutoff_hz: if self.eye_underwater {
      UNDERWATER_CUTOFF_HZ
    } else {
      AIR_CUTOFF_HZ
    },
    q: UNDERWATER_FILTER_Q,
    tau_sec: UNDERWATER_RAMP_TAU_SEC,
    changed,
  }
}

///|
pub fn AudioMixerKernel::mark_music_started(
  self : AudioMixerKernel,
  started : Bool,
) -> Unit {
  self.music_started = started
}

///|
pub fn AudioMixerKernel::mark_ambience_started(
  self : AudioMixerKernel,
  started : Bool,
) -> Unit {
  self.ambience_started = started
}

///|
pub fn AudioMixerKernel::record_fallback(self : AudioMixerKernel) -> Unit {
  self.fallback_count = self.fallback_count + 1
}

///|
fn AudioMixerKernel::hold_music_cmd(self : AudioMixerKernel) -> MusicBedCommand {
  let day_trim = self.cue_trim_gain("music_day_meadow")
  let night_trim = self.cue_trim_gain("music_astral_midnight")
  {
    active_bed: self.active_music_bed,
    music_active: self.music_active,
    day_target: if self.music_active && self.active_music_bed == Day {
      day_trim
    } else {
      0.0
    },
    night_target: if self.music_active && self.active_music_bed == Night {
      night_trim
    } else {
      0.0
    },
    ramp: Hold,
    crossfading_until: self.music_crossfading_until,
    crossfade_started: false,
    changed: false,
  }
}

///|
/// Reconciles legacy day/night music bed gains without interrupting an active 4s crossfade.
pub fn AudioMixerKernel::sync_music_gains(
  self : AudioMixerKernel,
  now_sec : Double,
  fade_sec~ : Double = 0.45,
) -> MusicBedCommand {
  if !self.music_started {
    return self.hold_music_cmd()
  }
  if self.music_active && now_sec < self.music_crossfading_until {
    return self.hold_music_cmd()
  }
  let day_trim = self.cue_trim_gain("music_day_meadow")
  let night_trim = self.cue_trim_gain("music_astral_midnight")
  let day_target = if self.music_active && self.active_music_bed == Day {
    day_trim
  } else {
    0.0
  }
  let night_target = if self.music_active && self.active_music_bed == Night {
    night_trim
  } else {
    0.0
  }
  let raw_tau = fade_sec * 0.35
  let tau = if raw_tau < 0.05 { 0.05 } else { raw_tau }
  {
    active_bed: self.active_music_bed,
    music_active: self.music_active,
    day_target,
    night_target,
    ramp: ExponentialTarget(tau),
    crossfading_until: self.music_crossfading_until,
    crossfade_started: false,
    changed: true,
  }
}

///|
/// Smoothly fades out both legacy day/night music beds (e.g. when handing off to rendered OST).
pub fn AudioMixerKernel::fade_out_legacy_beds(
  self : AudioMixerKernel,
  fade_sec~ : Double = 1.8,
) -> MusicBedCommand {
  if !self.music_started {
    return self.hold_music_cmd()
  }
  let raw_tau = fade_sec * 0.35
  let tau = if raw_tau < 0.08 { 0.08 } else { raw_tau }
  {
    active_bed: self.active_music_bed,
    music_active: self.music_active,
    day_target: 0.0,
    night_target: 0.0,
    ramp: ExponentialTarget(tau),
    crossfading_until: self.music_crossfading_until,
    crossfade_started: false,
    changed: true,
  }
}

///|
/// Transitions from title/menu into active gameplay at `tod`.
pub fn AudioMixerKernel::start_playing(
  self : AudioMixerKernel,
  tod : Double,
  now_sec : Double,
) -> (MusicBedCommand, OstPlaybackAction) {
  self.music_active = true
  self.ost.preview_active = false
  self.active_music_bed = MusicBed::from_tod(tod)
  if self.ost.using_album_audio() {
    let ost_act = self.ost.build_play_action(self.ost.current_track_id, 1.0)
    let music_cmd = match self.ost.active_playing_id {
      Some(_) => self.hold_music_cmd()
      None => self.sync_music_gains(now_sec, fade_sec=0.35)
    }
    (music_cmd, ost_act)
  } else {
    (self.sync_music_gains(now_sec, fade_sec=0.35), NoChange)
  }
}

///|
/// Drives the 4-second dusk/dawn linear crossfade between `music_day_meadow` and
/// `music_astral_midnight`, pause/resume restoration, and low-gain self-heal recovery.
pub fn AudioMixerKernel::update_music(
  self : AudioMixerKernel,
  tod : Double,
  active : Bool,
  now_sec : Double,
  current_day_gain~ : Double = 1.0,
  current_night_gain~ : Double = 1.0,
) -> MusicBedCommand {
  let desired_bed = MusicBed::from_tod(tod)
  let was_active = self.music_active
  self.music_active = active

  if !self.music_started {
    self.active_music_bed = desired_bed
    return self.hold_music_cmd()
  }

  if !self.music_active {
    self.music_crossfading_until = 0.0
    return {
      active_bed: self.active_music_bed,
      music_active: false,
      day_target: 0.0,
      night_target: 0.0,
      ramp: ExponentialTarget(0.25),
      crossfading_until: 0.0,
      crossfade_started: false,
      changed: true,
    }
  }

  // Resuming from title/pause -> active gameplay immediately restores the active bed.
  if !was_active {
    self.active_music_bed = desired_bed
    self.music_crossfading_until = 0.0
    return self.sync_music_gains(now_sec, fade_sec=0.6)
  }

  let day_trim = self.cue_trim_gain("music_day_meadow")
  let night_trim = self.cue_trim_gain("music_astral_midnight")

  if desired_bed != self.active_music_bed {
    self.active_music_bed = desired_bed
    self.last_music_crossfade_at = now_sec
    self.music_crossfading_until = now_sec + MUSIC_CROSSFADE_SEC
    let to_day = desired_bed == Day
    return {
      active_bed: desired_bed,
      music_active: true,
      day_target: if to_day {
        day_trim
      } else {
        0.0
      },
      night_target: if to_day {
        0.0
      } else {
        night_trim
      },
      ramp: LinearRamp(MUSIC_CROSSFADE_SEC),
      crossfading_until: self.music_crossfading_until,
      crossfade_started: true,
      changed: true,
    }
  }

  // Self-heal if audio context resumed after pause left the active bed near zero.
  if now_sec >= self.music_crossfading_until {
    let active_gain = if desired_bed == Day {
      current_day_gain
    } else {
      current_night_gain
    }
    let active_trim = if desired_bed == Day { day_trim } else { night_trim }
    if active_gain < active_trim * 0.5 {
      return self.sync_music_gains(now_sec, fade_sec=0.45)
    }
  }

  self.hold_music_cmd()
}

///|
/// Explicitly pauses gameplay audio: cancels crossfade, fades beds/OST to zero,
/// zeroes ambience targets, and clears footstep stride accumulation.
pub fn AudioMixerKernel::pause(
  self : AudioMixerKernel,
  now_sec : Double,
) -> (MusicBedCommand, OstPlaybackAction, AmbienceGainTargets) {
  self.walk_accum = 0.0
  let music_cmd = self.update_music(
    if self.active_music_bed == Night {
      0.75
    } else {
      0.25
    },
    false,
    now_sec,
  )
  let ost_act : OstPlaybackAction = if self.ost.using_album_audio() &&
    !self.ost.preview_active {
    FadeOutOst(tau_sec=0.25, fade_legacy_sec=0.6)
  } else {
    NoChange
  }
  let amb = compute_ambience_targets(
    { ..AmbienceInput::default(), active: false, },
    self.muted,
    wind_trim=self.cue_trim_gain("amb_wind_meadow"),
    cave_trim=self.cue_trim_gain("amb_cave_depths"),
    shrine_trim=self.cue_trim_gain("amb_shrine_hum"),
  )
  (music_cmd, ost_act, amb)
}

///|
/// Resumes gameplay audio from pause/title, restoring music bed/OST and ambience targets.
pub fn AudioMixerKernel::resume_playback(
  self : AudioMixerKernel,
  tod : Double,
  now_sec : Double,
  ambience_input~ : AmbienceInput = AmbienceInput::default(),
) -> (MusicBedCommand, OstPlaybackAction, AmbienceGainTargets) {
  self.ost.preview_active = false
  let ost_act : OstPlaybackAction = if self.ost.using_album_audio() {
    self.ost.build_play_action(self.ost.current_track_id, 2.0)
  } else {
    NoChange
  }
  let music_cmd = if self.ost.using_album_audio() &&
    self.ost.active_playing_id is Some(_) {
    self.music_active = true
    self.hold_music_cmd()
  } else {
    self.update_music(tod, true, now_sec)
  }
  let amb = compute_ambience_targets(
    { ..ambience_input, active: true, },
    self.muted,
    wind_trim=self.cue_trim_gain("amb_wind_meadow"),
    cave_trim=self.cue_trim_gain("amb_cave_depths"),
    shrine_trim=self.cue_trim_gain("amb_shrine_hum"),
  )
  (music_cmd, ost_act, amb)
}

///|
/// Per-frame ambience, underwater filter, legacy music crossfade, and 10-track OST update.
pub fn AudioMixerKernel::update_ambient(
  self : AudioMixerKernel,
  ambience : AmbienceInput,
  ost_ctx : OstAdaptiveContext,
  now_sec : Double,
  now_ms : Double,
  current_day_gain~ : Double = 1.0,
  current_night_gain~ : Double = 1.0,
) -> FrameAudioCommands {
  let filter = self.set_underwater(ambience.eye_in_water)
  let ost_action = self.ost.update(ost_ctx, now_ms)

  let fallback_tod = match ost_ctx.tod {
    Some(t) => t
    None => if ambience.is_night { 0.75 } else { 0.25 }
  }

  let music = if self.ost.using_album_audio() {
    if ambience.active || self.ost.preview_active {
      // Zero-silence bridge: keep legacy day/night bed playing until OST buffer starts.
      match self.ost.active_playing_id {
        None =>
          self.update_music(
            fallback_tod,
            true,
            now_sec,
            current_day_gain~,
            current_night_gain~,
          )
        Some(_) => {
          self.music_active = ambience.active
          self.hold_music_cmd()
        }
      }
    } else {
      self.music_active = false
      self.fade_out_legacy_beds(fade_sec=0.6)
    }
  } else if !ambience.active && self.ost.preview_active {
    let preview_tod = match self.ost.current_track_meta() {
      Some(tr) => if tr.fallback_bed == Night { 0.75 } else { 0.25 }
      None => 0.25
    }
    self.update_music(
      preview_tod,
      true,
      now_sec,
      current_day_gain~,
      current_night_gain~,
    )
  } else {
    self.update_music(
      fallback_tod,
      ambience.active,
      now_sec,
      current_day_gain~,
      current_night_gain~,
    )
  }

  let amb_targets = compute_ambience_targets(
    ambience,
    self.muted,
    wind_trim=self.cue_trim_gain("amb_wind_meadow"),
    cave_trim=self.cue_trim_gain("amb_cave_depths"),
    shrine_trim=self.cue_trim_gain("amb_shrine_hum"),
  )

  { filter, music, ambience: amb_targets, ost_action, }
}

///|
/// Plans a named cue playback command with LUFS trim gain, bus routing, optional HRTF
/// spatial panner config, and procedural fallback tone spec. Returns `None` while muted.
pub fn AudioMixerKernel::plan_cue(
  self : AudioMixerKernel,
  cue_id : String,
  gain_scale~ : Double = 1.0,
  playback_rate~ : Double = 1.0,
  pos~ : Vec3? = None,
) -> CueCommand? {
  if self.muted {
    return None
  }
  let (bus, trim, cue_spatial) = match self.cue_meta.get(cue_id) {
    Some(meta) => (meta.bus, meta.trim_gain, meta.spatial)
    None => (Sfx, 1.0, false)
  }
  self.last_cue = Some(cue_id)
  self.events_played = self.events_played + 1
  let rate = if playback_rate.is_nan() || playback_rate.is_inf() {
    1.0
  } else {
    playback_rate
  }
  let scale = if gain_scale.is_nan() || gain_scale.is_inf() {
    1.0
  } else {
    gain_scale
  }
  let (spatial, panner) = match pos {
    Some(p) =>
      if cue_spatial {
        (true, Some(default_panner_config(p)))
      } else {
        (false, None)
      }
    None => (false, None)
  }
  Some({
    cue_id,
    bus,
    gain: trim * scale,
    playback_rate: rate,
    spatial,
    panner,
    fallback_tone: procedural_fallback_tone(cue_id),
  })
}

///|
/// Plans a queued engine frame event (`mc_audio_events`), applying footstep pitch jitter
/// automatically whenever `cue_id` starts with `"step_"`.
pub fn AudioMixerKernel::plan_frame_event(
  self : AudioMixerKernel,
  cue_id : String,
  pos~ : Vec3? = None,
  unit_jitter~ : Double? = None,
) -> CueCommand? {
  let rate = if cue_id.has_prefix("step_") {
    let u = match unit_jitter {
      Some(v) => v
      None => self.next_unit_jitter()
    }
    footstep_pitch_rate(u)
  } else {
    1.0
  }
  self.plan_cue(cue_id, playback_rate=rate, pos~)
}

///|
/// Accumulates horizontal travel distance and emits a material footstep cue every
/// `0.45` blocks with `[0.92, 1.08]` pitch jitter and `0.62` gain scale.
pub fn AudioMixerKernel::update_footsteps(
  self : AudioMixerKernel,
  horiz_dist : Double,
  in_water~ : Bool = false,
  on_ground~ : Bool = true,
  flying~ : Bool = false,
  ground_block_id~ : Int32 = 1,
  active~ : Bool = true,
  unit_jitter~ : Double? = None,
) -> CueCommand? {
  if !active || flying || (!on_ground && !in_water) {
    self.walk_accum = 0.0
    return None
  }
  let d = if horiz_dist.is_nan() || horiz_dist.is_inf() || horiz_dist < 0.0 {
    0.0
  } else {
    horiz_dist
  }
  self.walk_accum = self.walk_accum + d
  if self.walk_accum < FOOTSTEP_STRIDE_BLOCKS {
    return None
  }
  let rem = self.walk_accum - FOOTSTEP_STRIDE_BLOCKS
  let cap = FOOTSTEP_STRIDE_BLOCKS * 0.5
  self.walk_accum = if rem < cap { rem } else { cap }

  let cue_id = footstep_cue_for_block(ground_block_id, in_water)
  let u = match unit_jitter {
    Some(v) => v
    None => self.next_unit_jitter()
  }
  let rate = footstep_pitch_rate(u)
  self.plan_cue(cue_id, playback_rate=rate, gain_scale=FOOTSTEP_GAIN)
}

///|
/// Rate-limited footstep trigger (`390 ms` water, `250 ms` sprinting, `330 ms` walking).
pub fn AudioMixerKernel::play_step(
  self : AudioMixerKernel,
  now_ms : Double,
  in_water~ : Bool = false,
  sprinting~ : Bool = false,
  ground_block_id~ : Int32 = 1,
  unit_jitter~ : Double? = None,
) -> CueCommand? {
  let interval = step_interval_ms(in_water, sprinting)
  if now_ms - self.last_step_at_ms < interval {
    return None
  }
  self.last_step_at_ms = now_ms
  self.update_footsteps(
    FOOTSTEP_STRIDE_BLOCKS,
    in_water~,
    on_ground=true,
    flying=false,
    ground_block_id~,
    active=true,
    unit_jitter~,
  )
}

///|
pub fn AudioMixerKernel::plan_break(
  self : AudioMixerKernel,
  block_id : Int32,
  pos~ : Vec3? = None,
  gain_scale~ : Double = 1.0,
) -> CueCommand? {
  self.plan_cue(break_cue_for_block(block_id), gain_scale~, pos~)
}

///|
pub fn AudioMixerKernel::plan_place(
  self : AudioMixerKernel,
  block_id : Int32,
  pos~ : Vec3? = None,
) -> CueCommand? {
  self.plan_cue(place_cue_for_block(block_id), pos~)
}

///|
pub fn AudioMixerKernel::plan_splash(
  self : AudioMixerKernel,
  entering~ : Bool = true,
  pos~ : Vec3? = None,
) -> CueCommand? {
  if !entering {
    return None
  }
  self.plan_cue("splash_water", pos~)
}

///|
pub fn AudioMixerKernel::plan_land(
  self : AudioMixerKernel,
  impact_speed~ : Double = 5.0,
) -> CueCommand? {
  let (cue_id, rate, scale) = land_cue_params(impact_speed)
  self.plan_cue(cue_id, playback_rate=rate, gain_scale=scale)
}

///|
pub fn AudioMixerKernel::plan_slot(self : AudioMixerKernel) -> CueCommand? {
  self.plan_cue("ui_click", gain_scale=1.45)
}

///|
pub fn AudioMixerKernel::plan_ui_click(self : AudioMixerKernel) -> CueCommand? {
  self.plan_cue("ui_click", gain_scale=1.45)
}

///|
pub fn AudioMixerKernel::plan_craft(self : AudioMixerKernel) -> CueCommand? {
  self.plan_cue("craft_anvil")
}

///|
pub fn AudioMixerKernel::plan_chest_open(
  self : AudioMixerKernel,
  pos~ : Vec3? = None,
) -> CueCommand? {
  self.plan_cue("chest_open", pos~)
}

///|
pub fn AudioMixerKernel::plan_smelt(
  self : AudioMixerKernel,
  pos~ : Vec3? = None,
) -> CueCommand? {
  self.plan_cue("smelt_fire", pos~)
}

///|
pub fn AudioMixerKernel::plan_eat(self : AudioMixerKernel) -> CueCommand? {
  self.plan_cue("eat_food")
}

///|
pub fn AudioMixerKernel::plan_hurt(self : AudioMixerKernel) -> CueCommand? {
  self.plan_cue("hurt_impact")
}

///|
pub fn AudioMixerKernel::plan_shrine_chime(
  self : AudioMixerKernel,
  pos~ : Vec3? = None,
) -> CueCommand? {
  let target_pos = match pos {
    Some(p) => Some(p)
    None => Some(shrine_pos())
  }
  self.plan_cue("shrine_chime", pos=target_pos)
}

///|
pub fn AudioMixerKernel::plan_toggle_time(
  self : AudioMixerKernel,
  is_midnight : Bool,
  now_sec : Double,
  current_day_gain~ : Double = 1.0,
  current_night_gain~ : Double = 1.0,
) -> (MusicBedCommand, CueCommand?) {
  let music_cmd = self.update_music(
    if is_midnight {
      0.75
    } else {
      0.25
    },
    true,
    now_sec,
    current_day_gain~,
    current_night_gain~,
  )
  let chime = self.plan_cue(
    "shrine_chime",
    pos=Some(shrine_pos()),
    gain_scale=0.65,
  )
  (music_cmd, chime)
}
