///|
fn approx_eq(a : Double, b : Double, eps : Double) -> Bool {
  let diff = if a >= b { a - b } else { b - a }
  diff <= eps
}

///|
test "RingStats: default 120-sample capacity, wrap-around, chronological order & clear" {
  let r = RingStats::new()
  assert_eq(r.capacity(), RING_SIZE)
  assert_eq(r.capacity(), 120)
  assert_true(r.is_empty())
  assert_eq(r.len(), 0)
  assert_eq(r.last(), 0.0)
  assert_eq(r.ordered(), [])

  // Push 150 samples (wraps around 30 past 120)
  for i = 1; i <= 150; i = i + 1 {
    r.push(i.to_double())
  }
  assert_false(r.is_empty())
  assert_eq(r.len(), 120)
  assert_eq(r.last(), 150.0)
  assert_eq(r.ordered_at(0), 31.0)
  assert_eq(r.ordered_at(119), 150.0)
  assert_eq(r.ordered_at(-1), 0.0)
  assert_eq(r.ordered_at(120), 0.0)

  let ord = r.ordered()
  assert_eq(ord.length(), 120)
  for i = 0; i < 120; i = i + 1 {
    assert_eq(ord[i], (31 + i).to_double())
  }

  // Zero-alloc ordered_into respects caller buffer length
  let small_out = FixedArray::make(5, -1.0)
  assert_eq(r.ordered_into(small_out), 5)
  assert_eq(small_out[0], 31.0)
  assert_eq(small_out[4], 35.0)

  // Clear resets state completely
  r.clear()
  assert_true(r.is_empty())
  assert_eq(r.len(), 0)
  assert_eq(r.last(), 0.0)
  assert_eq(r.percentiles(), RingSummary::empty())
}

///|
test "RingStats: small capacity wrap-around and non-finite sanitization" {
  let r = RingStats::with_capacity(4)
  assert_eq(r.capacity(), 4)
  r.push(10.0)
  r.push(20.0)
  assert_eq(r.ordered(), [10.0, 20.0])
  r.push(30.0)
  r.push(40.0)
  assert_eq(r.ordered(), [10.0, 20.0, 30.0, 40.0])
  r.push(50.0)
  r.push(60.0)
  assert_eq(r.ordered(), [30.0, 40.0, 50.0, 60.0])
  assert_eq(r.last(), 60.0)

  // Non-finite samples sanitize to 0.0 and never poison percentiles
  let nan = 0.0 / 0.0
  let inf = 1.0 / 0.0
  r.push(nan)
  r.push(inf)
  assert_eq(r.ordered(), [50.0, 60.0, 0.0, 0.0])
  let s = r.percentiles()
  assert_true(s.p50 <= s.p95)
  assert_true(s.p95 <= s.p99)
  assert_eq(s.min, 0.0)
  assert_eq(s.max, 60.0)

  // Non-positive capacity safely falls back to RING_SIZE
  let fallback = RingStats::with_capacity(0)
  assert_eq(fallback.capacity(), RING_SIZE)
}

