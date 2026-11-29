// SeluneCraft v2 sanctuary, spawn-safety and 10-track adaptive OST model (Quint 0.35.0).
//
// Models four v2 runtime invariants directly derived from the MoonBit engine
// (`src/web/bridge.mbt`, `src/entities/entities.mbt`, `src/survival/inventory.mbt`,
// `src/survival/sky.mbt`) and Web Audio soundtrack director (`web/audio.js`):
//   1. Daytime spawn (`initial_tod < 0.5`, scaled as hundredths `0..99` with `NIGHT_TOD = 50`).
//   2. Survival starter sword (`slot0 == "MoonsteelSword"` at world creation and respawn).
//   3. Moonstone Shrine 18-block hostile exclusion (`dist^2 >= 324` from `(56, 56)`).
//   4. 10-track OST adaptive hysteresis ("The Silk of Seven Stars": track membership
//      plus armed pending dwell of 1200 ms urgent / 3000 ms standard before switching).
//
// Requirements: SC2-001 (game mode), SC2-004 (shrine respawn), SC2-012 (hostile spawn),
// SC2-013 (day/night sky), SC2-015 (audio mixer / OST), SC2-016 (formal coverage).
module sanctuary_and_ost {
  // ---- constants --------------------------------------------------------
  pure val DAY_SCALE = 100              // scaled hundredths of a day [0.00, 1.00)
  pure val DEFAULT_TOD = 25             // 0.25 daytime spawn (bridge.mbt DEFAULT_TOD)
  pure val NIGHT_TOD = 50               // 0.50 night threshold (sky.mbt is_night)
  pure val TWILIGHT_START = 44          // 0.44 Track 7 start
  pure val SEEN_NIGHT_TOD = 56          // 0.56 marks has_seen_night
  pure val MIDNIGHT_START = 58          // 0.58 Track 8 start
  pure val DAWN_END = 12                // 0.12 Track 10 end
  pure val SHRINE_X = 56
  pure val SHRINE_Z = 56
  pure val SANCTUARY_RADIUS = 18
  pure val SANCTUARY_R2 = SANCTUARY_RADIUS * SANCTUARY_RADIUS // 324
  pure val BANISH_R2 = 20 * 20          // 400 (clear_hostiles_near on respawn)
  pure val NEAR_SHRINE_R2 = 22 * 22     // 484 (bridge.mbt dawn shrine check)
  pure val HOSTILE_PROX_R2 = 18 * 18    // 324 (bridge.mbt Track 9 proximity)
  pure val MAX_HOSTILES = 4
  pure val OST_URGENT_CD_MS = 1200      // audio.js urgent cooldown (Track 9)
  pure val OST_STD_CD_MS = 3000         // audio.js standard cooldown

  pure val MODES = Set("Survival", "Creative")
  pure val BIOMES = Set("Moonmeadow", "Silverpine Highlands", "Starlight Canyon")
  pure val SCREENS = Set("", "crafting", "furnace")
  pure val OST_TRACKS = Set(
    "ost_01_awakening_in_the_dream",
    "ost_02_sunlit_moonmeadow",
    "ost_03_silverpine_highlands",
    "ost_04_starlight_canyon",
    "ost_05_caverns_of_liquid_starlight",
    "ost_06_hands_of_silverfire",
    "ost_07_turning_of_the_eight_moons",
    "ost_08_astral_midnight",
    "ost_09_ripples_at_the_edge_of_sleep",
    "ost_10_silver_dawn",
  )

  // Representative 2D grid spanning 20 blocks around the shrine (both inside and outside 18).
  pure val SPAWN_COORDS = 36.to(76)
  pure val PLAYER_COORDS = Set(8, 38, 56, 74, 104)
  pure val PLAYER_YS = Set(10, 20)
  pure val TOD_DELTAS = Set(6, 15, 25)
  pure val DT_STEPS_MS = Set(600, 1200, 1500)

  type Pos = { x: int, z: int }

