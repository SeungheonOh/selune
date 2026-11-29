///|
fn approx_eq(a : Double, b : Double, eps~ : Double = 1.0e-6) -> Bool {
  (a - b).abs() <= eps
}

///|
test "bus constants, LUFS trim clamping [0.18, 1.5], OST trim clamping [0.35, 1.15], and dB floor" {
  let base = bus_base_gains()
  assert_eq(base.music, 1.45)
  assert_eq(base.ambience, 1.35)
  assert_eq(base.sfx, 1.65)
  assert_eq(bus_base_gain(Music), 1.45)
  assert_eq(bus_base_gain(Ambience), 1.35)
  assert_eq(bus_base_gain(Sfx), 1.65)

  let refs = bus_ref_lufs_table()
  assert_eq(refs.music, -22.0)
  assert_eq(refs.ambience, -24.0)
  assert_eq(refs.sfx, -16.0)

  assert_eq(cue_bus_from_meta("music", "music"), Music)
  assert_eq(cue_bus_from_meta("other", "music"), Music)
  assert_eq(cue_bus_from_meta("ambience", "sfx"), Ambience)
  assert_eq(cue_bus_from_meta("footstep", "sfx"), Sfx)
  assert_eq(AudioBus::from_name("music"), Music)
  assert_eq(AudioBus::from_name("ambience"), Ambience)
  assert_eq(AudioBus::from_name("unknown"), Sfx)

  // Exact bus reference LUFS yields unity trim 1.0
  assert_true(approx_eq(lufs_to_trim_gain(-22.0, Music), 1.0))
  assert_true(approx_eq(lufs_to_trim_gain(-24.0, Ambience), 1.0))
  assert_true(approx_eq(lufs_to_trim_gain(-16.0, Sfx), 1.0))

  // Intermediate values: -20 LUFS on SFX (-4 dB -> 10^(-0.2) ~ 0.630957), -14 LUFS (+2 dB -> 10^0.1 ~ 1.258925)
  assert_true(approx_eq(lufs_to_trim_gain(-20.0, Sfx), 0.630957344, eps=1.0e-5))
  assert_true(approx_eq(lufs_to_trim_gain(-14.0, Sfx), 1.258925411, eps=1.0e-5))

  // Lower clamp at 0.18 and upper clamp at 1.5
  assert_eq(lufs_to_trim_gain(-60.0, Sfx), 0.18)
  assert_eq(lufs_to_trim_gain(-40.0, Music), 0.18)
  assert_eq(lufs_to_trim_gain(0.0, Sfx), 1.5)
  assert_eq(lufs_to_trim_gain(-5.0, Ambience), 1.5)

  // Non-finite LUFS falls back to bus reference (1.0); non-finite clamp01 falls back to 1.0
  let nan = 0.0 / 0.0
  let pos_inf = 1.0 / 0.0
  assert_true(approx_eq(lufs_to_trim_gain(nan, Sfx), 1.0))
  assert_true(approx_eq(lufs_to_trim_gain(pos_inf, Music), 1.0))
  assert_eq(clamp01(-0.5), 0.0)
  assert_eq(clamp01(1.8), 1.0)
  assert_eq(clamp01(0.42), 0.42)
  assert_eq(clamp01(nan), 1.0)
  assert_eq(clamp01(pos_inf), 1.0)

  // OST LUFS trim calibration: -18.5 LUFS -> 10^(-2.5/20) * 0.92 ~ 0.6899, clamped [0.35, 1.15]
  assert_true(approx_eq(ost_lufs_to_trim_gain(-18.5), 0.6899028, eps=1.0e-4))
  assert_eq(ost_lufs_to_trim_gain(-5.0), 0.35)
  assert_eq(ost_lufs_to_trim_gain(-40.0), 1.15)
  assert_true(
    approx_eq(ost_lufs_to_trim_gain(nan), ost_lufs_to_trim_gain(-18.5)),
  )

  // RMS -> dBFS conversion & audibility floor
  assert_eq(rms_to_db(0.0), -120.0)
  assert_eq(rms_to_db(1.0e-7), -120.0)
  assert_true(approx_eq(rms_to_db(0.1), -20.0, eps=1.0e-5))
  assert_true(approx_eq(rms_to_db(1.0), 0.0, eps=1.0e-5))
  assert_false(is_rms_audible(0.0005))
  assert_true(is_rms_audible(0.002))
}

