///|
test "pool initializes empty with fixed capacity 512 and clear resets state" {
  let pool = ParticlePool::new(42UL)
  assert_eq(pool.capacity(), MAX_PARTICLES)
  assert_eq(MAX_PARTICLES, 512)
  assert_eq(PARTICLE_STRIDE, 8)
  assert_eq(pool.active_count(), 0)
  let empty = pool.pack_gpu_buffer()
  assert_eq(empty.length(), 0)
  assert_eq(empty.length() % 8, 0)

  pool.spawn_break_burst(10.0, 20.0, 30.0, 1, 12)
  assert_eq(pool.active_count(), 12)
  pool.clear()
  assert_eq(pool.active_count(), 0)
  assert_eq(pool.write_cursor, 0)
  assert_eq(pool.pack_gpu_buffer().length(), 0)
}

///|
test "pool cap enforcement and zero-allocation ring recycling at 512" {
  let pool = ParticlePool::new(777UL)
  // Emit 60 bursts of 12 = 720 particles (> 512 capacity)
  for burst in 0..<60 {
    let bx = burst.to_double() * 2.0
    pool.spawn_break_burst(bx, 18.0, 5.0, 3, 12)
    assert_true(pool.active_count() <= MAX_PARTICLES)
  }
  assert_eq(pool.active_count(), MAX_PARTICLES)
  assert_true(pool.write_cursor >= 0 && pool.write_cursor < MAX_PARTICLES)

  // Verify oldest slot 0 was overwritten by later bursts (burst index >= 42 => bx >= 84.0)
  assert_true(pool.slots[0].active)
  assert_true(pool.slots[0].x >= 84.0)

  // Additional splash & ambient spawns stay capped at 512
  pool.spawn_splash_burst(1.0, 14.0, 1.0)
  pool.spawn_ambient_mote(2.0, 16.0, 2.0, true)
  assert_eq(pool.active_count(), MAX_PARTICLES)

  let gpu = pool.pack_gpu_buffer()
  assert_eq(gpu.length(), MAX_PARTICLES * 8)
  assert_eq(gpu.length() % 8, 0)
}

///|
test "ring allocator reuses expired slots before overwriting live motes" {
  let pool = ParticlePool::new(101UL)
  for _ in 0..<5 {
    pool.spawn_ambient_mote(56.0, 20.0, 56.0, true)
  }
  pool.spawn_break_burst(10.0, 20.0, 10.0, 11, 20)
  assert_eq(pool.active_count(), 25)

  // Break bursts have life <= 0.66s; ambient motes live >= 2.8s.
  pool.step(1.0)
  assert_eq(pool.active_count(), 5)
  for i in 0..<5 {
    assert_true(pool.slots[i].active)
    assert_eq(pool.slots[i].kind, AmbientMote)
  }

  // Spawning 20 more break particles reuses dead slots without clobbering motes 0..4
  pool.spawn_break_burst(12.0, 20.0, 12.0, 8, 20)
  assert_eq(pool.active_count(), 25)
  for i in 0..<5 {
    assert_true(pool.slots[i].active)
    assert_eq(pool.slots[i].kind, AmbientMote)
  }
}

///|
test "lifetime expiration clears break, splash, and ambient particles cleanly" {
  let pool = ParticlePool::new(2026UL)
  pool.spawn_break_burst(5.0, 15.0, 5.0, 1, 12)
  pool.spawn_splash_burst(8.0, 14.0, 8.0)
  pool.spawn_ambient_mote(5.0, 16.0, 5.0, false)
  pool.spawn_ambient_mote(5.0, 16.0, 5.0, true)
  assert_eq(pool.active_count(), 12 + SPLASH_BURST_COUNT + 2)

  // Capture initial alpha of first break particle
  let gpu0 = pool.pack_gpu_buffer()
  let alpha0 = gpu0[7]
  assert_true(alpha0 > 0.95)

  // After 0.25s, break particle alpha should have decayed monotonically
  pool.step(0.25)
  let gpu1 = pool.pack_gpu_buffer()
  assert_true(gpu1.length() > 0)
  assert_true(gpu1[7] < alpha0)

  // After 1.0s total, all break (<= 0.66s) and splash (<= 0.80s) particles expire; 2 motes live
  pool.step(0.75)
  assert_eq(pool.active_count(), 2)

  // After 6.0s more, all ambient motes (<= 5.2s) also expire
  pool.step(6.0)
  assert_eq(pool.active_count(), 0)
  assert_eq(pool.pack_gpu_buffer().length(), 0)
}