  type State = {
    mode: str,
    initial_tod: int,                   // spawn time of day in [0, 99], strictly < 50
    tod: int,                           // current time of day in [0, 99]
    has_seen_night: bool,
    slot0: str,                         // hotbar slot 0 item
    at_spawn: bool,                     // true on world creation and Survival respawn
    player_x: int,
    player_y: int,
    player_z: int,
    biome: str,
    open_screen: str,
    hostiles: Set[Pos],
    ost_mode: str,                      // "adaptive" | "album"
    ost_current: str,
    ost_pending: str,                   // "" when idle, else pending candidate in OST_TRACKS
    ost_pending_ms: int,
    ost_has_switched: bool,
    // Ghost state recording previous step's OST hysteresis registers.
    prev_ost_current: str,
    prev_ost_pending: str,
    prev_ost_pending_ms: int,
    prev_ost_had_switched: bool,
    last_dt_ms: int,
    last_switch_manual: bool,
  }

  var s: State

  // ---- helpers ----------------------------------------------------------
  pure def dist2(ax: int, az: int, bx: int, bz: int): int =
    (ax - bx) * (ax - bx) + (az - bz) * (az - bz)

  pure def dist2ToShrine(x: int, z: int): int = dist2(x, z, SHRINE_X, SHRINE_Z)

  pure def isNight(t: int): bool = t >= NIGHT_TOD

  pure def nearShrine(st: State): bool =
    dist2ToShrine(st.player_x, st.player_z) < NEAR_SHRINE_R2

  pure def nearWorldEdge(st: State): bool =
    st.player_x < 10 or st.player_x > 102 or st.player_z < 10 or st.player_z > 102

  pure def hasNearbyHostile(st: State): bool =
    st.hostiles.exists(m => dist2(m.x, m.z, st.player_x, st.player_z) <= HOSTILE_PROX_R2)

  pure def ostCooldownMs(track: str): int =
    if (track == "ost_09_ripples_at_the_edge_of_sleep") OST_URGENT_CD_MS else OST_STD_CD_MS

  // Priority-ordered 10-track adaptive soundtrack selector matching bridge.mbt::compute_ost_track.
  pure def computeOstTrack(st: State): str =
    if (st.open_screen == "crafting" or st.open_screen == "furnace")
      "ost_06_hands_of_silverfire"
    else if (st.player_y < 18)
      "ost_05_caverns_of_liquid_starlight"
    else if (isNight(st.tod) and (hasNearbyHostile(st) or nearWorldEdge(st)))
      "ost_09_ripples_at_the_edge_of_sleep"
    else if (st.tod >= TWILIGHT_START and st.tod < MIDNIGHT_START)
      "ost_07_turning_of_the_eight_moons"
    else if (st.tod >= MIDNIGHT_START)
      "ost_08_astral_midnight"
    else if (st.tod >= 0 and st.tod < DAWN_END and (st.has_seen_night or nearShrine(st)))
      "ost_10_silver_dawn"
    else if (st.biome == "Starlight Canyon")
      "ost_04_starlight_canyon"
    else if (st.biome == "Silverpine Highlands")
      "ost_03_silverpine_highlands"
    else
      "ost_02_sunlit_moonmeadow"

