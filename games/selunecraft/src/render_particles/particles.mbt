///|
/// Pure-MoonBit 1.0 RC1 Particle & VFX Engine for SelûneCraft.
///
/// Moves block-break bursts, water splashes, and ambient Moonmeadow / Starlight /
/// Shrine VFX motes into a deterministic, fixed-capacity, zero-allocation ring pool
/// that packs per-instance WebGL2 attributes `(x, y, z, size, r, g, b, alpha)`.

///|
/// Fixed ring-buffer capacity of the particle pool.
pub const MAX_PARTICLES : Int32 = 512

///|
/// Exact per-instance float stride for WebGL2 instanced rendering:
/// `(x, y, z, size, r, g, b, alpha)`.
pub const PARTICLE_STRIDE : Int32 = 8

///|
/// Downward gravity (blocks/s^2) for block-break debris (matches `webgl.js`).
pub const BREAK_GRAVITY : Double = 14.5

///|
/// Horizontal air drag coefficient (1/s) for block-break debris.
pub const BREAK_DRAG : Double = 0.65

///|
/// Vertical floor restitution coefficient for block-break debris.
pub const BREAK_BOUNCE : Double = 0.35

///|
/// Downward gravity (blocks/s^2) for water splash droplets.
pub const SPLASH_GRAVITY : Double = 12.0

///|
/// Horizontal air drag coefficient (1/s) for water splash spray.
pub const SPLASH_DRAG : Double = 1.35

///|
/// Water-surface rebound restitution coefficient for splash droplets.
pub const SPLASH_BOUNCE : Double = 0.25

///|
/// Number of droplets emitted per `spawn_splash_burst` call.
pub const SPLASH_BURST_COUNT : Int32 = 16

///|
/// Negative gravity (buoyant upward lift, blocks/s^2) for ambient motes.
pub const AMBIENT_GRAVITY : Double = -0.35

///|
/// Soft velocity damping (1/s) for floating ambient motes.
pub const AMBIENT_DRAG : Double = 0.85

///|
const PI : Double = 3.141592653589793

///|
const TWO_PI : Double = 6.283185307179586

///|
const MAX_SUBSTEP_DT : Double = 0.05

///|
const MAX_SUBSTEPS : Int32 = 64

///|
const MAX_SPAWN_BATCH : Int32 = 4096

///|
const COORD_LIMIT : Double = 1000000.0

///|
const VEL_LIMIT : Double = 1000.0

///|
const MIN_PARTICLE_SIZE : Double = 0.005

///|
const MAX_PARTICLE_SIZE : Double = 4.0

///|
/// Deterministic Xorshift64 PRNG for bit-identical VFX replays across targets.
pub struct Xorshift64 {
  mut state : UInt64
}

///|
/// Creates a new `Xorshift64` generator. Zero seeds are remapped to a non-zero
/// golden-ratio constant so the shift register never locks at zero.
pub fn Xorshift64::new(seed : UInt64) -> Xorshift64 {
  let s = if seed == 0UL { 0x9E3779B97F4A7C15UL } else { seed }
  { state: s, }
}

///|
/// Advances the PRNG state and returns the next 64-bit unsigned integer.
pub fn Xorshift64::next_u64(self : Xorshift64) -> UInt64 {
  let mut x = self.state
  x = x ^ (x << 13)
  x = x ^ (x >> 7)
  x = x ^ (x << 17)
  self.state = x
  x
}

///|
/// Returns a uniform `Double` in `[0.0, 1.0)` using the top 53 bits.
pub fn Xorshift64::next_double(self : Xorshift64) -> Double {
  let top = self.next_u64() >> 11
  top.to_double() / 9007199254740992.0
}

///|
/// Returns a uniform `Double` in `[lo, hi)`.
pub fn Xorshift64::next_range(
  self : Xorshift64,
  lo : Double,
  hi : Double,
) -> Double {
  lo + self.next_double() * (hi - lo)
}