///|
test "break burst gravity, air drag, and floor bounce physics" {
  let pool = ParticlePool::new(9001UL)
  pool.spawn_break_burst(10.0, 20.0, 30.0, 3, 12)
  assert_eq(pool.active_count(), 12)

  let p0 = pool.slots[0]
  let init_vy = p0.vy
  let init_horiz = p0.vx * p0.vx + p0.vz * p0.vz
  assert_true(init_vy >= 2.2 && init_vy <= 5.2)
  assert_true(init_horiz > 1.0)
  assert_true(p0.x >= 10.2 && p0.x <= 10.8)
  assert_true(p0.y >= 20.2 && p0.y <= 20.8)
  assert_true(p0.z >= 30.2 && p0.z <= 30.8)

  // Step 0.05s: gravity must reduce vy and drag must reduce horizontal speed
  pool.step(0.05)
  assert_true(p0.vy < init_vy - 0.6)
  let next_horiz = p0.vx * p0.vx + p0.vz * p0.vz
  assert_true(next_horiz < init_horiz)

  // Explicit bounce verification: place particle just above floor falling downward
  p0.life = 5.0
  p0.age = 0.0
  p0.floor_y = 20.0
  p0.y = 20.12
  p0.vy = -4.0
  p0.vx = 2.0
  p0.vz = 0.0
  pool.step(0.05)
  assert_true(p0.active)
  assert_true(p0.y >= p0.floor_y + p0.size * 0.5)
  assert_true(p0.vy > 0.0)
  assert_true(p0.vx < 1.5)
}

///|
test "water splash fountain physics, aqua-foam tint, and surface rebound" {
  let pool = ParticlePool::new(31415UL)
  pool.spawn_splash_burst(4.0, 14.0, 8.0)
  assert_eq(pool.active_count(), SPLASH_BURST_COUNT)

  let mut saw_foam = false
  let mut saw_aqua = false
  for i in 0..<SPLASH_BURST_COUNT {
    let p = pool.slots[i]
    assert_true(p.active)
    assert_eq(p.kind, WaterSplash)
    assert_true(p.vy >= 1.8)
    assert_true(p.b >= p.r)
    assert_true(p.b >= 0.88)
    if p.r >= 0.80 {
      saw_foam = true
    } else {
      saw_aqua = true
    }
  }
  assert_true(saw_foam)
  assert_true(saw_aqua)

  // Step through rise and check air drag + gravity
  let p1 = pool.slots[1]
  let h0 = p1.vx * p1.vx + p1.vz * p1.vz
  let vy0 = p1.vy
  pool.step(0.04)
  assert_true(p1.vy < vy0 - 0.4)
  assert_true(p1.vx * p1.vx + p1.vz * p1.vz < h0)

  // Force droplet onto water surface y = 14.0 to verify surface bounce clamping
  p1.life = 4.0
  p1.y = 14.08
  p1.vy = -5.0
  pool.step(0.04)
  assert_true(p1.y >= 14.0 + p1.size * 0.5)
  assert_true(p1.vy > 0.0)
}

///|
test "ambient Moonmeadow day and Starlight/Shrine night motes float deterministically" {
  let day_pool = ParticlePool::new(555UL)
  let day_clone = ParticlePool::new(555UL)
  let night_pool = ParticlePool::new(555UL)

  for _ in 0..<12 {
    day_pool.spawn_ambient_mote(56.0, 20.0, 56.0, false)
    day_clone.spawn_ambient_mote(56.0, 20.0, 56.0, false)
    night_pool.spawn_ambient_mote(56.0, 20.0, 56.0, true)
  }

  let y0_day = day_pool.slots[0].y
  let y0_night = night_pool.slots[0].y
  // Night motes have higher base alpha than daytime pollen motes
  assert_true(night_pool.slots[0].base_alpha > day_pool.slots[0].base_alpha)

  for _ in 0..<20 {
    day_pool.step(0.05)
    day_clone.step(0.05)
    night_pool.step(0.05)
  }

  // Buoyant upward lift (`AMBIENT_GRAVITY = -0.35`) raises motes smoothly
  assert_true(day_pool.slots[0].y > y0_day + 0.15)
  assert_true(night_pool.slots[0].y > y0_night + 0.15)

  // Deterministic PRNG: identical seeds produce bit-identical GPU buffers
  let buf_a = day_pool.pack_gpu_buffer()
  let buf_b = day_clone.pack_gpu_buffer()
  assert_eq(buf_a.length(), buf_b.length())
  for i in 0..<buf_a.length() {
    assert_eq(buf_a[i], buf_b[i])
  }
}

///|
test "block_particle_color matches atlas palette and fallback" {
  assert_eq(block_particle_color(1), (0.36, 0.62, 0.28))
  assert_eq(block_particle_color(5), (0.16, 0.56, 0.78))
  assert_eq(block_particle_color(11), (0.28, 0.92, 0.82))
  assert_eq(block_particle_color(21), (0.96, 0.84, 0.42))
  assert_eq(block_particle_color(27), (0.76, 0.64, 0.84))
  assert_eq(block_particle_color(31), (0.80, 0.96, 0.92))
  assert_eq(block_particle_color(0), (0.72, 0.78, 0.86))
  assert_eq(block_particle_color(-7), (0.72, 0.78, 0.86))
  assert_eq(block_particle_color(999), (0.72, 0.78, 0.86))
}