///|
test "seeded 23-cue manifest, manifest override, spatial panner, and listener pose math" {
  let k = AudioMixerKernel::new()
  assert_eq(k.cue_count(), 23)
  assert_true(approx_eq(k.cue_trim_gain("music_day_meadow"), 1.0))
  assert_true(approx_eq(k.cue_trim_gain("amb_wind_meadow"), 1.0))
  assert_true(approx_eq(k.cue_trim_gain("place_block"), 1.0))
  assert_true(approx_eq(k.cue_trim_gain("ui_click"), 0.7943282, eps=1.0e-5))

  // Manifest override updates trim gain and bus routing
  let overridden = k.register_cue(
    "ui_click", "ui_click_v2.mp3", "ui", "sfx", false, false, -16.0,
  )
  assert_true(approx_eq(overridden.trim_gain, 1.0))
  assert_true(approx_eq(k.cue_trim_gain("ui_click"), 1.0))

  // Spatial cue gets HRTF panner config only when pos is supplied
  let sp = k
    .plan_cue("mine_crystal", pos=Some({ x: 10.0, y: 12.0, z: 14.0, }))
    .unwrap()
  assert_true(sp.spatial)
  assert_eq(sp.bus, Sfx)
  let pan = sp.panner.unwrap()
  assert_eq(pan.x, 10.0)
  assert_eq(pan.ref_distance, 4.5)
  assert_eq(pan.max_distance, 48.0)
  assert_eq(pan.rolloff_factor, 0.85)
  assert_eq(sp.fallback_tone.start_hz, 1200.0)
  assert_eq(sp.fallback_tone.waveform, "triangle")

  // Non-spatial cue ignores pos for panner attachment
  let non_sp = k
    .plan_cue("ui_click", pos=Some({ x: 1.0, y: 2.0, z: 3.0, }))
    .unwrap()
  assert_false(non_sp.spatial)
  assert_eq(non_sp.panner, None)
  assert_eq(non_sp.fallback_tone.waveform, "sine")

  // Shrine panner & distance math
  let sh = shrine_panner_config()
  assert_eq(sh.x, 56.5)
  assert_eq(sh.y, 20.0)
  assert_eq(sh.z, 56.5)
  assert_eq(sh.ref_distance, 3.5)
  assert_eq(sh.max_distance, 28.0)
  assert_true(approx_eq(distance_to_shrine(shrine_pos()), 0.0))
  assert_true(
    approx_eq(distance_to_shrine({ x: 59.5, y: 24.0, z: 56.5, }), 5.0),
  )

  // Listener pose forward vector at yaw=0, pitch=0 points along +Z
  let pose0 = compute_listener_pose(10.0, 21.6, 30.0, 0.0, 0.0)
  assert_true(approx_eq(pose0.forward_x, 0.0))
  assert_true(approx_eq(pose0.forward_y, 0.0))
  assert_true(approx_eq(pose0.forward_z, 1.0))
  assert_eq(pose0.up_y, 1.0)
}

///|
test "underwater filter transitions between 22000 Hz air and 800 Hz submerged" {
  let k = AudioMixerKernel::new()
  let init = k.current_filter_target()
  assert_false(init.eye_underwater)
  assert_eq(init.cutoff_hz, AIR_CUTOFF_HZ)
  assert_eq(init.cutoff_hz, 22000.0)
  assert_eq(init.q, 0.75)
  assert_eq(init.tau_sec, 0.08)

  // Calling with same state reports changed = false
  let noop = k.set_underwater(false)
  assert_false(noop.changed)
  assert_eq(noop.cutoff_hz, 22000.0)

  // Submerging drops cutoff to 800 Hz with changed = true
  let sub = k.set_underwater(true)
  assert_true(sub.changed)
  assert_true(sub.eye_underwater)
  assert_eq(sub.cutoff_hz, UNDERWATER_CUTOFF_HZ)
  assert_eq(sub.cutoff_hz, 800.0)
  assert_eq(sub.tau_sec, 0.08)

  // Staying submerged does not re-trigger ramp
  let sub_again = k.set_underwater(true)
  assert_false(sub_again.changed)
  assert_eq(sub_again.cutoff_hz, 800.0)

  // Surfacing via update_ambient restores 22000 Hz
  let frame = k.update_ambient(
    { ..AmbienceInput::default(), eye_in_water: false, },
    OstAdaptiveContext::default(),
    10.0,
    10000.0,
  )
  assert_true(frame.filter.changed)
  assert_false(frame.filter.eye_underwater)
  assert_eq(frame.filter.cutoff_hz, 22000.0)
}