///|
test "RingStats: percentile monotonicity (p50 <= p95 <= p99), exact values & FPS" {
  // Empty ring
  let empty = RingStats::new()
  let es = empty.percentiles()
  assert_eq(es.count, 0)
  assert_eq(es.fps, 0)
  assert_eq(es.fps_1pct_low, 0)
  assert_true(es.p50 <= es.p95 && es.p95 <= es.p99)

  // Single sample: 16.6667 ms -> 60 FPS
  let single = RingStats::new()
  single.push(16.6666667)
  let ss = single.percentiles()
  assert_eq(ss.count, 1)
  assert_eq(ss.fps, 60)
  assert_eq(ss.fps_1pct_low, 60)
  assert_eq(ss.p50, ss.p95)
  assert_eq(ss.p95, ss.p99)

  // 120 samples in descending order (120..1 ms) + wrap-around with spikes
  let r = RingStats::new()
  for i = 0; i < 120; i = i + 1 {
    r.push((120 - i).to_double())
  }
  let before_order = r.ordered()
  let st = r.percentiles()
  // Scratch sort must NOT disturb ring chronological order
  assert_eq(r.ordered(), before_order)
  assert_eq(st.count, 120)
  assert_eq(st.min, 1.0)
  assert_eq(st.max, 120.0)
  // Exact main.js indices for n = 120: idx50 = 60 -> 61.0, idx95 = 114 -> 115.0, idx99 = 118 -> 119.0
  assert_eq(st.p50, 61.0)
  assert_eq(st.p95, 115.0)
  assert_eq(st.p99, 119.0)
  assert_true(approx_eq(st.avg, 60.5, 1.0e-9))
  assert_eq(st.last, 1.0)
  assert_true(st.p50 <= st.p95 && st.p95 <= st.p99)
  // fps = round(1000 / 60.5) = 17, fps_1pct_low = round(1000 / 119) = 8
  assert_eq(st.fps, 17)
  assert_eq(st.fps_1pct_low, 8)
  assert_eq(r.fps(), 17)
  assert_eq(r.fps_1pct_low(), 8)

  // Stress monotonicity across 250 pseudo-random interleaved pushes (multiple wrap-arounds)
  let rng_ring = RingStats::new()
  let mut state : UInt64 = 0x123456789ABCDEF0UL
  for step = 0; step < 250; step = step + 1 {
    state = state * 6364136223846793005UL + 1442695040888963407UL
    let sample = ((state >> 33) % 500UL).to_double() * 0.1 + 0.5
    rng_ring.push(sample)
    let cur = rng_ring.percentiles()
    assert_true(cur.min <= cur.p50)
    assert_true(cur.p50 <= cur.p95)
    assert_true(cur.p95 <= cur.p99)
    assert_true(cur.p99 <= cur.max)
  }
}

///|
test "Sparkline normalization, canvas coordinate mapping & readiness" {
  let cpu = RingStats::new()
  let step = RingStats::new()

  // Not ready until cpu ring has >= 2 samples
  cpu.push(1.0)
  let not_ready = compute_sparkline(cpu, step)
  assert_false(not_ready.ready)
  assert_eq(not_ready.primary_norm, [])

  // Small samples stay under 2.0ms floor -> scale = 2.0 * 1.25 = 2.5ms
  cpu.push(1.5)
  assert_eq(cpu.sparkline_scale_ms(), 2.5)
  let sp1 = compute_sparkline(cpu, step)
  assert_true(sp1.ready)
  assert_eq(sp1.scale_ms, 2.5)
  assert_eq(sp1.primary_norm.length(), 2)
  assert_true(approx_eq(sp1.primary_norm[0], 0.4, 1.0e-9))
  assert_true(approx_eq(sp1.primary_norm[1], 0.6, 1.0e-9))
  assert_eq(sp1.secondary_norm, [])

  // Larger spike drives scale = peak * 1.25 = 8.0 * 1.25 = 10.0ms
  cpu.push(8.0)
  step.push(2.0)
  step.push(5.0)
  step.push(15.0) // exceeds scale -> clamps to 1.0
  let sp2 = compute_sparkline(cpu, step)
  assert_eq(sp2.scale_ms, 10.0)
  assert_true(approx_eq(sp2.primary_norm[2], 0.8, 1.0e-9))
  assert_true(approx_eq(sp2.secondary_norm[0], 0.2, 1.0e-9))
  assert_true(approx_eq(sp2.secondary_norm[1], 0.5, 1.0e-9))
  assert_eq(sp2.secondary_norm[2], 1.0)

  // Zero-alloc sparkline_normalized_into matches
  let out = FixedArray::make(3, 0.0)
  assert_eq(cpu.sparkline_normalized_into(sp2.scale_ms, out), 3)
  assert_true(approx_eq(out[0], 0.1, 1.0e-9))
  assert_true(approx_eq(out[2], 0.8, 1.0e-9))

  // Canvas point mapping (w = 240, h = 66, pad = 3 -> y in [3, 63])
  let (x0, y0) = sparkline_point_xy(0, 120, 0.0, 240.0, 66.0, 3.0)
  assert_eq(x0, 0.0)
  assert_eq(y0, 63.0)
  let (x1, y1) = sparkline_point_xy(119, 120, 1.0, 240.0, 66.0, 3.0)
  assert_eq(x1, 240.0)
  assert_eq(y1, 3.0)
  let (_, y_mid) = sparkline_point_xy(60, 120, 0.5, 240.0, 66.0, 3.0)
  assert_eq(y_mid, 33.0)
}