///|
/// Visual/simulation behavior category for a pooled particle.
#derive(Eq, Debug)
pub(all) enum ParticleKind {
  BlockBreak
  WaterSplash
  AmbientMote
}

///|
/// In-place mutable particle slot owned by `ParticlePool`.
pub struct Particle {
  mut active : Bool
  mut kind : ParticleKind
  mut x : Double
  mut y : Double
  mut z : Double
  mut vx : Double
  mut vy : Double
  mut vz : Double
  mut rx : Double
  mut ry : Double
  mut vrx : Double
  mut vry : Double
  mut size : Double
  mut r : Double
  mut g : Double
  mut b : Double
  mut base_alpha : Double
  mut age : Double
  mut life : Double
  mut gravity : Double
  mut drag : Double
  mut bounce : Double
  mut floor_y : Double
  mut phase : Double
}

///|
fn Particle::inactive() -> Particle {
  {
    active: false,
    kind: BlockBreak,
    x: 0.0,
    y: 0.0,
    z: 0.0,
    vx: 0.0,
    vy: 0.0,
    vz: 0.0,
    rx: 0.0,
    ry: 0.0,
    vrx: 0.0,
    vry: 0.0,
    size: 0.1,
    r: 0.72,
    g: 0.78,
    b: 0.86,
    base_alpha: 1.0,
    age: 0.0,
    life: 0.5,
    gravity: BREAK_GRAVITY,
    drag: BREAK_DRAG,
    bounce: BREAK_BOUNCE,
    floor_y: 0.0,
    phase: 0.0,
  }
}

///|
fn is_finite(v : Double) -> Bool {
  !v.is_nan() && !v.is_inf()
}

///|
fn clamp_double(v : Double, lo : Double, hi : Double) -> Double {
  if v < lo {
    lo
  } else if v > hi {
    hi
  } else {
    v
  }
}

///|
fn sanitize_finite(
  v : Double,
  fallback : Double,
  lo : Double,
  hi : Double,
) -> Double {
  if is_finite(v) {
    clamp_double(v, lo, hi)
  } else {
    fallback
  }
}

///|
fn sanitize_coord(v : Double) -> Double {
  sanitize_finite(v, 0.0, -COORD_LIMIT, COORD_LIMIT)
}

///|
/// Returns the RGB debris tint for any SelûneCraft v2 block ID (`1..31`),
/// matching `BLOCK_PARTICLE_COLORS` in `web/atlas.js` with fallback `(0.72, 0.78, 0.86)`.
pub fn block_particle_color(block_id : Int32) -> (Double, Double, Double) {
  match block_id {
    1 => (0.36, 0.62, 0.28) // Grass
    2 => (0.49, 0.35, 0.23) // Dirt
    3 => (0.50, 0.52, 0.56) // Stone
    4 => (0.85, 0.78, 0.58) // Sand
    5 => (0.16, 0.56, 0.78) // Water
    6 => (0.44, 0.31, 0.19) // Wood
    7 => (0.22, 0.52, 0.25) // Leaves
    8 => (0.90, 0.93, 0.97) // Marble
    9 => (0.64, 0.85, 0.96) // Glass
    10 => (0.36, 0.82, 0.98) // Lantern
    11 => (0.28, 0.92, 0.82) // Tears Crystal
    12 => (0.20, 0.22, 0.26) // Bedrock
    13 => (0.46, 0.48, 0.52) // Cobblestone
    14 => (0.68, 0.53, 0.35) // Planks
    15 => (0.26, 0.28, 0.32) // Coal Ore
    16 => (0.68, 0.56, 0.48) // Iron Ore
    17 => (0.66, 0.78, 0.95) // Moonsteel Ore
    18 => (0.62, 0.48, 0.36) // Crafting Table
    19 => (0.44, 0.48, 0.56) // Furnace
    20 => (0.56, 0.44, 0.32) // Chest
    21 => (0.96, 0.84, 0.42) // Torch
    22 => (0.60, 0.44, 0.28) // Door
    23 => (0.92, 0.96, 1.00) // Snow
    24 => (0.36, 0.40, 0.48) // Silverpine Log
    25 => (0.26, 0.48, 0.54) // Silverpine Leaves
    26 => (0.66, 0.34, 0.44) // Canyon Sandstone
    27 => (0.76, 0.64, 0.84) // Starlight Sand
    28 => (0.22, 0.74, 0.62) // Glow Cactus
    29 => (0.46, 0.94, 0.88) // Moonflower
    30 => (0.72, 0.54, 0.92) // Starroot
    31 => (0.80, 0.96, 0.92) // Glow Wool
    _ => (0.72, 0.78, 0.86) // Default fallback
  }
}