///|
test "footstep stride accumulation, accumulator cap, airborne reset, pitch jitter, and material block mapping" {
  // Exhaustive material mapping check
  assert_eq(footstep_cue_for_block(1, true), "step_water")
  assert_eq(footstep_cue_for_block(3, true), "step_water")
  for b in [4, 23, 26, 27] {
    assert_eq(footstep_cue_for_block(b, false), "step_sand")
  }
  for b in [3, 8, 12, 13, 15, 16, 17, 19] {
    assert_eq(footstep_cue_for_block(b, false), "step_stone")
  }
  for b in [1, 2, 6, 7, 14, 18, 24, 31] {
    assert_eq(footstep_cue_for_block(b, false), "step_grass")
  }

  // Pitch jitter bounds [0.92, 1.08]
  assert_true(approx_eq(footstep_pitch_rate(0.0), 0.92))
  assert_true(approx_eq(footstep_pitch_rate(0.5), 1.0))
  assert_true(approx_eq(footstep_pitch_rate(1.0), 1.08))
  assert_true(approx_eq(footstep_pitch_rate(-5.0), 0.92))
  assert_true(approx_eq(footstep_pitch_rate(9.0), 1.08))

  // Stride accumulation at 0.45 blocks
  let k = AudioMixerKernel::new()
  assert_eq(k.update_footsteps(0.20, ground_block_id=3), None)
  assert_true(approx_eq(k.walk_accum, 0.20))
  assert_eq(k.update_footsteps(0.24, ground_block_id=3), None)
  assert_true(approx_eq(k.walk_accum, 0.44))

  // Crossing 0.45 emits step_stone with gain = trim(-20 LUFS) * 0.62 and remainder 0.09
  let cmd = k
    .update_footsteps(0.10, ground_block_id=3, unit_jitter=Some(0.25))
    .unwrap()
  assert_eq(cmd.cue_id, "step_stone")
  assert_eq(cmd.bus, Sfx)
  assert_true(approx_eq(cmd.playback_rate, 0.96))
  assert_true(approx_eq(cmd.gain, k.cue_trim_gain("step_stone") * 0.62))
  assert_true(approx_eq(k.walk_accum, 0.09))

  // Huge teleport step caps remainder at FOOTSTEP_STRIDE_BLOCKS * 0.5 = 0.225
  let big = k
    .update_footsteps(5.0, ground_block_id=27, unit_jitter=Some(1.0))
    .unwrap()
  assert_eq(big.cue_id, "step_sand")
  assert_true(approx_eq(big.playback_rate, 1.08))
  assert_true(approx_eq(k.walk_accum, 0.225))

  // Flying or airborne resets walk_accum to 0
  assert_eq(k.update_footsteps(0.4, on_ground=false, in_water=false), None)
  assert_eq(k.walk_accum, 0.0)
  let _ = k.update_footsteps(0.3, on_ground=true)
  assert_eq(k.update_footsteps(0.3, flying=true), None)
  assert_eq(k.walk_accum, 0.0)

  // Swimming while not on ground still steps with step_water
  let swim = k.update_footsteps(0.5, in_water=true, on_ground=false).unwrap()
  assert_eq(swim.cue_id, "step_water")
  assert_true(swim.playback_rate >= 0.92 && swim.playback_rate <= 1.08)

  // Rate-limited play_step cadences: 250ms sprint, 330ms walk, 390ms water
  assert_eq(step_interval_ms(false, true), 250.0)
  assert_eq(step_interval_ms(false, false), 330.0)
  assert_eq(step_interval_ms(true, true), 390.0)
  assert_eq(k.play_step(100.0, sprinting=false), None)
  assert_true(k.play_step(400.0, sprinting=false) is Some(_))
  assert_eq(k.play_step(640.0, sprinting=true), None) // 240ms < 250ms
  assert_true(k.play_step(650.0, sprinting=true) is Some(_)) // 250ms >= 250ms
  assert_eq(k.play_step(1030.0, in_water=true), None) // 380ms < 390ms
  assert_true(k.play_step(1040.0, in_water=true) is Some(_)) // 390ms >= 390ms
}

///|
test "break, place, land, splash, UI, shrine chime, and frame event cue routing" {
  // Break cues
  for b in [9, 10, 11, 21] {
    assert_eq(break_cue_for_block(b), "mine_crystal")
  }
  for b in [6, 14, 18, 20, 22, 24] {
    assert_eq(break_cue_for_block(b), "mine_wood")
  }
  for b in [1, 2, 3, 4, 8, 12, 13, 15, 19] {
    assert_eq(break_cue_for_block(b), "mine_stone")
  }

  // Place cues
  assert_eq(place_cue_for_block(10), "shrine_chime")
  assert_eq(place_cue_for_block(11), "shrine_chime")
  assert_eq(place_cue_for_block(3), "place_block")
  assert_eq(place_cue_for_block(14), "place_block")

  let k = AudioMixerKernel::new()
  let brk = k.plan_break(11, pos=Some({ x: 5.0, y: 6.0, z: 7.0, })).unwrap()
  assert_eq(brk.cue_id, "mine_crystal")
  assert_true(brk.spatial)

  let plc = k.plan_place(10, pos=Some({ x: 5.0, y: 6.0, z: 7.0, })).unwrap()
  assert_eq(plc.cue_id, "shrine_chime")
  assert_true(plc.spatial)

  // Splash only plays on water entry
  assert_eq(k.plan_splash(entering=false), None)
  assert_eq(k.plan_splash(entering=true).unwrap().cue_id, "splash_water")

  // Landing speed threshold (> 7.5 hurt_impact vs <= 7.5 step_stone at 0.85 pitch)
  let soft_land = k.plan_land(impact_speed=4.5).unwrap()
  assert_eq(soft_land.cue_id, "step_stone")
  assert_eq(soft_land.playback_rate, 0.85)
  assert_true(approx_eq(soft_land.gain, k.cue_trim_gain("step_stone") * 0.5))

  let hard_land = k.plan_land(impact_speed=14.0).unwrap()
  assert_eq(hard_land.cue_id, "hurt_impact")
  assert_eq(hard_land.playback_rate, 1.0)
  assert_true(approx_eq(hard_land.gain, k.cue_trim_gain("hurt_impact")))

  // UI click & slot boost by 1.45
  let ui = k.plan_ui_click().unwrap()
  assert_eq(ui.cue_id, "ui_click")
  assert_true(approx_eq(ui.gain, k.cue_trim_gain("ui_click") * 1.45))

  // Shrine chime defaults to SHRINE_POS
  let chime = k.plan_shrine_chime().unwrap()
  assert_true(chime.spatial)
  assert_eq(chime.panner.unwrap().x, 56.5)

  // Frame event applies pitch jitter only to step_* cues
  let ev_step = k
    .plan_frame_event("step_grass", unit_jitter=Some(0.75))
    .unwrap()
  assert_true(approx_eq(ev_step.playback_rate, 1.04))
  let ev_craft = k
    .plan_frame_event("craft_anvil", unit_jitter=Some(0.75))
    .unwrap()
  assert_eq(ev_craft.playback_rate, 1.0)
}