///|
test "Face-culling telemetry, median_of, micro-bench & TelemetryHost 10 Hz throttle" {
  // Direct solid_blocks path: 1000 solid blocks -> 6000 naive faces, 600 quads -> 90.0%
  let fc1 = compute_face_culling(1000, 49, 600, None)
  assert_eq(fc1.naive_faces, 6000.0)
  assert_true(approx_eq(fc1.live_cull_pct, 90.0, 1.0e-9))
  assert_true(approx_eq(fc1.display_cull_pct, 90.0, 1.0e-9))
  assert_false(fc1.used_cached_ratio)

  // Live cull caps at 99.99% and floors at 0.0%
  let fc_high = compute_face_culling(100000, 49, 0, None)
  assert_eq(fc_high.live_cull_pct, 99.99)
  let fc_low = compute_face_culling(10, 1, 999, None)
  assert_eq(fc_low.live_cull_pct, 0.0)

  // Chunk-based fallback when solid_blocks == 0
  let fc_fallback = compute_face_culling(0, 49, 36126, None)
  assert_eq(fc_fallback.naive_faces, WORLD_VOXELS.to_double() * 6.0)
  assert_true(
    fc_fallback.live_cull_pct > 98.9 && fc_fallback.live_cull_pct < 99.1,
  )

  // Zero chunks floors naive_faces at 1.0 (no division by zero)
  let fc_zero = compute_face_culling(0, 0, 0, None)
  assert_eq(fc_zero.naive_faces, 1.0)
  assert_eq(fc_zero.live_cull_pct, 99.99)

  // Cached cull ratio overrides display_cull_pct only when finite and > 0
  let fc_cached = compute_face_culling(1000, 49, 600, Some(0.975))
  assert_true(fc_cached.used_cached_ratio)
  assert_true(approx_eq(fc_cached.display_cull_pct, 97.5, 1.0e-9))
  assert_true(approx_eq(fc_cached.live_cull_pct, 90.0, 1.0e-9))

  let fc_bad_cache = compute_face_culling(1000, 49, 600, Some(0.0))
  assert_false(fc_bad_cache.used_cached_ratio)
  assert_true(approx_eq(fc_bad_cache.display_cull_pct, 90.0, 1.0e-9))

  // median_of: empty, odd, even
  assert_eq(median_of([]), 0.0)
  assert_eq(median_of([9.0, 1.0, 5.0]), 5.0)
  assert_eq(median_of([10.0, 2.0, 4.0, 8.0]), 6.0)

  // Micro-benchmark aggregation
  let mb = compute_micro_bench(
    12000,
    [12.0, 10.0, 14.0],
    [4.0, 6.0, 5.0],
    [2.0, 2.5, 1.5],
    3000,
  )
  assert_eq(mb.ray_ms, 12.0)
  assert_eq(mb.step_ms, 5.0)
  assert_eq(mb.mesh_ms, 2.0)
  assert_eq(mb.raycasts_per_sec, 1000000)
  assert_eq(mb.steps_per_sec, 2400000)
  assert_eq(mb.chunks_per_sec_tenths, 5000) // 500.0 ch/s
  assert_eq(mb.quads_per_sec, 1500000)

  // TelemetryHost 10 Hz throttle & cached cull ratio
  let host = TelemetryHost::new()
  assert_true(host.should_refresh_ui(1000.0, false))
  assert_false(host.should_refresh_ui(1050.0, false))
  assert_false(host.should_refresh_ui(1099.9, false))
  assert_true(host.should_refresh_ui(1100.0, false))
  assert_false(host.should_refresh_ui(1120.0, false))
  assert_true(host.should_refresh_ui(1120.0, true)) // force bypass
  host.record_cull_ratio(-0.5)
  assert_eq(host.cached_cull_ratio, None)
  host.record_cull_ratio(0.982)
  let hfc = host.face_culling(500, 10, 100)
  assert_true(hfc.used_cached_ratio)
  assert_true(approx_eq(hfc.display_cull_pct, 98.2, 1.0e-9))
}