///|
/// Fixed-capacity (`MAX_PARTICLES = 512`), zero-allocation ring-recycled particle pool.
pub struct ParticlePool {
  slots : FixedArray[Particle]
  mut write_cursor : Int32
  mut active_count : Int32
  rng : Xorshift64
}

///|
/// Allocates all `MAX_PARTICLES` slots upfront so subsequent spawns, steps, and
/// ring-buffer recycling perform zero heap allocations.
pub fn ParticlePool::new(seed : UInt64) -> ParticlePool {
  {
    slots: FixedArray::makei(MAX_PARTICLES, fn(_) { Particle::inactive() }),
    write_cursor: 0,
    active_count: 0,
    rng: Xorshift64::new(seed),
  }
}

///|
/// Returns the number of currently active particles in the pool (`0..MAX_PARTICLES`).
pub fn ParticlePool::active_count(self : ParticlePool) -> Int32 {
  self.active_count
}

///|
/// Returns the fixed pool capacity (`MAX_PARTICLES`).
pub fn ParticlePool::capacity(_self : ParticlePool) -> Int32 {
  MAX_PARTICLES
}

///|
/// Deactivates all particle slots without reallocating the ring storage.
pub fn ParticlePool::clear(self : ParticlePool) -> Unit {
  for i in 0..<MAX_PARTICLES {
    self.slots[i].active = false
  }
  self.write_cursor = 0
  self.active_count = 0
}

///|
/// Claims an inactive slot from `write_cursor` forward; if all `MAX_PARTICLES`
/// slots are live, overwrites `write_cursor` in-place (FIFO ring recycling).
fn ParticlePool::alloc_slot(self : ParticlePool) -> Particle {
  let cursor = if self.write_cursor < 0 || self.write_cursor >= MAX_PARTICLES {
    0
  } else {
    self.write_cursor
  }
  if self.active_count < MAX_PARTICLES {
    for k in 0..<MAX_PARTICLES {
      let idx = (cursor + k) % MAX_PARTICLES
      let slot = self.slots[idx]
      if !slot.active {
        slot.active = true
        self.active_count = self.active_count + 1
        self.write_cursor = (idx + 1) % MAX_PARTICLES
        return slot
      }
    }
    self.active_count = MAX_PARTICLES
  }
  let recycled = self.slots[cursor]
  recycled.active = true
  self.write_cursor = (cursor + 1) % MAX_PARTICLES
  recycled
}

