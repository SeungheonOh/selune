///|
/// Pure-MoonBit 10-track OST adaptive & album state machine ("The Silk of Seven Stars").
/// Encodes adaptive chapter selection, 3.0s normal / 1.2s urgent hysteresis,
/// OST LUFS trim calibration, manual album track selection/cycling, unlooped track
/// handoff, and legacy day/night fallback bed routing.

///|
pub const OST_ALBUM_TITLE : String = "The Silk of Seven Stars"

///|
pub const OST_ALBUM_SUBTITLE : String = "Ten Luminous Chapters from Selûne's Living Dream"

///|
pub const OST_DEFAULT_TRACK_ID : String = "ost_02_sunlit_moonmeadow"

///|
pub const OST_URGENT_TRACK_ID : String = "ost_09_ripples_at_the_edge_of_sleep"

///|
pub const OST_TRACK_COUNT : Int32 = 10

///|
pub const OST_HYSTERESIS_NORMAL_MS : Double = 3000.0

///|
pub const OST_HYSTERESIS_URGENT_MS : Double = 1200.0

///|
pub const OST_TRIM_REF_LUFS : Double = -21.0

///|
pub const OST_TRIM_SCALE : Double = 0.92

///|
pub const OST_TRIM_MIN : Double = 0.35

///|
pub const OST_TRIM_MAX : Double = 1.15

///|
pub const OST_DEFAULT_LUFS : Double = -18.5

///|
pub const OST_MIN_CROSSFADE_SEC : Double = 0.35

///|
pub const OST_HANDOFF_CROSSFADE_SEC : Double = 4.0

///|
pub const OST_ALBUM_SELECT_CROSSFADE_SEC : Double = 1.6

///|
pub const OST_URGENT_CROSSFADE_SEC : Double = 2.4

///|
pub const OST_DEFAULT_CROSSFADE_SEC : Double = 4.0

///|
#derive(Eq, Debug)
pub(all) enum OstMode {
  Adaptive
  Album
}

///|
pub fn OstMode::name(self : OstMode) -> String {
  match self {
    Adaptive => "adaptive"
    Album => "album"
  }
}

///|
pub fn OstMode::from_name(name : String) -> OstMode {
  if name == "album" {
    Album
  } else {
    Adaptive
  }
}

///|
#derive(Eq, Debug)
pub(all) struct OstTrackMeta {
  track_number : Int32
  id : String
  title : String
  key_mode : String
  looping : Bool
  target_lufs : Double
  fallback_bed : MusicBed
}

///|
/// Built-in 10-track catalog for "The Silk of Seven Stars" matching `ost-album-sheet.json`.
pub fn default_ost_tracks() -> Array[OstTrackMeta] {
  [
    {
      track_number: 1,
      id: "ost_01_awakening_in_the_dream",
      title: "Awakening in the Dream (A Fold in the Silver Mist)",
      key_mode: "D Lydian",
      looping: false,
      target_lufs: -18.5,
      fallback_bed: Day,
    },
    {
      track_number: 2,
      id: "ost_02_sunlit_moonmeadow",
      title: "Sunlit Moonmeadow",
      key_mode: "G Ionian",
      looping: true,
      target_lufs: -18.2,
      fallback_bed: Day,
    },
    {
      track_number: 3,
      id: "ost_03_silverpine_highlands",
      title: "Silverpine Highlands",
      key_mode: "E Dorian",
      looping: true,
      target_lufs: -18.6,
      fallback_bed: Day,
    },
    {
      track_number: 4,
      id: "ost_04_starlight_canyon",
      title: "Starlight Canyon",
      key_mode: "A Mixolydian",
      looping: true,
      target_lufs: -18.3,
      fallback_bed: Day,
    },
    {
      track_number: 5,
      id: "ost_05_caverns_of_liquid_starlight",
      title: "Caverns of Liquid Starlight",
      key_mode: "B Aeolian",
      looping: true,
      target_lufs: -18.9,
      fallback_bed: Night,
    },
    {
      track_number: 6,
      id: "ost_06_hands_of_silverfire",
      title: "Hands of Silverfire (The Co-Dreamer)",
      key_mode: "D Ionian",
      looping: true,
      target_lufs: -18.2,
      fallback_bed: Day,
    },
    {
      track_number: 7,
      id: "ost_07_turning_of_the_eight_moons",
      title: "Turning of the Eight Moons",
      key_mode: "A Dorian",
      looping: true,
      target_lufs: -18.5,
      fallback_bed: Night,
    },
    {
      track_number: 8,
      id: "ost_08_astral_midnight",
      title: "Astral Midnight",
      key_mode: "E Aeolian",
      looping: true,
      target_lufs: -18.9,
      fallback_bed: Night,
    },
    {
      track_number: 9,
      id: "ost_09_ripples_at_the_edge_of_sleep",
      title: "Ripples at the Edge of Sleep",
      key_mode: "B Phrygian",
      looping: true,
      target_lufs: -18.7,
      fallback_bed: Night,
    },
    {
      track_number: 10,
      id: "ost_10_silver_dawn",
      title: "Silver Dawn (The Dream Endures)",
      key_mode: "D Lydian",
      looping: false,
      target_lufs: -18.2,
      fallback_bed: Day,
    },
  ]
}