///|
test "HostSettings: defaults, clamping bounds, derived helpers & builders" {
  let d = HostSettings::defaults()
  assert_eq(d.sensitivity, 1.0)
  assert_false(d.invert_y)
  assert_eq(d.fov, 72)
  assert_eq(d.render_distance, 96)
  assert_eq(d.vol_master, 100)
  assert_eq(d.vol_music, 75)
  assert_eq(d.vol_ambience, 80)
  assert_eq(d.vol_sfx, 90)
  assert_eq(d.y_sign(), 1.0)
  assert_eq(d.target_fov(false), 72.0)
  assert_eq(d.target_fov(true), 77.0)
  assert_true(approx_eq(d.look_sensitivity(), 0.0020, 1.0e-12))
  assert_true(approx_eq(d.drag_sensitivity(), 0.0032, 1.0e-12))

  let gains = d.audio_gains()
  assert_eq(gains.master, 1.0)
  assert_eq(gains.music, 0.75)
  assert_eq(gains.ambience, 0.8)
  assert_eq(gains.sfx, 0.9)

  // Low clamping
  let low = HostSettings::new(
    sensitivity=-5.0,
    invert_y=true,
    fov=10,
    render_distance=12,
    vol_master=-10,
    vol_music=-1,
    vol_ambience=-99,
    vol_sfx=-50,
  )
  assert_eq(low.sensitivity, 0.4)
  assert_true(low.invert_y)
  assert_eq(low.y_sign(), -1.0)
  assert_eq(low.fov, 60)
  assert_eq(low.render_distance, 48)
  assert_eq(low.vol_master, 0)
  assert_eq(low.vol_music, 0)
  assert_eq(low.vol_ambience, 0)
  assert_eq(low.vol_sfx, 0)

  // High clamping
  let high = HostSettings::new(
    sensitivity=99.0,
    fov=180,
    render_distance=512,
    vol_master=200,
    vol_music=101,
    vol_ambience=999,
    vol_sfx=150,
  )
  assert_eq(high.sensitivity, 2.5)
  assert_eq(high.fov, 100)
  assert_eq(high.render_distance, 112)
  assert_eq(high.vol_master, 100)
  assert_eq(high.vol_music, 100)
  assert_eq(high.vol_ambience, 100)
  assert_eq(high.vol_sfx, 100)

  // NaN / Inf sensitivity handling
  let nan_s = d.with_sensitivity(0.0 / 0.0)
  assert_eq(nan_s.sensitivity, DEFAULT_SENSITIVITY)
  let pinf_s = d.with_sensitivity(1.0 / 0.0)
  assert_eq(pinf_s.sensitivity, MAX_SENSITIVITY)
  let ninf_s = d.with_sensitivity(-1.0 / 0.0)
  assert_eq(ninf_s.sensitivity, MIN_SENSITIVITY)

  // Fluent builders clamp every field
  let built = d
    .with_sensitivity(1.75)
    .with_invert_y(true)
    .with_fov(95)
    .with_render_distance(64)
    .with_vol_master(85)
    .with_vol_music(40)
    .with_vol_ambience(55)
    .with_vol_sfx(65)
  assert_eq(built.sensitivity, 1.75)
  assert_true(built.invert_y)
  assert_eq(built.fov, 95)
  assert_eq(built.render_distance, 64)
  assert_eq(built.vol_master, 85)
  assert_eq(built.vol_music, 40)
  assert_eq(built.vol_ambience, 55)
  assert_eq(built.vol_sfx, 65)
}