///|
/// Emits `count` block-break debris cubes from block origin `(bx, by, bz)` tinted
/// by `block_id`, reproducing and extending `spawnBreakParticles` from `webgl.js`.
pub fn ParticlePool::spawn_break_burst(
  self : ParticlePool,
  bx : Double,
  by : Double,
  bz : Double,
  block_id : Int32,
  count : Int32,
) -> Unit {
  if count <= 0 {
    return
  }
  let n = if count > MAX_SPAWN_BATCH { MAX_SPAWN_BATCH } else { count }
  let cx = sanitize_coord(bx)
  let cy = sanitize_coord(by)
  let cz = sanitize_coord(bz)
  let (br, bg, bb) = block_particle_color(block_id)
  let denom = n.to_double()

  for i in 0..<n {
    let p = self.alloc_slot()
    let ang = i.to_double() / denom * TWO_PI +
      (self.rng.next_double() - 0.5) * 0.45
    let spd = self.rng.next_range(1.6, 4.0)
    let shade_jitter = self.rng.next_range(0.86, 1.14)

    p.kind = BlockBreak
    p.x = cx + self.rng.next_range(0.2, 0.8)
    p.y = cy + self.rng.next_range(0.2, 0.8)
    p.z = cz + self.rng.next_range(0.2, 0.8)
    p.vx = @math.cos(ang) * spd
    p.vy = self.rng.next_range(2.2, 5.2)
    p.vz = @math.sin(ang) * spd
    p.rx = self.rng.next_double() * PI
    p.ry = self.rng.next_double() * PI
    p.vrx = (self.rng.next_double() - 0.5) * 9.0
    p.vry = (self.rng.next_double() - 0.5) * 9.0
    p.size = self.rng.next_range(0.095, 0.16)
    p.r = clamp_double(br * shade_jitter, 0.0, 1.0)
    p.g = clamp_double(bg * shade_jitter, 0.0, 1.0)
    p.b = clamp_double(bb * shade_jitter, 0.0, 1.0)
    p.base_alpha = 1.0
    p.age = 0.0
    p.life = self.rng.next_range(0.42, 0.66)
    p.gravity = BREAK_GRAVITY
    p.drag = BREAK_DRAG
    p.bounce = BREAK_BOUNCE
    p.floor_y = cy
    p.phase = 0.0
  }
}

///|
/// Emits a radial water-splash fountain of droplets and white foam at `(x, y, z)`.
pub fn ParticlePool::spawn_splash_burst(
  self : ParticlePool,
  x : Double,
  y : Double,
  z : Double,
) -> Unit {
  let cx = sanitize_coord(x)
  let cy = sanitize_coord(y)
  let cz = sanitize_coord(z)
  let denom = SPLASH_BURST_COUNT.to_double()

  for i in 0..<SPLASH_BURST_COUNT {
    let p = self.alloc_slot()
    let ang = i.to_double() / denom * TWO_PI +
      (self.rng.next_double() - 0.5) * 0.35
    let is_foam = i % 3 == 0
    let radial = self.rng.next_range(0.08, 0.40)
    let spd = if is_foam {
      self.rng.next_range(0.9, 2.3)
    } else {
      self.rng.next_range(1.4, 3.5)
    }

    p.kind = WaterSplash
    p.x = cx + @math.cos(ang) * radial
    p.y = cy + self.rng.next_range(0.05, 0.23)
    p.z = cz + @math.sin(ang) * radial
    p.vx = @math.cos(ang) * spd
    p.vy = if is_foam {
      self.rng.next_range(1.8, 3.6)
    } else {
      self.rng.next_range(2.8, 5.4)
    }
    p.vz = @math.sin(ang) * spd
    p.rx = self.rng.next_double() * PI
    p.ry = self.rng.next_double() * PI
    p.vrx = (self.rng.next_double() - 0.5) * 6.0
    p.vry = (self.rng.next_double() - 0.5) * 6.0
    p.size = if is_foam {
      self.rng.next_range(0.065, 0.12)
    } else {
      self.rng.next_range(0.05, 0.095)
    }
    if is_foam {
      p.r = self.rng.next_range(0.80, 0.96)
      p.g = self.rng.next_range(0.92, 1.0)
      p.b = self.rng.next_range(0.96, 1.0)
      p.base_alpha = 0.85
    } else {
      p.r = self.rng.next_range(0.24, 0.44)
      p.g = self.rng.next_range(0.68, 0.88)
      p.b = self.rng.next_range(0.88, 1.0)
      p.base_alpha = 0.92
    }
    p.age = 0.0
    p.life = self.rng.next_range(0.45, 0.80)
    p.gravity = SPLASH_GRAVITY
    p.drag = SPLASH_DRAG
    p.bounce = SPLASH_BOUNCE
    p.floor_y = cy
    p.phase = 0.0
  }
}