///|
test "NaN and Inf resilience across spawners, step dt, and corrupted particle slots" {
  let nan = 0.0 / 0.0
  let pos_inf = 1.0 / 0.0
  let neg_inf = -1.0 / 0.0
  let pool = ParticlePool::new(0UL) // Also exercises zero-seed fallback

  // Non-positive counts are safe no-ops
  pool.spawn_break_burst(1.0, 2.0, 3.0, 1, 0)
  pool.spawn_break_burst(1.0, 2.0, 3.0, 1, -10)
  assert_eq(pool.active_count(), 0)

  // Spawning with NaN / +/-Inf coordinates clamps safely to finite values
  pool.spawn_break_burst(nan, pos_inf, neg_inf, 11, 4)
  pool.spawn_splash_burst(nan, neg_inf, pos_inf)
  pool.spawn_ambient_mote(pos_inf, nan, neg_inf, true)
  let expected = 4 + SPLASH_BURST_COUNT + 1
  assert_eq(pool.active_count(), expected)

  // Non-finite and negative dt values do not corrupt or kill live particles
  pool.step(nan)
  pool.step(pos_inf)
  pool.step(neg_inf)
  pool.step(-0.5)
  assert_eq(pool.active_count(), expected)

  // Corrupt slot 0 fields directly with NaN / Inf and verify step clamps everything finite
  let c0 = pool.slots[0]
  c0.x = nan
  c0.y = pos_inf
  c0.z = neg_inf
  c0.vx = nan
  c0.vy = pos_inf
  c0.vz = neg_inf
  c0.size = nan
  c0.r = nan
  c0.g = pos_inf
  c0.b = neg_inf
  c0.base_alpha = nan
  c0.gravity = nan
  c0.drag = neg_inf
  c0.bounce = pos_inf
  c0.floor_y = nan
  c0.age = nan

  // Corrupt slot 1 with NaN life -> must expire cleanly
  pool.slots[1].life = nan

  pool.step(0.016)
  assert_eq(pool.active_count(), expected - 1)
  assert_true(!pool.slots[1].active)

  let gpu = pool.pack_gpu_buffer()
  assert_eq(gpu.length(), (expected - 1) * 8)
  assert_eq(gpu.length() % 8, 0)
  let mut idx = 0
  while idx < gpu.length() {
    for k in 0..<8 {
      let v = gpu[idx + k]
      assert_true(!v.is_nan() && !v.is_inf())
    }
    let size = gpu[idx + 3]
    let r = gpu[idx + 4]
    let g = gpu[idx + 5]
    let b = gpu[idx + 6]
    let a = gpu[idx + 7]
    assert_true(size >= 0.0 && size <= MAX_PARTICLE_SIZE)
    assert_true(r >= 0.0 && r <= 1.0)
    assert_true(g >= 0.0 && g <= 1.0)
    assert_true(b >= 0.0 && b <= 1.0)
    assert_true(a >= 0.0 && a <= 1.0)
    idx = idx + 8
  }
}

///|
test "pack_gpu_buffer stride-8 layout and zero-allocation pack_gpu_buffer_into parity" {
  let pool = ParticlePool::new(1337UL)
  pool.spawn_break_burst(2.0, 10.0, 4.0, 21, 7)
  pool.spawn_splash_burst(6.0, 14.0, 9.0)
  pool.spawn_ambient_mote(2.0, 12.0, 4.0, false)
  pool.spawn_ambient_mote(2.0, 12.0, 4.0, true)
  pool.step(0.10)

  let n = pool.active_count()
  assert_eq(n, 7 + SPLASH_BURST_COUNT + 2)
  let packed = pool.pack_gpu_buffer()
  assert_eq(packed.length(), n * 8)
  assert_eq(packed.length() % 8, 0)

  // Pre-allocated scratch buffer matches pack_gpu_buffer element-for-element
  let scratch = FixedArray::make(MAX_PARTICLES * 8, -1.0)
  let written = pool.pack_gpu_buffer_into(scratch)
  assert_eq(written, n)
  for i in 0..<packed.length() {
    assert_eq(scratch[i], packed[i])
  }

  // Under-sized scratch buffer safely caps written instances without panicking
  let small = FixedArray::make(20, 0.0) // holds floor(20 / 8) = 2 instances
  let written_small = pool.pack_gpu_buffer_into(small)
  assert_eq(written_small, 2)
  for i in 0..<16 {
    assert_eq(small[i], packed[i])
  }
}