///|
test "HostSettings: JSON round-trip, clamping on deserialize, snake_case & corrupt fallback" {
  // Round-trip defaults
  let def = HostSettings::defaults()
  let def_json = def.to_json_string()
  assert_eq(HostSettings::from_json(def_json), def)

  // Round-trip custom valid settings
  let custom = HostSettings::new(
    sensitivity=1.6,
    invert_y=true,
    fov=88,
    render_distance=72,
    vol_master=80,
    vol_music=35,
    vol_ambience=60,
    vol_sfx=45,
  )
  let rt = HostSettings::try_from_json(custom.to_json_string())
  assert_eq(rt, Some(custom))

  // Out-of-range JSON values clamp safely (including huge floats that would overflow Int)
  let wild_json =
    #|{"sensitivity":9.9,"invertY":true,"fov":1e30,"renderDistance":-500,"volMaster":150,"volMusic":-20,"volAmbience":49.6,"volSfx":0}
  let clamped = HostSettings::from_json(wild_json)
  assert_eq(clamped.sensitivity, 2.5)
  assert_true(clamped.invert_y)
  assert_eq(clamped.fov, 100)
  assert_eq(clamped.render_distance, 48)
  assert_eq(clamped.vol_master, 100)
  assert_eq(clamped.vol_music, 0)
  assert_eq(clamped.vol_ambience, 50)
  assert_eq(clamped.vol_sfx, 0)

  // Snake-case keys and partial objects merge cleanly over defaults
  let partial_snake =
    #|{"invert_y":true,"render_distance":64,"vol_sfx":25}
  let merged = HostSettings::from_json(partial_snake)
  assert_eq(merged.sensitivity, DEFAULT_SENSITIVITY)
  assert_true(merged.invert_y)
  assert_eq(merged.fov, DEFAULT_FOV)
  assert_eq(merged.render_distance, 64)
  assert_eq(merged.vol_master, DEFAULT_VOL_MASTER)
  assert_eq(merged.vol_sfx, 25)

  // Wrong JSON field types fall back per-field without rejecting whole object
  let wrong_types =
    #|{"sensitivity":"fast","invertY":1,"fov":null,"renderDistance":80,"volMaster":true}
  let partial_ok = HostSettings::from_json(wrong_types)
  assert_eq(partial_ok.sensitivity, DEFAULT_SENSITIVITY)
  assert_false(partial_ok.invert_y)
  assert_eq(partial_ok.fov, DEFAULT_FOV)
  assert_eq(partial_ok.render_distance, 80)
  assert_eq(partial_ok.vol_master, DEFAULT_VOL_MASTER)

  // Invalid / empty / non-object JSON -> None for try_from_json, defaults for from_json
  assert_eq(HostSettings::try_from_json(""), None)
  assert_eq(HostSettings::try_from_json("{not valid"), None)
  assert_eq(HostSettings::try_from_json("[1,2,3]"), None)
  assert_eq(HostSettings::try_from_json("null"), None)
  assert_eq(HostSettings::from_json("{corrupt"), HostSettings::defaults())
}