///|
/// Spawns one ambient Moonmeadow (day) or Starlight / Shrine (night) floating VFX
/// mote in an atmospheric halo around player position `(px, py, pz)`.
pub fn ParticlePool::spawn_ambient_mote(
  self : ParticlePool,
  px : Double,
  py : Double,
  pz : Double,
  is_night : Bool,
) -> Unit {
  let cx = sanitize_coord(px)
  let cy = sanitize_coord(py)
  let cz = sanitize_coord(pz)
  let p = self.alloc_slot()

  let ang = self.rng.next_double() * TWO_PI
  let dist = self.rng.next_range(1.5, 10.5)
  let variant = (self.rng.next_u64() % 4UL).to_int()

  p.kind = AmbientMote
  p.x = cx + @math.cos(ang) * dist
  p.y = cy + self.rng.next_range(-0.5, 3.8)
  p.z = cz + @math.sin(ang) * dist
  p.vx = self.rng.next_range(-0.28, 0.28)
  p.vy = self.rng.next_range(0.12, 0.44)
  p.vz = self.rng.next_range(-0.28, 0.28)
  p.rx = 0.0
  p.ry = self.rng.next_double() * TWO_PI
  p.vrx = 0.0
  p.vry = self.rng.next_range(-1.2, 1.2)

  if is_night {
    // Starlight Canyon astral motes, Shrine silverfire, and Tears Crystal wisps
    let (mr, mg, mb) = match variant {
      0 => (0.36, 0.92, 0.98) // Shrine silverfire cyan
      1 => (0.28, 0.96, 0.84) // Tears Crystal aquamarine
      2 => (0.78, 0.64, 0.98) // Starlight astral lavender
      _ => (0.98, 0.88, 0.50) // Warm lantern firefly gold
    }
    p.r = mr
    p.g = mg
    p.b = mb
    p.size = self.rng.next_range(0.06, 0.115)
    p.base_alpha = 0.88
    p.life = self.rng.next_range(2.8, 5.2)
  } else {
    // Daytime Moonmeadow sunlit pollen and shrine pearl motes
    let (mr, mg, mb) = match variant {
      0 => (0.95, 0.92, 0.68) // Sunlit meadow pollen
      1 => (0.66, 0.94, 0.82) // Moonmeadow mint spore
      2 => (0.80, 0.96, 0.98) // Shrine sunlit pearl-cyan
      _ => (0.88, 0.96, 0.78) // Soft dandelion drift
    }
    p.r = mr
    p.g = mg
    p.b = mb
    p.size = self.rng.next_range(0.045, 0.085)
    p.base_alpha = 0.68
    p.life = self.rng.next_range(2.4, 4.4)
  }

  p.age = 0.0
  p.gravity = AMBIENT_GRAVITY
  p.drag = AMBIENT_DRAG
  p.bounce = 0.0
  p.floor_y = cy - 16.0
  p.phase = self.rng.next_double() * TWO_PI
}