///|
test "mute/unmute, volume scaling, 4s dusk/dawn crossfade, and pause/resume/self-heal recovery" {
  let k = AudioMixerKernel::new()
  k.mark_music_started(true)

  // Default bus gains: master=1.0, music=1.45*0.75, ambience=1.35*0.80, sfx=1.65*0.90
  let g0 = k.bus_gain_targets()
  assert_true(approx_eq(g0.master, 1.0))
  assert_true(approx_eq(g0.music, 1.45 * 0.75))
  assert_true(approx_eq(g0.ambience, 1.35 * 0.80))
  assert_true(approx_eq(g0.sfx, 1.65 * 0.90))

  // Adjust user volume & mute -> master becomes 0, cues return None, ambience zeroes
  let _ = k.set_volumes(master=Some(0.65), sfx=Some(1.5))
  assert_eq(k.volumes.sfx, 1.0)
  let muted_g = k.toggle_mute()
  assert_true(k.muted)
  assert_eq(muted_g.master, 0.0)
  assert_eq(k.plan_ui_click(), None)
  let muted_amb = compute_ambience_targets(AmbienceInput::default(), k.muted)
  assert_eq(muted_amb.wind_gain, 0.0)
  assert_eq(muted_amb.shrine_gain, 0.0)

  // Unmute recovers exact saved master=0.65 and re-enables cues & ambience
  let unmuted_g = k.toggle_mute()
  assert_false(k.muted)
  assert_true(approx_eq(unmuted_g.master, 0.65))
  assert_true(k.plan_ui_click() is Some(_))

  // Start playing at daytime (tod=0.25)
  let (start_cmd, _) = k.start_playing(0.25, 10.0)
  assert_eq(start_cmd.active_bed, Day)
  assert_true(approx_eq(start_cmd.day_target, 1.0))
  assert_eq(start_cmd.night_target, 0.0)

  // Dusk transition (tod=0.55 at t=20s) starts exact 4.0s linear crossfade to Night
  let dusk = k.update_music(0.55, true, 20.0)
  assert_true(dusk.crossfade_started)
  assert_eq(dusk.active_bed, Night)
  assert_eq(dusk.ramp, LinearRamp(4.0))
  assert_eq(dusk.day_target, 0.0)
  assert_true(approx_eq(dusk.night_target, 1.0))
  assert_eq(dusk.crossfading_until, 24.0)

  // sync_music_gains must NOT interrupt in-flight 4s crossfade at t=22s
  let mid_sync = k.sync_music_gains(22.0)
  assert_false(mid_sync.changed)
  assert_eq(mid_sync.ramp, Hold)

  // Pause at t=22.5s cancels crossfade and fades both beds to 0.0 with tau=0.25
  let _ = k.update_footsteps(0.30)
  let (pause_cmd, _, pause_amb) = k.pause(22.5)
  assert_false(pause_cmd.music_active)
  assert_eq(pause_cmd.day_target, 0.0)
  assert_eq(pause_cmd.night_target, 0.0)
  assert_eq(pause_cmd.ramp, ExponentialTarget(0.25))
  assert_eq(k.music_crossfading_until, 0.0)
  assert_eq(k.walk_accum, 0.0)
  assert_eq(pause_amb.wind_gain, 0.0)

  // Resume at t=30s immediately restores Night bed with fade_sec=0.6 -> tau=0.21
  let (resume_cmd, _, resume_amb) = k.resume_playback(0.72, 30.0, ambience_input={
    ..AmbienceInput::default(),
    is_night: true,
    dist_to_shrine: 12.0,
  })
  assert_true(resume_cmd.music_active)
  assert_eq(resume_cmd.active_bed, Night)
  assert_eq(resume_cmd.day_target, 0.0)
  assert_true(approx_eq(resume_cmd.night_target, 1.0))
  assert_eq(resume_cmd.ramp, ExponentialTarget(0.21))
  assert_true(approx_eq(resume_amb.wind_raw, 0.55))
  assert_true(approx_eq(resume_amb.shrine_raw, 0.5))

  // Self-heal when active bed gain unexpectedly sagged below 0.5 * trim after crossfade
  let heal = k.update_music(
    0.75,
    true,
    35.0,
    current_day_gain=0.0,
    current_night_gain=0.1,
  )
  assert_true(heal.changed)
  assert_true(approx_eq(heal.night_target, 1.0))
  assert_eq(heal.ramp, ExponentialTarget(0.45 * 0.35))

  // Dawn crossfade back to Day at t=40s via plan_toggle_time
  let (dawn_cmd, toggle_chime) = k.plan_toggle_time(false, 40.0)
  assert_true(dawn_cmd.crossfade_started)
  assert_eq(dawn_cmd.active_bed, Day)
  assert_eq(dawn_cmd.ramp, LinearRamp(4.0))
  assert_eq(dawn_cmd.crossfading_until, 44.0)
  let tc = toggle_chime.unwrap()
  assert_eq(tc.cue_id, "shrine_chime")
  assert_true(approx_eq(tc.gain, k.cue_trim_gain("shrine_chime") * 0.65))
}