///|
test "LaunchConfig: full query parsing, aliases & edge cases" {
  // Empty and degenerate inputs
  assert_eq(LaunchConfig::parse(""), LaunchConfig::defaults())
  assert_eq(LaunchConfig::parse("?"), LaunchConfig::defaults())
  assert_eq(LaunchConfig::parse("#fragment"), LaunchConfig::defaults())

  // Full URL with path, query, and fragment
  let full = LaunchConfig::parse(
    "web/index.html?seed=1337&mode=creative&difficulty=astral&tod=twilight&bench=1&autostart=1#play",
  )
  assert_eq(full.seed, 1337UL)
  assert_eq(full.game_mode, Creative)
  assert_false(full.start_flying)
  assert_eq(full.difficulty, Astral)
  assert_eq(full.tod_override, Some(0.50))
  assert_true(full.open_bench)
  assert_true(full.autostart)

  // mode=fly enables Creative + start_flying; case-insensitive mode/difficulty/tod
  let fly = LaunchConfig::parse(
    "?mode=FLY&difficulty=ASTRAL&tod=MIDNIGHT&bench=true&autostart=true",
  )
  assert_eq(fly.seed, 42UL)
  assert_eq(fly.game_mode, Creative)
  assert_true(fly.start_flying)
  assert_eq(fly.difficulty, Astral)
  assert_eq(fly.tod_override, Some(0.75))
  assert_true(fly.open_bench)
  assert_true(fly.autostart)

  // Mode and ToD alias matrix
  assert_eq(LaunchConfig::parse("?mode=walk").game_mode, Survival)
  assert_false(LaunchConfig::parse("?mode=walk").start_flying)
  assert_eq(LaunchConfig::parse("?mode=unknown").game_mode, Survival)
  assert_eq(LaunchConfig::parse("?tod=day").tod_override, Some(0.25))
  assert_eq(LaunchConfig::parse("?tod=noon").tod_override, Some(0.25))
  assert_eq(LaunchConfig::parse("?tod=dusk").tod_override, Some(0.50))
  assert_eq(LaunchConfig::parse("?tod=sunset").tod_override, Some(0.50))
  assert_eq(LaunchConfig::parse("?tod=night").tod_override, Some(0.75))
  assert_eq(LaunchConfig::parse("?tod=dawn").tod_override, None)

  // Seed edge cases: decimals floor, invalid/zero/negative/overflow fall back to 42
  assert_eq(LaunchConfig::parse("seed=99.85").seed, 99UL)
  assert_eq(LaunchConfig::parse("?seed=%20+108%20").seed, 108UL)
  assert_eq(LaunchConfig::parse("?seed=0").seed, 42UL)
  assert_eq(LaunchConfig::parse("?seed=0.9").seed, 42UL)
  assert_eq(LaunchConfig::parse("?seed=-77").seed, 42UL)
  assert_eq(LaunchConfig::parse("?seed=abc").seed, 42UL)
  assert_eq(LaunchConfig::parse("?seed=12abc").seed, 42UL)
  assert_eq(LaunchConfig::parse("?seed=99999999999999999999999").seed, 42UL)

  // Full 64-bit seed split into hi/lo 32-bit words
  let big = LaunchConfig::parse("?seed=4294967297") // (1 << 32) | 1
  assert_eq(big.seed, 4294967297UL)
  assert_eq(big.seed_hi(), 1)
  assert_eq(big.seed_lo(), 1)

  // Duplicate keys follow URLSearchParams.get (first wins); empty segments ignored
  let dup = LaunchConfig::parse(
    "?&seed=77&&seed=99&mode=creative&mode=survival&",
  )
  assert_eq(dup.seed, 77UL)
  assert_eq(dup.game_mode, Creative)

  // Boolean flags accept only "1" and "true"
  assert_false(LaunchConfig::parse("?bench=0&autostart=false").open_bench)
  assert_false(LaunchConfig::parse("?bench=yes&autostart=2").open_bench)
  assert_false(LaunchConfig::parse("?bench&autostart").autostart)

  // Percent-encoding (+ space, ASCII hex, UTF-8 multi-byte, malformed % passthrough)
  let enc = LaunchConfig::parse(
    "?mode=%63%72%65%61%74%69%76%65&tod=%6E%69%67%68%74",
  )
  assert_eq(enc.game_mode, Creative)
  assert_eq(enc.tod_override, Some(0.75))

  let pairs = parse_query_params(
    "?name=Sel%C3%BBne+Craft&eq=a=b&bad=%2&bad2=%ZZ",
  )
  assert_eq(query_get(pairs, "name"), Some("Selûne Craft"))
  assert_eq(query_get(pairs, "eq"), Some("a=b"))
  assert_eq(query_get(pairs, "bad"), Some("%2"))
  assert_eq(query_get(pairs, "bad2"), Some("%ZZ"))

  // JSON export is valid JSON with expected fields
  let json_str = full.to_json_string()
  let parsed = @json.parse(json_str) catch { _ => fail("invalid launch json") }
  match parsed {
    Object(m) => {
      assert_eq(m.get("gameMode"), Some(Json::string("creative")))
      assert_eq(m.get("difficulty"), Some(Json::string("astral")))
      assert_eq(m.get("autostart"), Some(Json::boolean(true)))
    }
    _ => fail("expected json object")
  }
}