///|
/// Calibrates OST track trim gain relative to the music bus (`-21.0 LUFS` ref, `* 0.92`),
/// clamped to `[0.35, 1.15]`.
pub fn ost_lufs_to_trim_gain(target_lufs : Double) -> Double {
  let lufs = if target_lufs.is_nan() || target_lufs.is_inf() {
    OST_DEFAULT_LUFS
  } else {
    target_lufs
  }
  let linear = @math.pow(10.0, (OST_TRIM_REF_LUFS - lufs) / 20.0) *
    OST_TRIM_SCALE
  clamp_range(linear, OST_TRIM_MIN, OST_TRIM_MAX)
}

///|
#derive(Eq, Debug)
pub(all) struct OstAdaptiveContext {
  dist_to_shrine : Double
  is_night : Bool
  tod : Double?
  player_y : Double
  sky_light : Int32
  biome : String
  open_screen : String
  nearby_hostile : Bool
  near_world_edge : Bool
  moonbit_ost_track : String?
  active : Bool
}

///|
pub fn OstAdaptiveContext::default() -> OstAdaptiveContext {
  {
    dist_to_shrine: 30.0,
    is_night: false,
    tod: Some(0.25),
    player_y: 20.0,
    sky_light: 15,
    biome: "Moonmeadow",
    open_screen: "",
    nearby_hostile: false,
    near_world_edge: false,
    moonbit_ost_track: None,
    active: true,
  }
}

///|
#derive(Eq, Debug)
pub(all) struct OstSelection {
  track_id : String
  crossfade_sec : Double
  urgent : Bool
}

///|
#derive(Eq, Debug)
pub(all) enum OstPlaybackAction {
  NoChange
  PlayOstTrack(
    track_id~ : String,
    crossfade_sec~ : Double,
    trim_gain~ : Double,
    looping~ : Bool,
    fade_legacy_sec~ : Double,
  )
  FadeOutOst(tau_sec~ : Double, fade_legacy_sec~ : Double)
  FallbackToLegacyBed(bed~ : MusicBed, fade_sec~ : Double)
}

///|
#derive(Eq, Debug)
pub(all) struct OstInfoSnapshot {
  title : String
  subtitle : String
  track_count : Int32
  rendered_count : Int32
  mode : OstMode
  using_album_audio : Bool
  current_track_id : String
  current_track_number : Int32
  current_track_title : String
  current_key_mode : String
}

///|
/// Pure-MoonBit 10-track OST playlist & hysteresis controller.
pub(all) struct OstPlaylistState {
  tracks : Array[OstTrackMeta]
  rendered_tracks : Map[String, Double]
  mut mode : OstMode
  mut current_track_id : String
  mut desired_track_id : String
  mut preview_active : Bool
  mut has_seen_night : Bool
  mut has_switched : Bool
  mut last_switch_at_ms : Double
  mut switch_pending_id : String?
  mut switch_pending_since_ms : Double
  mut active_playing_id : String?
}

///|
pub fn OstPlaylistState::new() -> OstPlaylistState {
  {
    tracks: default_ost_tracks(),
    rendered_tracks: Map([]),
    mode: Adaptive,
    current_track_id: OST_DEFAULT_TRACK_ID,
    desired_track_id: OST_DEFAULT_TRACK_ID,
    preview_active: false,
    has_seen_night: false,
    has_switched: false,
    last_switch_at_ms: 0.0,
    switch_pending_id: None,
    switch_pending_since_ms: 0.0,
    active_playing_id: None,
  }
}

///|
pub fn OstPlaylistState::find_track_index(
  self : OstPlaylistState,
  track_id : String,
) -> Int32? {
  for i in 0..<self.tracks.length() {
    if self.tracks[i].id == track_id {
      return Some(i)
    }
  }
  None
}