///|
test "ambience wind, cave, deep-pit, shrine proximity, and procedural fallback curves" {
  // Surface sunlit meadow far from shrine
  let day_far = compute_ambience_targets(
    {
      dist_to_shrine: 30.0,
      is_night: false,
      eye_in_water: false,
      player_y: 28.0,
      sky_light: 15,
      active: true,
    },
    false,
  )
  assert_false(day_far.in_cave)
  assert_eq(day_far.wind_raw, 0.85)
  assert_eq(day_far.cave_raw, 0.0)
  assert_eq(day_far.shrine_proximity, 0.0)
  assert_eq(day_far.shrine_raw, 0.0)
  assert_eq(day_far.proc_wind_gain, 0.024)
  assert_eq(day_far.proc_shrine_gain, 0.0)

  // Surface night right at shrine (dist = 0 -> prox = 1.0 -> shrine = 1.0, proc_shrine = 0.022)
  let night_shrine = compute_ambience_targets(
    {
      dist_to_shrine: 0.0,
      is_night: true,
      eye_in_water: false,
      player_y: 20.0,
      sky_light: 15,
      active: true,
    },
    false,
    shrine_trim=0.8,
  )
  assert_eq(night_shrine.wind_raw, 0.55)
  assert_eq(night_shrine.shrine_proximity, 1.0)
  assert_eq(night_shrine.shrine_raw, 1.0)
  assert_true(approx_eq(night_shrine.shrine_gain, 0.8))
  assert_true(approx_eq(night_shrine.proc_shrine_gain, 0.022))

  // Day halfway to shrine (dist = 12 -> prox = 0.5 -> shrine = 0.36, proc = 0.25 * 0.012 = 0.003)
  let day_mid = compute_ambience_targets(
    {
      dist_to_shrine: 12.0,
      is_night: false,
      eye_in_water: false,
      player_y: 20.0,
      sky_light: 15,
      active: true,
    },
    false,
  )
  assert_true(approx_eq(day_mid.shrine_proximity, 0.5))
  assert_true(approx_eq(day_mid.shrine_raw, 0.36))
  assert_true(approx_eq(day_mid.proc_shrine_gain, 0.003))

  // Underwater suppresses wind to 0.22 and raises procedural underwater rumble to 0.04
  let submerged = compute_ambience_targets(
    {
      dist_to_shrine: 30.0,
      is_night: false,
      eye_in_water: true,
      player_y: 18.0,
      sky_light: 12,
      active: true,
    },
    false,
  )
  assert_eq(submerged.wind_raw, 0.22)
  assert_eq(submerged.cave_raw, 0.0)
  assert_eq(submerged.proc_wind_gain, 0.04)

  // Deep cave (player_y < 24 && sky_light < 6): wind = 0.08, cave = 0.90
  let cave = compute_ambience_targets(
    {
      dist_to_shrine: 30.0,
      is_night: false,
      eye_in_water: false,
      player_y: 12.0,
      sky_light: 3,
      active: true,
    },
    false,
    cave_trim=1.2,
  )
  assert_true(cave.in_cave)
  assert_eq(cave.wind_raw, 0.08)
  assert_eq(cave.cave_raw, 0.90)
  assert_true(approx_eq(cave.cave_gain, 1.08))

  // Deep sunlit canyon/pit (player_y < 16 but sky_light >= 6): cave = 0.35, not full cave
  let deep_pit = compute_ambience_targets(
    {
      dist_to_shrine: 30.0,
      is_night: false,
      eye_in_water: false,
      player_y: 14.0,
      sky_light: 10,
      active: true,
    },
    false,
  )
  assert_false(deep_pit.in_cave)
  assert_eq(deep_pit.cave_raw, 0.35)
  assert_eq(deep_pit.wind_raw, 0.85)
}