///|
test "ResetGuard: 2-second double-R confirmation timing, boundary & UI bypass" {
  let g = ResetGuard::new()
  assert_false(g.is_armed(0.0))
  assert_eq(g.remaining_ms(0.0), 0.0)

  // First R press at t = 0.0 ms MUST arm (not falsely confirm)
  let d1 = g.request(0.0, true)
  assert_eq(d1, ArmConfirmation(2000.0))
  assert_false(d1.is_confirmed())
  assert_true(g.is_armed(0.0))
  assert_true(g.is_armed(1999.9))
  assert_true(g.is_armed(2000.0))
  assert_false(g.is_armed(2000.1))
  assert_eq(g.remaining_ms(500.0), 1500.0)

  // Exact boundary t = 2000.0 ms confirms and disarms
  let d2 = g.request(2000.0, true)
  assert_eq(d2, Confirmed)
  assert_true(d2.is_confirmed())
  assert_false(g.is_armed(2000.0))

  // Immediate subsequent R press must arm again (no double-trigger)
  let d3 = g.request(2000.5, true)
  assert_eq(d3, ArmConfirmation(4000.5))
  assert_true(g.is_armed(3000.0))

  // Pressing after 2 s window expiry re-arms a fresh 2 s window instead of confirming
  let d4 = g.request(4000.6, true)
  assert_eq(d4, ArmConfirmation(6000.6))
  assert_true(g.is_armed(5000.0))

  // Second press inside new window confirms
  let d5 = g.request(5500.0, true)
  assert_eq(d5, Confirmed)
  assert_false(g.is_armed(5500.0))

  // Backward timestamp jump while armed must NOT confirm (re-arms cleanly)
  let _ = g.request(10000.0, true)
  assert_false(g.is_armed(9999.0))
  let d_back = g.request(9999.0, true)
  assert_eq(d_back, ArmConfirmation(11999.0))

  // Explicit cancel disarms
  g.cancel()
  assert_false(g.is_armed(10500.0))

  // Direct UI button (from_key = false) confirms immediately even when disarmed
  assert_eq(g.request(12000.0, false), Confirmed)

  // Direct UI button also clears an active keyboard arm window
  let _ = g.request(15000.0, true)
  assert_true(g.is_armed(15500.0))
  assert_eq(g.request(15500.0, false), Confirmed)
  assert_false(g.is_armed(15600.0))
  assert_eq(g.request(15600.0, true), ArmConfirmation(17600.0))

  // Deterministic regeneration seed stays inside [1000, 900999] and never repeats current
  let mut seed = DEFAULT_SEED
  for k = 0; k < 25; k = k + 1 {
    let next = next_regen_seed(seed, 1234.5 + k.to_double() * 73.25)
    assert_true(next >= REGEN_SEED_MIN)
    assert_true(next < REGEN_SEED_MIN + REGEN_SEED_SPAN)
    assert_true(next != seed)
    seed = next
  }
}

///|
test "Edge cases: UInt64 max seed, UTF-8/surrogate URL decoding, TelemetryHost sparkline & custom ResetGuard window" {
  // Exact UInt64 max parses cleanly; max + 1 overflows to DEFAULT_SEED
  let max_cfg = LaunchConfig::parse("?seed=18446744073709551615")
  assert_eq(max_cfg.seed, 18446744073709551615UL)
  assert_eq(max_cfg.seed_hi(), -1)
  assert_eq(max_cfg.seed_lo(), -1)
  assert_eq(
    LaunchConfig::parse("?seed=18446744073709551616").seed,
    DEFAULT_SEED,
  )

  // 4-byte UTF-8 percent-encoding and literal surrogate-pair characters round-trip intact
  let u_pairs = parse_query_params(
    "?moon=%F0%9F%8C%99&raw=🌙&mode=CREATIV\u{1F319}",
  )
  assert_eq(query_get(u_pairs, "moon"), Some("🌙"))
  assert_eq(query_get(u_pairs, "raw"), Some("🌙"))
  assert_eq(LaunchConfig::parse("?mode=CREATIVE&tag=🌙").game_mode, Creative)

  // TelemetryHost sparkline delegates cleanly across cpu_frame & step rings
  let host = TelemetryHost::new()
  host.cpu_frame.push(4.0)
  host.cpu_frame.push(8.0)
  host.step.push(1.0)
  host.step.push(2.0)
  let sp = host.sparkline()
  assert_true(sp.ready)
  assert_eq(sp.scale_ms, 10.0)
  assert_true(approx_eq(sp.primary_norm[0], 0.4, 1.0e-9))
  assert_true(approx_eq(sp.secondary_norm[1], 0.2, 1.0e-9))

  // Custom ResetGuard window + negative fallback
  let short_g = ResetGuard::with_window(500.0)
  assert_eq(short_g.request(100.0, true), ArmConfirmation(600.0))
  assert_false(short_g.is_armed(601.0))
  assert_eq(short_g.request(600.0, true), Confirmed)

  let fallback_g = ResetGuard::with_window(-10.0)
  assert_eq(fallback_g.request(10.0, true), ArmConfirmation(2010.0))
}