///|
pub fn OstPlaylistState::find_track(
  self : OstPlaylistState,
  track_id : String,
) -> OstTrackMeta? {
  match self.find_track_index(track_id) {
    Some(i) => Some(self.tracks[i])
    None => None
  }
}

///|
pub fn OstPlaylistState::current_track_meta(
  self : OstPlaylistState,
) -> OstTrackMeta? {
  match self.find_track(self.current_track_id) {
    Some(tr) => Some(tr)
    None => if self.tracks.length() > 0 { Some(self.tracks[0]) } else { None }
  }
}

///|
/// Marks a track ID as having a rendered audio asset available in `audio/ost/manifest.json`.
pub fn OstPlaylistState::mark_track_rendered(
  self : OstPlaylistState,
  track_id : String,
  target_lufs~ : Double? = None,
) -> Unit {
  let lufs = match target_lufs {
    Some(v) => v
    None =>
      match self.find_track(track_id) {
        Some(tr) => tr.target_lufs
        None => OST_DEFAULT_LUFS
      }
  }
  self.rendered_tracks[track_id] = lufs
}

///|
/// Marks all 10 tracks of the album as rendered and ready for playback.
pub fn OstPlaylistState::mark_all_tracks_rendered(
  self : OstPlaylistState,
) -> Unit {
  for tr in self.tracks {
    self.rendered_tracks[tr.id] = tr.target_lufs
  }
}

///|
pub fn OstPlaylistState::has_rendered_ost(
  self : OstPlaylistState,
  track_id : String,
) -> Bool {
  self.rendered_tracks.contains(track_id)
}

///|
pub fn OstPlaylistState::using_album_audio(self : OstPlaylistState) -> Bool {
  self.rendered_tracks.length() > 0 &&
  self.has_rendered_ost(self.current_track_id)
}

///|
pub fn OstPlaylistState::mark_track_started(
  self : OstPlaylistState,
  track_id : String,
) -> Unit {
  self.active_playing_id = Some(track_id)
}

///|
pub fn OstPlaylistState::mark_track_stopped(self : OstPlaylistState) -> Unit {
  self.active_playing_id = None
}

///|
pub fn OstPlaylistState::track_trim_gain(
  self : OstPlaylistState,
  track_id : String,
) -> Double {
  let lufs = match self.find_track(track_id) {
    Some(tr) => tr.target_lufs
    None =>
      match self.rendered_tracks.get(track_id) {
        Some(v) => v
        None => OST_DEFAULT_LUFS
      }
  }
  ost_lufs_to_trim_gain(lufs)
}

///|
pub fn OstPlaylistState::build_play_action(
  self : OstPlaylistState,
  track_id : String,
  crossfade_sec : Double,
) -> OstPlaybackAction {
  if !self.has_rendered_ost(track_id) {
    let bed = match self.find_track(track_id) {
      Some(tr) => tr.fallback_bed
      None => Day
    }
    return FallbackToLegacyBed(bed~, fade_sec=0.8)
  }
  let cf = if crossfade_sec < OST_MIN_CROSSFADE_SEC {
    OST_MIN_CROSSFADE_SEC
  } else {
    crossfade_sec
  }
  let fade_legacy = if cf < 2.5 { cf } else { 2.5 }
  let looping = match self.find_track(track_id) {
    Some(tr) => tr.looping
    None => true
  }
  let trim_gain = self.track_trim_gain(track_id)
  PlayOstTrack(
    track_id~,
    crossfade_sec=cf,
    trim_gain~,
    looping~,
    fade_legacy_sec=fade_legacy,
  )
}