///|
test "OST adaptive priority rules, 3.0s normal / 1.2s urgent hysteresis, and flicker reset" {
  let ost = OstPlaylistState::new()
  ost.mark_all_tracks_rendered()
  assert_eq(ost.tracks.length(), 10)
  assert_eq(ost.current_track_id, "ost_02_sunlit_moonmeadow")
  assert_true(ost.using_album_audio())

  // Priority verification via select_adaptive_track
  assert_eq(
    ost.select_adaptive_track({
      ..OstAdaptiveContext::default(),
      open_screen: "crafting",
    }).track_id,
    "ost_06_hands_of_silverfire",
  )
  assert_eq(
    ost.select_adaptive_track({
      ..OstAdaptiveContext::default(),
      open_screen: "furnace",
    }).track_id,
    "ost_06_hands_of_silverfire",
  )
  assert_eq(
    ost.select_adaptive_track({
      ..OstAdaptiveContext::default(),
      player_y: 15.0,
      sky_light: 2,
    }).track_id,
    "ost_05_caverns_of_liquid_starlight",
  )
  let urgent_sel = ost.select_adaptive_track({
    ..OstAdaptiveContext::default(),
    is_night: true,
    tod: Some(0.75),
    nearby_hostile: true,
  })
  assert_eq(urgent_sel.track_id, "ost_09_ripples_at_the_edge_of_sleep")
  assert_true(urgent_sel.urgent)
  assert_eq(urgent_sel.crossfade_sec, 2.4)
  assert_true(ost.has_seen_night)

  assert_eq(
    ost.select_adaptive_track({
      ..OstAdaptiveContext::default(),
      tod: Some(0.50),
    }).track_id,
    "ost_07_turning_of_the_eight_moons",
  )
  assert_eq(
    ost.select_adaptive_track({
      ..OstAdaptiveContext::default(),
      tod: Some(0.70),
      is_night: true,
    }).track_id,
    "ost_08_astral_midnight",
  )
  assert_eq(
    ost.select_adaptive_track({
      ..OstAdaptiveContext::default(),
      tod: Some(0.06),
    }).track_id,
    "ost_10_silver_dawn",
  )
  assert_eq(
    ost.select_adaptive_track({
      ..OstAdaptiveContext::default(),
      biome: "Starlight Canyon",
    }).track_id,
    "ost_04_starlight_canyon",
  )
  assert_eq(
    ost.select_adaptive_track({
      ..OstAdaptiveContext::default(),
      biome: "Silverpine Highlands",
    }).track_id,
    "ost_03_silverpine_highlands",
  )

  // Initial bootstrap snap (first switch after startup requires 2 consecutive frames)
  let highlands = {
    ..OstAdaptiveContext::default(),
    biome: "Silverpine Highlands",
  }
  let _ = ost.update(highlands, 1000.0)
  assert_eq(ost.current_track_id, "ost_02_sunlit_moonmeadow")
  assert_eq(ost.switch_pending_id, Some("ost_03_silverpine_highlands"))
  let snap_act = ost.update(highlands, 1100.0)
  assert_eq(ost.current_track_id, "ost_03_silverpine_highlands")
  assert_true(ost.has_switched)
  ost.mark_track_started("ost_03_silverpine_highlands")
  match snap_act {
    PlayOstTrack(track_id~, crossfade_sec~, ..) => {
      assert_eq(track_id, "ost_03_silverpine_highlands")
      assert_eq(crossfade_sec, 4.0)
    }
    _ => assert_true(false)
  }

  // Subsequent normal switch requires full 3000 ms hysteresis
  let canyon = { ..OstAdaptiveContext::default(), biome: "Starlight Canyon", }
  assert_eq(ost.update(canyon, 2000.0), NoChange)
  assert_eq(ost.current_track_id, "ost_03_silverpine_highlands")
  assert_eq(ost.update(canyon, 4999.0), NoChange) // 2999ms < 3000ms
  assert_eq(ost.current_track_id, "ost_03_silverpine_highlands")

  // Flicker back to Highlands clears pending timer
  assert_eq(ost.update(highlands, 5000.0), NoChange)
  assert_eq(ost.switch_pending_id, None)

  // Re-entering Canyon starts a fresh 3000ms window (6000 -> 9000)
  assert_eq(ost.update(canyon, 6000.0), NoChange)
  assert_eq(ost.update(canyon, 8999.0), NoChange)
  let canyon_act = ost.update(canyon, 9000.0)
  assert_eq(ost.current_track_id, "ost_04_starlight_canyon")
  ost.mark_track_started("ost_04_starlight_canyon")
  match canyon_act {
    PlayOstTrack(track_id~, crossfade_sec~, ..) => {
      assert_eq(track_id, "ost_04_starlight_canyon")
      assert_eq(crossfade_sec, 4.0)
    }
    _ => assert_true(false)
  }

  // Urgent threat track requires only 1200 ms hysteresis
  let threat = {
    ..OstAdaptiveContext::default(),
    is_night: true,
    tod: Some(0.75),
    near_world_edge: true,
  }
  assert_eq(ost.update(threat, 10000.0), NoChange)
  assert_eq(ost.update(threat, 11199.0), NoChange) // 1199ms < 1200ms
  assert_eq(ost.current_track_id, "ost_04_starlight_canyon")
  let threat_act = ost.update(threat, 11200.0) // 1200ms >= 1200ms
  assert_eq(ost.current_track_id, "ost_09_ripples_at_the_edge_of_sleep")
  match threat_act {
    PlayOstTrack(track_id~, crossfade_sec~, ..) => {
      assert_eq(track_id, "ost_09_ripples_at_the_edge_of_sleep")
      assert_eq(crossfade_sec, 2.4)
    }
    _ => assert_true(false)
  }
}

