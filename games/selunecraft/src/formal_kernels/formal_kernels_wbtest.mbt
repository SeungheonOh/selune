///|
test "sanctuary distance exclusion boundaries" {
  assert_true(in_shrine_sanctuary(0, 0))
  assert_true(in_shrine_sanctuary(12, 12))
  assert_true(in_shrine_sanctuary(12, 13)) // 144 + 169 = 313 < 324
  assert_true(in_shrine_sanctuary(17, 5)) // 289 + 25 = 314 < 324
  assert_false(in_shrine_sanctuary(18, 0)) // 324 >= 324
  assert_false(in_shrine_sanctuary(-18, 0))
  assert_false(in_shrine_sanctuary(13, 13)) // 169 + 169 = 338 >= 324

  assert_false(sanctuary_allows_hostile_offset(0, 0))
  assert_false(sanctuary_allows_hostile_offset(10, -10))
  assert_true(sanctuary_allows_hostile_offset(18, 0))

  // Full hostile spawn check around shrine (56, 56)
  assert_false(hostile_spawn_allowed(56, 56, 10, 10, true, 0, 0))
  assert_false(hostile_spawn_allowed(68, 69, 10, 10, true, 0, 0)) // 12^2 + 13^2 = 313 < 324
  assert_true(hostile_spawn_allowed(69, 69, 10, 10, true, 0, 0)) // 13^2 + 13^2 = 338 >= 324
  assert_false(hostile_spawn_allowed(73, 56, 10, 10, true, 0, 0)) // dx=17, 289<324
  assert_true(hostile_spawn_allowed(74, 56, 10, 10, true, 0, 0)) // dx=18, 324>=324
  assert_false(hostile_spawn_allowed(74, 56, 70, 56, true, 0, 0)) // within 14 of player
  assert_false(hostile_spawn_allowed(74, 56, 10, 10, false, 0, 0)) // daytime
  assert_false(hostile_spawn_allowed(74, 56, 10, 10, true, 8, 0)) // too bright
  assert_false(hostile_spawn_allowed(74, 56, 10, 10, true, 0, 50)) // grace active
}

///|
test "spawn grace countdown monotonicity and saturation" {
  assert_eq(step_spawn_grace(100, 0), 100)
  assert_eq(step_spawn_grace(100, 250), 0)
  assert_eq(step_spawn_grace(0, 50), 0)

  let mut grace = 15000
  for _i in 0..<300 {
    let (next_g, prot) = step_spawn_grace_protection(grace, 50)
    assert_true(prot)
    assert_true(next_g < grace)
    grace = next_g
  }
  assert_eq(grace, 0)
  assert_eq(step_spawn_grace_protection(0, 50), (0, false))
}

///|
test "camera pitch and pointer-lock delta clamps" {
  assert_eq(clamp_pitch_mrad(-2500), -1540)
  assert_eq(clamp_pitch_mrad(-1540), -1540)
  assert_eq(clamp_pitch_mrad(0), 0)
  assert_eq(clamp_pitch_mrad(900), 900)
  assert_eq(clamp_pitch_mrad(1540), 1540)
  assert_eq(clamp_pitch_mrad(4000), 1540)

  assert_eq(clamp_delta(-999), -450)
  assert_eq(clamp_delta(-450), -450)
  assert_eq(clamp_delta(-12), -12)
  assert_eq(clamp_delta(450), 450)
  assert_eq(clamp_delta(1200), 450)

  assert_eq(apply_pitch_step_mrad(0, 0, 2, false), 0)
  assert_eq(apply_pitch_step_mrad(300, 999, 0, false), 300)
  assert_eq(apply_pitch_step_mrad(1400, -1000, 2, false), 1540)
  assert_eq(apply_pitch_step_mrad(-1400, -1000, 2, true), -1540)
  assert_eq(apply_pitch_step_mrad(100, 25, 2, false), 50)
  assert_eq(apply_pitch_step_mrad(100, 25, 2, true), 150)
}

///|
test "camera FOV clamping and sprint boost" {
  assert_eq(clamp_fov_deg(30), 60)
  assert_eq(clamp_fov_deg(60), 60)
  assert_eq(clamp_fov_deg(72), 72)
  assert_eq(clamp_fov_deg(100), 100)
  assert_eq(clamp_fov_deg(120), 100)

  assert_eq(effective_fov_deg(72, false), 72)
  assert_eq(effective_fov_deg(72, true), 77)
  assert_eq(effective_fov_deg(98, true), 100)
  assert_eq(effective_fov_deg(100, true), 100)
}