///|
fn sanitize_particle(p : Particle) -> Unit {
  p.x = sanitize_coord(p.x)
  p.y = sanitize_coord(p.y)
  p.z = sanitize_coord(p.z)
  p.vx = sanitize_finite(p.vx, 0.0, -VEL_LIMIT, VEL_LIMIT)
  p.vy = sanitize_finite(p.vy, 0.0, -VEL_LIMIT, VEL_LIMIT)
  p.vz = sanitize_finite(p.vz, 0.0, -VEL_LIMIT, VEL_LIMIT)
  p.rx = sanitize_finite(p.rx, 0.0, -10000.0, 10000.0)
  p.ry = sanitize_finite(p.ry, 0.0, -10000.0, 10000.0)
  p.vrx = sanitize_finite(p.vrx, 0.0, -100.0, 100.0)
  p.vry = sanitize_finite(p.vry, 0.0, -100.0, 100.0)
  p.size = sanitize_finite(p.size, 0.08, MIN_PARTICLE_SIZE, MAX_PARTICLE_SIZE)
  p.r = sanitize_finite(p.r, 0.72, 0.0, 1.0)
  p.g = sanitize_finite(p.g, 0.78, 0.0, 1.0)
  p.b = sanitize_finite(p.b, 0.86, 0.0, 1.0)
  p.base_alpha = sanitize_finite(p.base_alpha, 1.0, 0.0, 1.0)
  p.gravity = sanitize_finite(p.gravity, BREAK_GRAVITY, -100.0, 100.0)
  p.drag = sanitize_finite(p.drag, 0.0, 0.0, 50.0)
  p.bounce = sanitize_finite(p.bounce, 0.0, 0.0, 0.99)
  p.floor_y = sanitize_finite(
    p.floor_y,
    -COORD_LIMIT,
    -COORD_LIMIT,
    COORD_LIMIT,
  )
  p.phase = sanitize_finite(p.phase, 0.0, -1000.0, 1000.0)
}

///|
/// Advances all active particles by `dt_sec` seconds with gravity, exponential drag,
/// floor bounce, lifetime expiration, and full NaN/Inf clamping.
pub fn ParticlePool::step(self : ParticlePool, dt_sec : Double) -> Unit {
  let total_dt = if is_finite(dt_sec) && dt_sec > 0.0 { dt_sec } else { 0.0 }
  let mut live = 0

  for i in 0..<MAX_PARTICLES {
    let p = self.slots[i]
    if !p.active {
      continue
    }
    if !is_finite(p.life) || p.life <= 0.0 {
      p.active = false
      continue
    }
    let start_age = if is_finite(p.age) && p.age >= 0.0 { p.age } else { 0.0 }
    let next_age = start_age + total_dt
    if !is_finite(next_age) || next_age >= p.life {
      p.active = false
      continue
    }
    p.age = next_age
    sanitize_particle(p)

    if total_dt > 0.0 {
      let mut rem = total_dt
      let mut steps = 0
      let mut sim_age = start_age
      while rem > 0.0 && steps < MAX_SUBSTEPS {
        let dt = if rem > MAX_SUBSTEP_DT { MAX_SUBSTEP_DT } else { rem }
        rem = rem - dt
        steps = steps + 1
        sim_age = sim_age + dt

        p.vy = p.vy - p.gravity * dt

        if p.kind == AmbientMote {
          p.vx = p.vx + @math.cos(sim_age * 1.9 + p.phase) * 0.35 * dt
          p.vz = p.vz + @math.sin(sim_age * 1.7 + p.phase) * 0.35 * dt
        }

        if p.drag > 0.0 {
          let damp = @math.exp(-p.drag * dt)
          p.vx = p.vx * damp
          p.vz = p.vz * damp
          if p.kind == AmbientMote {
            p.vy = p.vy * damp
          }
        }

        p.x = p.x + p.vx * dt
        p.y = p.y + p.vy * dt
        p.z = p.z + p.vz * dt
        p.rx = p.rx + p.vrx * dt
        p.ry = p.ry + p.vry * dt

        if p.bounce > 0.0 {
          let min_y = p.floor_y + p.size * 0.5
          if p.y < min_y {
            p.y = min_y
            if p.vy < 0.0 {
              let rebound = -p.vy * p.bounce
              p.vy = if rebound < 0.15 { 0.0 } else { rebound }
              p.vx = p.vx * 0.70
              p.vz = p.vz * 0.70
              p.vrx = p.vrx * 0.60
              p.vry = p.vry * 0.60
            }
          }
        }
      }
      sanitize_particle(p)
    }

    live = live + 1
  }

  self.active_count = live
}