  // Every transition snapshots the OST hysteresis registers it started from.
  action commit(nx: State, manual: bool, dt: int): bool = s' = {
    ...nx,
    prev_ost_current: s.ost_current,
    prev_ost_pending: s.ost_pending,
    prev_ost_pending_ms: s.ost_pending_ms,
    prev_ost_had_switched: s.ost_has_switched,
    last_dt_ms: dt,
    last_switch_manual: manual,
  }

  action init = s' = {
    mode: "Survival",
    initial_tod: DEFAULT_TOD,
    tod: DEFAULT_TOD,
    has_seen_night: false,
    slot0: "MoonsteelSword",
    at_spawn: true,
    player_x: SHRINE_X,
    player_y: 20,
    player_z: SHRINE_Z,
    biome: "Moonmeadow",
    open_screen: "",
    hostiles: Set(),
    ost_mode: "adaptive",
    ost_current: "ost_02_sunlit_moonmeadow",
    ost_pending: "",
    ost_pending_ms: 0,
    ost_has_switched: false,
    prev_ost_current: "ost_02_sunlit_moonmeadow",
    prev_ost_pending: "",
    prev_ost_pending_ms: 0,
    prev_ost_had_switched: false,
    last_dt_ms: 0,
    last_switch_manual: false,
  }

  // ---- world creation, sky & starter sword (SC2-001, SC2-004, SC2-013) --
  action new_world(m: str): bool = all {
    m.in(MODES),
    commit({ ...s,
      mode: m,
      initial_tod: DEFAULT_TOD,
      tod: DEFAULT_TOD,
      has_seen_night: false,
      slot0: if (m == "Survival") "MoonsteelSword" else "Grass",
      at_spawn: true,
      player_x: SHRINE_X,
      player_y: 20,
      player_z: SHRINE_Z,
      biome: "Moonmeadow",
      open_screen: "",
      hostiles: Set(),
    }, false, 0),
  }

  action advance_tod(delta: int): bool = all {
    delta > 0,
    val nt = (s.tod + delta) % DAY_SCALE
    val seen = s.has_seen_night or isNight(nt) or nt >= SEEN_NIGHT_TOD
    commit({ ...s, tod: nt, has_seen_night: seen }, false, 0),
  }

  action drop_slot0: bool = all {
    s.mode == "Survival",
    s.slot0 != "Empty",
    commit({ ...s, slot0: "Empty", at_spawn: false }, false, 0),
  }

  // Survival respawn at Moonstone Shrine: banishes hostiles within 20 blocks
  // and ensures slot 0 carries MoonsteelSword if empty (bridge.mbt::mc_respawn).
  action respawn: bool = all {
    s.mode == "Survival",
    commit({ ...s,
      slot0: if (s.slot0 == "Empty") "MoonsteelSword" else s.slot0,
      at_spawn: true,
      player_x: SHRINE_X,
      player_y: 20,
      player_z: SHRINE_Z,
      biome: "Moonmeadow",
      open_screen: "",
      hostiles: s.hostiles.filter(m => dist2ToShrine(m.x, m.z) > BANISH_R2),
    }, false, 0),
  }

  // ---- exploration & hostile spawns (SC2-012) ---------------------------
  action move_player(px: int, py: int, pz: int, b: str): bool = all {
    px.in(PLAYER_COORDS),
    py.in(PLAYER_YS),
    pz.in(PLAYER_COORDS),
    b.in(BIOMES),
    commit({ ...s,
      player_x: px,
      player_y: py,
      player_z: pz,
      biome: b,
      at_spawn: false,
    }, false, 0),
  }

  action toggle_screen(scr: str): bool = all {
    scr.in(SCREENS),
    commit({ ...s, open_screen: scr, at_spawn: false }, false, 0),
  }

  // Hostile mobs spawn only at night and strictly outside the 18-block Moonstone Shrine sanctuary.
  action spawn_hostile(x: int, z: int): bool = all {
    isNight(s.tod),
    s.hostiles.size() < MAX_HOSTILES,
    dist2ToShrine(x, z) >= SANCTUARY_R2,
    commit({ ...s, hostiles: s.hostiles.union(Set({ x: x, z: z })) }, false, 0),
  }

  action sunrise_burn: bool = all {
    not(isNight(s.tod)),
    s.hostiles.size() > 0,
    commit({ ...s, hostiles: Set() }, false, 0),
  }

  // ---- 10-track adaptive OST director with hysteresis (SC2-015) ---------
  action ost_tick(dt_ms: int): bool = all {
    s.ost_mode == "adaptive",
    dt_ms > 0,
    val desired = computeOstTrack(s)
    val seen = s.has_seen_night or isNight(s.tod) or s.tod >= SEEN_NIGHT_TOD
    val next_ms = s.ost_pending_ms + dt_ms
    val ready = next_ms >= ostCooldownMs(desired) or not(s.ost_has_switched)
    if (desired == s.ost_current)
      commit({ ...s, has_seen_night: seen, ost_pending: "", ost_pending_ms: 0 }, false, dt_ms)
    else if (desired != s.ost_pending)
      commit({ ...s, has_seen_night: seen, ost_pending: desired, ost_pending_ms: 0 }, false, dt_ms)
    else if (ready)
      commit({ ...s,
        has_seen_night: seen,
        ost_current: desired,
        ost_pending: "",
        ost_pending_ms: 0,
        ost_has_switched: true,
      }, false, dt_ms)
    else
      commit({ ...s, has_seen_night: seen, ost_pending_ms: next_ms }, false, dt_ms)
  }

  action ost_select_album(tr: str): bool = all {
    tr.in(OST_TRACKS),
    commit({ ...s,
      ost_mode: "album",
      ost_current: tr,
      ost_pending: "",
      ost_pending_ms: 0,
    }, true, 0),
  }

  action ost_set_adaptive: bool = all {
    s.ost_mode == "album",
    commit({ ...s, ost_mode: "adaptive" }, false, 0),
  }

  action step = {
    nondet m = MODES.oneOf()
    nondet d = TOD_DELTAS.oneOf()
    nondet px = PLAYER_COORDS.oneOf()
    nondet py = PLAYER_YS.oneOf()
    nondet pz = PLAYER_COORDS.oneOf()
    nondet b = BIOMES.oneOf()
    nondet scr = SCREENS.oneOf()
    nondet sx = SPAWN_COORDS.oneOf()
    nondet sz = SPAWN_COORDS.oneOf()
    nondet dt = DT_STEPS_MS.oneOf()
    nondet tr = OST_TRACKS.oneOf()
    any {
      new_world(m),
      advance_tod(d),
      drop_slot0,
      respawn,
      move_player(px, py, pz, b),
      toggle_screen(scr),
      spawn_hostile(sx, sz),
      sunrise_burn,
      ost_tick(dt),
      ost_select_album(tr),
      ost_set_adaptive,
    }
  }

  // ---- invariants -------------------------------------------------------
  // Daytime spawn: initial_tod < 0.5 (50 hundredths) and current tod in [0, 100).
  val inv_daytime_spawn =
    0 <= s.initial_tod and s.initial_tod < NIGHT_TOD and 0 <= s.tod and s.tod < DAY_SCALE

  // Survival starter sword: at world start and respawn in Survival, slot 0 holds MoonsteelSword.
  val inv_starter_sword =
    s.mode.in(MODES) and ((s.mode == "Survival" and s.at_spawn) implies (s.slot0 == "MoonsteelSword"))

  // Moonstone Shrine 18-block hostile exclusion: no hostile inside dist^2 < 324 of (56, 56).
  val inv_shrine_sanctuary =
    s.hostiles.size() <= MAX_HOSTILES and s.hostiles.forall(m => dist2ToShrine(m.x, m.z) >= SANCTUARY_R2)

  // 10-track OST membership and pending register well-formedness.
  val inv_ost_valid_track = all {
    s.ost_current.in(OST_TRACKS),
    s.ost_pending == "" or (s.ost_pending.in(OST_TRACKS) and s.ost_pending != s.ost_current),
    s.ost_pending_ms >= 0,
    s.last_dt_ms >= 0,
  }

  // Adaptive OST hysteresis: every non-manual track change was armed as ost_pending
  // on the previous step and met the 1200 ms (Track 9) or 3000 ms (other) cooldown
  // once the initial boot switch has occurred.
  val inv_ost_hysteresis =
    (not(s.last_switch_manual) and s.ost_current != s.prev_ost_current) implies (
      s.prev_ost_pending == s.ost_current and
      (not(s.prev_ost_had_switched) or (s.prev_ost_pending_ms + s.last_dt_ms >= ostCooldownMs(s.ost_current)))
    )

  val inv_sanctuary_ost_all =
    inv_daytime_spawn and inv_starter_sword and inv_shrine_sanctuary
      and inv_ost_valid_track and inv_ost_hysteresis

  // ---- witness ----------------------------------------------------------
  // Reached by random simulation: night has arrived, a hostile mob spawned outside
  // the 18-block shrine sanctuary, and the adaptive OST director completed a switch.
  val wit_sanctuary_and_ost_active =
    s.has_seen_night and s.hostiles.size() > 0 and s.ost_has_switched
      and s.ost_current != "ost_02_sunlit_moonmeadow"

  // ---- deterministic runs -----------------------------------------------
  run daytimeSpawnAndStarterSwordTest =
    init
      .expect(inv_sanctuary_ost_all and s.initial_tod == 25 and s.slot0 == "MoonsteelSword")
      .then(drop_slot0)
      .expect(inv_sanctuary_ost_all and s.slot0 == "Empty")
      .then(respawn)
      .expect(inv_sanctuary_ost_all and s.slot0 == "MoonsteelSword")

  run shrineSanctuaryExclusionTest =
    init
      .then(advance_tod(25)) // tod = 50 (night)
      .then(spawn_hostile(74, 56)) // dx = 18, d2 = 324 (boundary allowed)
      .then(spawn_hostile(56, 75)) // dz = 19, d2 = 361 (allowed)
      .expect(inv_sanctuary_ost_all and s.hostiles.size() == 2)
      .then(respawn) // banishes hostiles within 20 blocks (d2 <= 400)
      .expect(inv_sanctuary_ost_all and s.hostiles.size() == 0)

  run ostAdaptiveHysteresisTest =
    init
      // First adaptive switch to Track 6 (crafting) fires after arming pending
      .then(toggle_screen("crafting"))
      .then(ost_tick(600))
      .expect(inv_sanctuary_ost_all and s.ost_current == "ost_02_sunlit_moonmeadow" and s.ost_pending == "ost_06_hands_of_silverfire")
      .then(ost_tick(600))
      .expect(inv_sanctuary_ost_all and s.ost_current == "ost_06_hands_of_silverfire" and s.ost_has_switched)
      // Subsequent standard switch to Track 5 (caverns) requires full 3000 ms dwell
      .then(toggle_screen(""))
      .then(move_player(56, 10, 56, "Moonmeadow"))
      .then(ost_tick(1500)) // arm pending
      .expect(inv_sanctuary_ost_all and s.ost_current == "ost_06_hands_of_silverfire" and s.ost_pending == "ost_05_caverns_of_liquid_starlight")
      .then(ost_tick(1500)) // 1500 ms < 3000 ms: still dwelling
      .expect(inv_sanctuary_ost_all and s.ost_current == "ost_06_hands_of_silverfire" and s.ost_pending_ms == 1500)
      .then(ost_tick(1500)) // 3000 ms >= 3000 ms: switches cleanly
      .expect(inv_sanctuary_ost_all and s.ost_current == "ost_05_caverns_of_liquid_starlight")
      // Urgent switch to Track 9 (night + nearby hostile) requires only 1200 ms dwell
      .then(move_player(74, 20, 56, "Starlight Canyon"))
      .then(advance_tod(35)) // tod = 60 (night)
      .then(spawn_hostile(74, 56))
      .then(ost_tick(600)) // arm Track 9
      .then(ost_tick(1200)) // 1200 ms >= 1200 ms: urgent switch fires
      .expect(inv_sanctuary_ost_all and s.ost_current == "ost_09_ripples_at_the_edge_of_sleep")
      // Manual album select reaches Track 1 (Awakening in the Dream)
      .then(ost_select_album("ost_01_awakening_in_the_dream"))
      .expect(inv_sanctuary_ost_all and s.ost_current == "ost_01_awakening_in_the_dream")
}