///|
test "audio volume clamping and underwater cutoff" {
  assert_eq(clamp_volume_pct(-10), 0)
  assert_eq(clamp_volume_pct(0), 0)
  assert_eq(clamp_volume_pct(65), 65)
  assert_eq(clamp_volume_pct(100), 100)
  assert_eq(clamp_volume_pct(150), 100)

  assert_eq(effective_volume_pct(80, true), 0)
  assert_eq(effective_volume_pct(80, false), 80)
  assert_eq(effective_volume_pct(-5, false), 0)
  assert_eq(effective_volume_pct(150, false), 100)

  assert_eq(underwater_cutoff_hz(true), 800)
  assert_eq(underwater_cutoff_hz(false), 22000)
}

///|
test "audio footstep stride accumulator and OST wrap-around" {
  let (a1, f1) = step_footstep_stride(0, 200, true, true, false, false)
  assert_eq((a1, f1), (200, false))
  let (a1_neg, f1_neg) = step_footstep_stride(a1, -150, true, true, false, false)
  assert_eq((a1_neg, f1_neg), (200, false))
  let (a2, f2) = step_footstep_stride(a1_neg, 300, true, true, false, false)
  assert_eq((a2, f2), (50, true))
  let (a3, f3) = step_footstep_stride(a2, 900, true, true, false, false)
  assert_eq((a3, f3), (225, true)) // excess 500 capped to 225
  let (a4, f4) = step_footstep_stride(a3, 400, true, false, false, false)
  assert_eq((a4, f4), (0, false)) // airborne resets to 0
  let (a_fly, f_fly) = step_footstep_stride(300, 300, true, true, false, true)
  assert_eq((a_fly, f_fly), (0, false)) // flying resets to 0
  let (a_off, f_off) = step_footstep_stride(300, 300, false, true, false, false)
  assert_eq((a_off, f_off), (0, false)) // inactive resets to 0
  let (a5, f5) = step_footstep_stride(300, 200, true, false, true, false)
  assert_eq((a5, f5), (50, true)) // swimming still fires

  // OST 10-track cyclic wrap-around
  assert_eq(wrap_ost_track_index(0), 0)
  assert_eq(wrap_ost_track_index(9), 9)
  assert_eq(wrap_ost_track_index(10), 0)
  assert_eq(wrap_ost_track_index(-1), 9)
  assert_eq(wrap_ost_track_index(-10), 0)
  assert_eq(wrap_ost_track_index(-11), 9)
  assert_eq(step_ost_track_index(9, 1), 0)
  assert_eq(step_ost_track_index(0, -1), 9)
  assert_eq(step_ost_track_index(4, 0), 4)
  assert_eq(step_ost_track_index(4, 3), 7)
  assert_eq(step_ost_track_index(3, -10), 3)
  assert_eq(step_ost_track_index(3, 10), 3)
}

///|
test "telemetry ring buffer index wrap and count monotonicity" {
  assert_eq(ring_next_head(0), 1)
  assert_eq(ring_next_head(119), 0)
  assert_eq(ring_last_index(0), 119)
  assert_eq(ring_last_index(1), 0)

  let mut head = 0
  let mut count = 0
  for step in 0..<250 {
    let (nh, nc) = ring_push_state(head, count)
    assert_true(0 <= nh && nh < 120)
    assert_true(nc >= count && nc <= 120)
    assert_eq(ring_last_index(nh), head)
    head = nh
    count = nc
    if step < 120 {
      assert_eq(count, step + 1)
    } else {
      assert_eq(count, 120)
    }
  }
  assert_eq(head, 10) // 250 % 120 == 10
  assert_eq(count, 120)
  assert_eq(ring_ordered_slot(10, 120, 0), 10)
  assert_eq(ring_ordered_slot(10, 120, 119), 9)
  assert_eq(ring_ordered_slot(5, 5, 3), 3)
}

///|
test "telemetry percentile rank ordering across all valid counts" {
  for c in 1..<=120 {
    let (i50, i95, i99) = percentile_rank_triple(c)
    assert_true(0 <= i50 && i50 <= i95 && i95 <= i99 && i99 < c)
  }
  assert_eq(percentile_rank_triple(1), (0, 0, 0))
  assert_eq(percentile_rank_triple(10), (5, 9, 9))
  assert_eq(percentile_rank_triple(120), (60, 114, 118))
  assert_eq(percentile_rank_index(120, 0), 0)
  assert_eq(percentile_rank_index(120, 100), 119)
}