///|
/// Evaluates the adaptive soundtrack chapter priority rules matching `audio.js`:
/// crafting/furnace -> caverns -> night threat/edge (urgent) -> twilight/midnight/dawn -> biome.
pub fn OstPlaylistState::select_adaptive_track(
  self : OstPlaylistState,
  ctx : OstAdaptiveContext,
) -> OstSelection {
  let tod_night_flag = match ctx.tod {
    Some(t) => !t.is_nan() && !t.is_inf() && t >= 0.56
    None => false
  }
  if ctx.is_night || tod_night_flag {
    self.has_seen_night = true
  }

  if ctx.open_screen == "crafting" || ctx.open_screen == "furnace" {
    return {
      track_id: "ost_06_hands_of_silverfire",
      crossfade_sec: 3.0,
      urgent: false,
    }
  }
  if ctx.player_y < CAVE_MAX_PLAYER_Y && ctx.sky_light < CAVE_MAX_SKY_LIGHT {
    return {
      track_id: "ost_05_caverns_of_liquid_starlight",
      crossfade_sec: 3.5,
      urgent: false,
    }
  }
  if ctx.is_night && (ctx.nearby_hostile || ctx.near_world_edge) {
    return {
      track_id: OST_URGENT_TRACK_ID,
      crossfade_sec: OST_URGENT_CROSSFADE_SEC,
      urgent: true,
    }
  }
  match ctx.tod {
    Some(t) =>
      if !t.is_nan() && !t.is_inf() {
        if t >= 0.44 && t < 0.58 {
          return {
            track_id: "ost_07_turning_of_the_eight_moons",
            crossfade_sec: 4.5,
            urgent: false,
          }
        }
        if t >= 0.58 {
          return {
            track_id: "ost_08_astral_midnight",
            crossfade_sec: 5.0,
            urgent: false,
          }
        }
        if t >= 0.0 &&
          t < 0.12 &&
          (self.has_seen_night || ctx.dist_to_shrine < 22.0) {
          return {
            track_id: "ost_10_silver_dawn",
            crossfade_sec: 4.0,
            urgent: false,
          }
        }
      }
    None =>
      if ctx.is_night {
        return {
          track_id: "ost_08_astral_midnight",
          crossfade_sec: 4.5,
          urgent: false,
        }
      }
  }
  if ctx.biome == "Starlight Canyon" {
    return {
      track_id: "ost_04_starlight_canyon",
      crossfade_sec: 4.0,
      urgent: false,
    }
  }
  if ctx.biome == "Silverpine Highlands" {
    return {
      track_id: "ost_03_silverpine_highlands",
      crossfade_sec: 4.0,
      urgent: false,
    }
  }
  {
    track_id: OST_DEFAULT_TRACK_ID,
    crossfade_sec: OST_DEFAULT_CROSSFADE_SEC,
    urgent: false,
  }
}

///|
/// Advances OST hysteresis and returns the playback command for this frame.
/// Normal switches require `3000 ms` of continuous agreement; urgent switches
/// (`ost_09_ripples_at_the_edge_of_sleep`) require `1200 ms`.
pub fn OstPlaylistState::update(
  self : OstPlaylistState,
  ctx : OstAdaptiveContext,
  now_ms : Double,
) -> OstPlaybackAction {
  if ctx.active {
    self.preview_active = false
  }

  let mut switched_crossfade : Double? = None
  if self.mode == Adaptive {
    let choice = match ctx.moonbit_ost_track {
      Some(tid) =>
        match self.find_track(tid) {
          Some(_) => {
            let urgent = tid == OST_URGENT_TRACK_ID
            {
              track_id: tid,
              crossfade_sec: if urgent {
                OST_URGENT_CROSSFADE_SEC
              } else {
                OST_DEFAULT_CROSSFADE_SEC
              },
              urgent,
            }
          }
          None => self.select_adaptive_track(ctx)
        }
      None => self.select_adaptive_track(ctx)
    }

    if choice.track_id != self.current_track_id {
      let cooldown_ms = if choice.urgent {
        OST_HYSTERESIS_URGENT_MS
      } else {
        OST_HYSTERESIS_NORMAL_MS
      }
      if self.switch_pending_id != Some(choice.track_id) {
        self.switch_pending_id = Some(choice.track_id)
        self.switch_pending_since_ms = now_ms
      } else if now_ms - self.switch_pending_since_ms >= cooldown_ms ||
        !self.has_switched {
        self.current_track_id = choice.track_id
        self.desired_track_id = choice.track_id
        self.has_switched = true
        self.last_switch_at_ms = now_ms
        self.switch_pending_id = None
        switched_crossfade = Some(choice.crossfade_sec)
      }
    } else {
      self.switch_pending_id = None
    }
  }

  if self.using_album_audio() {
    if ctx.active || self.preview_active {
      match switched_crossfade {
        Some(cf) => self.build_play_action(self.current_track_id, cf)
        None =>
          if self.active_playing_id != Some(self.current_track_id) {
            self.build_play_action(self.current_track_id, 2.0)
          } else {
            NoChange
          }
      }
    } else {
      FadeOutOst(tau_sec=0.25, fade_legacy_sec=0.6)
    }
  } else if !ctx.active && self.preview_active {
    let bed = match self.current_track_meta() {
      Some(tr) => tr.fallback_bed
      None => Day
    }
    FallbackToLegacyBed(bed~, fade_sec=0.8)
  } else {
    NoChange
  }
}