///|
test "OST album mode track cycling, wrap-around, unlooped handoff, preview fallback, and zero-silence bridge" {
  let ost = OstPlaylistState::new()

  // Unrendered album falls back cleanly to day/night legacy beds on manual select
  let (t5, act5) = ost.select_track_by_index(4, preview=true)
  assert_eq(t5.unwrap().id, "ost_05_caverns_of_liquid_starlight")
  assert_eq(ost.mode, Album)
  assert_true(ost.preview_active)
  assert_eq(act5, FallbackToLegacyBed(bed=Night, fade_sec=0.8))

  // Wrap-around cycling forward (index 9 -> 0) and backward (0 -> 9)
  let (t10, _) = ost.select_track_by_index(99, preview=false) // clamps to 9 (Track 10)
  assert_eq(t10.unwrap().track_number, 10)
  assert_false(t10.unwrap().looping)

  let (wrapped_fwd, _) = ost.step_track(delta=1)
  assert_eq(wrapped_fwd.unwrap().track_number, 1)
  assert_eq(wrapped_fwd.unwrap().id, "ost_01_awakening_in_the_dream")
  assert_false(wrapped_fwd.unwrap().looping)

  let (wrapped_back, _) = ost.step_track(delta=-1)
  assert_eq(wrapped_back.unwrap().track_number, 10)

  // Mark all rendered: album on_track_ended auto-advances Track 10 -> Track 1
  ost.mark_all_tracks_rendered()
  let next_act = ost.on_track_ended(true)
  assert_eq(ost.current_track_id, "ost_01_awakening_in_the_dream")
  match next_act {
    PlayOstTrack(track_id~, looping~, ..) => {
      assert_eq(track_id, "ost_01_awakening_in_the_dream")
      assert_false(looping)
    }
    _ => assert_true(false)
  }

  // Adaptive mode: unlooped Track 1 ending hands off cleanly to Track 2 with 4.0s crossfade
  assert_eq(ost.set_mode(Adaptive), Adaptive)
  assert_false(ost.preview_active)
  let handoff = ost.on_track_ended(true)
  assert_eq(ost.current_track_id, "ost_02_sunlit_moonmeadow")
  match handoff {
    PlayOstTrack(track_id~, crossfade_sec~, looping~, ..) => {
      assert_eq(track_id, "ost_02_sunlit_moonmeadow")
      assert_eq(crossfade_sec, 4.0)
      assert_true(looping)
    }
    _ => assert_true(false)
  }

  // Zero-silence bridge inside AudioMixerKernel::update_ambient while OST buffer has not started
  let k = AudioMixerKernel::new()
  k.mark_music_started(true)
  k.ost.mark_all_tracks_rendered()
  let frame1 = k.update_ambient(
    AmbienceInput::default(),
    OstAdaptiveContext::default(),
    5.0,
    5000.0,
  )
  // OST requests playback AND legacy bed bridges until mark_track_started is called
  assert_true(frame1.music.changed)
  assert_eq(frame1.music.active_bed, Day)
  match frame1.ost_action {
    PlayOstTrack(track_id~, ..) =>
      assert_eq(track_id, "ost_02_sunlit_moonmeadow")
    _ => assert_true(false)
  }

  // Once WebAudio driver reports OST started, legacy bed holds and OST stays steady
  k.ost.mark_track_started("ost_02_sunlit_moonmeadow")
  let frame2 = k.update_ambient(
    AmbienceInput::default(),
    OstAdaptiveContext::default(),
    6.0,
    6000.0,
  )
  assert_eq(frame2.ost_action, NoChange)
  assert_false(frame2.music.changed)

  // Pausing while OST is active emits FadeOutOst and fades legacy beds
  let frame_paused = k.update_ambient(
    { ..AmbienceInput::default(), active: false, },
    { ..OstAdaptiveContext::default(), active: false, },
    7.0,
    7000.0,
  )
  assert_eq(
    frame_paused.ost_action,
    FadeOutOst(tau_sec=0.25, fade_legacy_sec=0.6),
  )
  assert_eq(frame_paused.music.day_target, 0.0)
  assert_eq(frame_paused.ambience.wind_gain, 0.0)

  // Snapshot info matches album metadata
  let snap = k.ost.info()
  assert_eq(snap.title, "The Silk of Seven Stars")
  assert_eq(snap.track_count, 10)
  assert_eq(snap.rendered_count, 10)
  assert_eq(snap.current_track_number, 2)
}