///|
fn particle_render_size_alpha(p : Particle) -> (Double, Double) {
  let life = if is_finite(p.life) && p.life > 0.0 { p.life } else { 1.0 }
  let age = if is_finite(p.age) && p.age >= 0.0 { p.age } else { 0.0 }
  let t = clamp_double(age / life, 0.0, 1.0)
  let base_size = sanitize_finite(
    p.size,
    0.08,
    MIN_PARTICLE_SIZE,
    MAX_PARTICLE_SIZE,
  )
  let base_alpha = sanitize_finite(p.base_alpha, 1.0, 0.0, 1.0)

  match p.kind {
    BlockBreak => {
      let fade = clamp_double(1.0 - t, 0.0, 1.0)
      let size = base_size * (0.55 + 0.45 * fade)
      (size, clamp_double(base_alpha * fade, 0.0, 1.0))
    }
    WaterSplash => {
      let fade = clamp_double(1.0 - t, 0.0, 1.0)
      let size = base_size * (0.45 + 0.55 * fade)
      (size, clamp_double(base_alpha * fade, 0.0, 1.0))
    }
    AmbientMote => {
      let fade_in = clamp_double((t + 0.08) / 0.25, 0.0, 1.0)
      let fade_out = clamp_double((1.0 - t) / 0.30, 0.0, 1.0)
      let envelope = if fade_in < fade_out { fade_in } else { fade_out }
      let phase = sanitize_finite(p.phase, 0.0, -1000.0, 1000.0)
      let pulse = 0.85 + 0.15 * @math.sin(age * 3.8 + phase)
      let size = base_size * (0.85 + 0.15 * envelope)
      (size, clamp_double(base_alpha * envelope * pulse, 0.0, 1.0))
    }
  }
}

///|
/// Zero-allocation packer into a caller-provided buffer.
/// Writes stride-8 `(x, y, z, size, r, g, b, alpha)` instances and returns
/// the number of particle instances written.
pub fn ParticlePool::pack_gpu_buffer_into(
  self : ParticlePool,
  dst : FixedArray[Double],
) -> Int32 {
  let max_instances = dst.length() / PARTICLE_STRIDE
  if max_instances <= 0 {
    return 0
  }
  let mut written = 0
  let mut k = 0
  for i in 0..<MAX_PARTICLES {
    if written >= max_instances {
      break
    }
    let p = self.slots[i]
    if !p.active {
      continue
    }
    let (size, alpha) = particle_render_size_alpha(p)
    dst[k] = sanitize_coord(p.x)
    dst[k + 1] = sanitize_coord(p.y)
    dst[k + 2] = sanitize_coord(p.z)
    dst[k + 3] = sanitize_finite(size, 0.05, 0.0, MAX_PARTICLE_SIZE)
    dst[k + 4] = sanitize_finite(p.r, 0.72, 0.0, 1.0)
    dst[k + 5] = sanitize_finite(p.g, 0.78, 0.0, 1.0)
    dst[k + 6] = sanitize_finite(p.b, 0.86, 0.0, 1.0)
    dst[k + 7] = sanitize_finite(alpha, 0.0, 0.0, 1.0)
    k = k + PARTICLE_STRIDE
    written = written + 1
  }
  written
}

///|
/// Packs all active particles into a tightly packed `FixedArray[Double]` of exact
/// stride 8: `(x, y, z, size, r, g, b, alpha)` for WebGL2 instanced rendering.
pub fn ParticlePool::pack_gpu_buffer(self : ParticlePool) -> FixedArray[Double] {
  let mut live = 0
  for i in 0..<MAX_PARTICLES {
    if self.slots[i].active {
      live = live + 1
    }
  }
  self.active_count = live
  let out = FixedArray::make(live * PARTICLE_STRIDE, 0.0)
  let _ = self.pack_gpu_buffer_into(out)
  out
}