///|
pub fn OstPlaylistState::set_mode(
  self : OstPlaylistState,
  mode : OstMode,
) -> OstMode {
  self.mode = mode
  if mode == Adaptive {
    self.preview_active = false
  }
  self.mode
}

///|
fn OstPlaylistState::commit_manual_select(
  self : OstPlaylistState,
  track : OstTrackMeta,
  preview : Bool,
) -> (OstTrackMeta?, OstPlaybackAction) {
  self.mode = Album
  self.current_track_id = track.id
  self.desired_track_id = track.id
  self.preview_active = preview
  self.has_switched = true
  self.switch_pending_id = None
  let action = if self.has_rendered_ost(track.id) {
    self.build_play_action(track.id, OST_ALBUM_SELECT_CROSSFADE_SEC)
  } else {
    FallbackToLegacyBed(bed=track.fallback_bed, fade_sec=0.8)
  }
  (Some(track), action)
}

///|
/// Selects a track by 0-based index (clamped to `[0, len - 1]`), switching into `Album` mode.
pub fn OstPlaylistState::select_track_by_index(
  self : OstPlaylistState,
  index : Int32,
  preview~ : Bool = false,
) -> (OstTrackMeta?, OstPlaybackAction) {
  let n = self.tracks.length()
  if n == 0 {
    return (None, NoChange)
  }
  let idx = if index < 0 { 0 } else if index >= n { n - 1 } else { index }
  self.commit_manual_select(self.tracks[idx], preview)
}

///|
/// Selects a track by exact track ID, switching into `Album` mode.
pub fn OstPlaylistState::select_track_by_id(
  self : OstPlaylistState,
  track_id : String,
  preview~ : Bool = false,
) -> (OstTrackMeta?, OstPlaybackAction) {
  match self.find_track(track_id) {
    Some(tr) => self.commit_manual_select(tr, preview)
    None => (None, NoChange)
  }
}

///|
/// Steps forward or backward across the 10-track album with clean modulo wrap-around.
pub fn OstPlaylistState::step_track(
  self : OstPlaylistState,
  delta~ : Int32 = 1,
  preview~ : Bool = false,
) -> (OstTrackMeta?, OstPlaybackAction) {
  let n = self.tracks.length()
  if n == 0 {
    return (None, NoChange)
  }
  let cur_idx = match self.find_track_index(self.current_track_id) {
    Some(i) => i
    None => 0
  }
  let next_idx = ((cur_idx + delta) % n + n) % n
  self.select_track_by_index(next_idx, preview~)
}

///|
/// Handles natural end-of-buffer (`src.onended`):
/// - In `Album` mode (while active or previewing), advances to the next track.
/// - In `Adaptive` mode (while active), hands off unlooped Track 1 / Track 10 to `ost_02_sunlit_moonmeadow`.
pub fn OstPlaylistState::on_track_ended(
  self : OstPlaylistState,
  music_active : Bool,
) -> OstPlaybackAction {
  self.active_playing_id = None
  if self.mode == Album && (music_active || self.preview_active) {
    let (_, action) = self.step_track(delta=1, preview=self.preview_active)
    action
  } else if self.mode == Adaptive && music_active {
    self.current_track_id = OST_DEFAULT_TRACK_ID
    self.desired_track_id = OST_DEFAULT_TRACK_ID
    self.switch_pending_id = None
    self.build_play_action(OST_DEFAULT_TRACK_ID, OST_HANDOFF_CROSSFADE_SEC)
  } else {
    NoChange
  }
}

///|
pub fn OstPlaylistState::info(self : OstPlaylistState) -> OstInfoSnapshot {
  let (cur_id, cur_num, cur_title, cur_key) = match self.current_track_meta() {
    Some(tr) => (tr.id, tr.track_number, tr.title, tr.key_mode)
    None => (self.current_track_id, 1, "Sunlit Moonmeadow", "")
  }
  {
    title: OST_ALBUM_TITLE,
    subtitle: OST_ALBUM_SUBTITLE,
    track_count: if self.tracks.length() > 0 {
      self.tracks.length()
    } else {
      OST_TRACK_COUNT
    },
    rendered_count: self.rendered_tracks.length(),
    mode: self.mode,
    using_album_audio: self.using_album_audio(),
    current_track_id: cur_id,
    current_track_number: cur_num,
    current_track_title: cur_title,
    current_key_mode: cur_key,
  }
}