///|
test "OST MoonBit track override, dawn proximity gating, and unrendered pause preview fallback" {
  let ost = OstPlaylistState::new()
  // Before seeing night and far from shrine (30 >= 22), tod=0.05 stays on Moonmeadow
  let early_far = ost.select_adaptive_track({
    ..OstAdaptiveContext::default(),
    tod: Some(0.05),
    dist_to_shrine: 30.0,
  })
  assert_eq(early_far.track_id, "ost_02_sunlit_moonmeadow")

  // Near shrine (15 < 22) at tod=0.05 triggers Silver Dawn even before seeing night
  let early_near = ost.select_adaptive_track({
    ..OstAdaptiveContext::default(),
    tod: Some(0.05),
    dist_to_shrine: 15.0,
  })
  assert_eq(early_near.track_id, "ost_10_silver_dawn")

  // tod=None with is_night=true falls back to Astral Midnight (4.5s crossfade)
  let night_no_tod = ost.select_adaptive_track({
    ..OstAdaptiveContext::default(),
    tod: None,
    is_night: true,
  })
  assert_eq(night_no_tod.track_id, "ost_08_astral_midnight")
  assert_eq(night_no_tod.crossfade_sec, 4.5)

  // MoonBit track override uses 1.2s hysteresis for urgent track 9 and 3.0s for normal tracks
  ost.mark_all_tracks_rendered()
  ost.has_switched = true
  ost.mark_track_started("ost_02_sunlit_moonmeadow")
  let mbt_urgent = {
    ..OstAdaptiveContext::default(),
    moonbit_ost_track: Some("ost_09_ripples_at_the_edge_of_sleep"),
  }
  assert_eq(ost.update(mbt_urgent, 1000.0), NoChange)
  assert_eq(ost.update(mbt_urgent, 2199.0), NoChange)
  let urgent_commit = ost.update(mbt_urgent, 2200.0)
  assert_eq(ost.current_track_id, "ost_09_ripples_at_the_edge_of_sleep")
  match urgent_commit {
    PlayOstTrack(track_id~, crossfade_sec~, ..) => {
      assert_eq(track_id, "ost_09_ripples_at_the_edge_of_sleep")
      assert_eq(crossfade_sec, 2.4)
    }
    _ => assert_true(false)
  }

  // Unknown MoonBit track ID falls back to adaptive selection
  ost.mark_track_started("ost_09_ripples_at_the_edge_of_sleep")
  let unknown_override = {
    ..OstAdaptiveContext::default(),
    biome: "Starlight Canyon",
    moonbit_ost_track: Some("ost_99_nonexistent"),
  }
  let _ = ost.update(unknown_override, 5000.0)
  assert_eq(ost.switch_pending_id, Some("ost_04_starlight_canyon"))

  // Unrendered album preview on pause screen drives legacy Night fallback bed
  let k = AudioMixerKernel::new()
  k.mark_music_started(true)
  let (sel, act) = k.ost.select_track_by_id(
    "ost_08_astral_midnight",
    preview=true,
  )
  assert_eq(sel.unwrap().track_number, 8)
  assert_eq(act, FallbackToLegacyBed(bed=Night, fade_sec=0.8))
  let frame = k.update_ambient(
    { ..AmbienceInput::default(), active: false, },
    { ..OstAdaptiveContext::default(), active: false, },
    12.0,
    12000.0,
  )
  assert_eq(frame.ost_action, FallbackToLegacyBed(bed=Night, fade_sec=0.8))
  assert_eq(frame.music.active_bed, Night)
  assert_true(frame.music.music_active)
  assert_true(approx_eq(frame.music.night_target, 1.0))
  assert_eq(frame.ambience.wind_gain, 0.0)
}

///|
test "remaining convenience cue wrappers, negative step_track wrap, and deterministic jitter bounds" {
  let k = AudioMixerKernel::new()
  k.mark_music_started(true)

  assert_eq(k.plan_slot().unwrap().cue_id, "ui_click")
  assert_eq(k.plan_craft().unwrap().cue_id, "craft_anvil")
  assert_eq(k.plan_eat().unwrap().cue_id, "eat_food")
  assert_eq(k.plan_hurt().unwrap().cue_id, "hurt_impact")
  let chest = k.plan_chest_open(pos=Some({ x: 1.0, y: 2.0, z: 3.0, })).unwrap()
  assert_eq(chest.cue_id, "chest_open")
  assert_true(chest.spatial)
  let smelt = k.plan_smelt(pos=Some({ x: 4.0, y: 5.0, z: 6.0, })).unwrap()
  assert_eq(smelt.cue_id, "smelt_fire")
  assert_true(smelt.spatial)
  assert_eq(k.events_played, 6)
  assert_eq(k.last_cue, Some("smelt_fire"))

  k.record_fallback()
  assert_eq(k.fallback_count, 1)

  let fade = k.fade_out_legacy_beds(fade_sec=0.1)
  assert_eq(fade.day_target, 0.0)
  assert_eq(fade.night_target, 0.0)
  assert_eq(fade.ramp, ExponentialTarget(0.08))

  // Deterministic PRNG stays strictly in [0.0, 1.0) across many draws
  for _i = 0; _i < 64; _i = _i + 1 {
    let u = k.next_unit_jitter()
    assert_true(u >= 0.0 && u < 1.0)
  }

  // Large negative wrap-around and unknown select_track_by_id
  let (missing, missing_act) = k.ost.select_track_by_id("nope")
  assert_eq(missing, None)
  assert_eq(missing_act, NoChange)

  // Start at track index 1 (track 2); delta -12 -> (1 - 12) mod 10 = 9 (track 10)
  let (wrapped, _) = k.ost.step_track(delta=-12)
  assert_eq(wrapped.unwrap().track_number, 10)
  assert_eq(k.ost.on_track_ended(false), NoChange)
}
