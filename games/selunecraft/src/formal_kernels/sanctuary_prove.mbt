///|
/// SelûneCraft Formal Z3-Proved Sanctuary & Spawn Grace Kernel.
///
/// Pure integer/boolean arithmetic (zero imports) verified live via `moon prove`
/// (Why3 + Z3 SMT). Proves Moonstone Shrine 18-block hostile exclusion
/// (`dx*dx + dz*dz < 324`), player 14-block exclusion (`rx*rx + rz*rz < 196`),
/// and monotonic non-negative spawn grace countdown.

///|
/// Returns `true` iff shrine-relative integer offset `(dx, dz)` lies strictly
/// inside the 18-block Moonstone Shrine sanctuary (`dx*dx + dz*dz < 324`).
pub fn in_shrine_sanctuary(dx : Int, dz : Int) -> Bool where {
  proof_require: -10000 <= dx && dx <= 10000 && -10000 <= dz && dz <= 10000,
  proof_ensure: res => res == (dx * dx + dz * dz < 324) &&
    (if -12 <= dx && dx <= 12 && -12 <= dz && dz <= 12 { res } else { true }) &&
    (if dx >= 18 || dx <= -18 || dz >= 18 || dz <= -18 { !res } else { true }),
} {
  dx * dx + dz * dz < 324
}

///|
/// Returns `true` iff a hostile mob may spawn at shrine-relative offset
/// `(dx, dz)`. Strictly excludes every point with `dx*dx + dz*dz < 324`.
pub fn sanctuary_allows_hostile_offset(dx : Int, dz : Int) -> Bool where {
  proof_require: -10000 <= dx && dx <= 10000 && -10000 <= dz && dz <= 10000,
  proof_ensure: res => res == (dx * dx + dz * dz >= 324) &&
    (if dx * dx + dz * dz < 324 { !res } else { res }) &&
    (if dx == 0 && dz == 0 { !res } else { true }),
} {
  !in_shrine_sanctuary(dx, dz)
}

///|
/// Full Moonstone Shrine + player-radius + night/light/grace hostile spawn
/// predicate matching `entities.mbt` (`shrine = (56, 56)`, shrine radius 18 ->
/// `324`, player radius 14 -> `196`, darkness `< 8`, expired spawn grace `== 0`).
pub fn hostile_spawn_allowed(
  sx : Int,
  sz : Int,
  px : Int,
  pz : Int,
  is_night : Bool,
  light : Int,
  grace_ms : Int,
) -> Bool where {
  proof_require: 0 <= sx &&
    sx <= 1024 &&
    0 <= sz &&
    sz <= 1024 &&
    0 <= px &&
    px <= 1024 &&
    0 <= pz &&
    pz <= 1024 &&
    0 <= light &&
    light <= 15 &&
    0 <= grace_ms &&
    grace_ms <= 60000,
  proof_ensure: res => (if (sx - 56) * (sx - 56) + (sz - 56) * (sz - 56) < 324 {
      !res
    } else {
      true
    }) &&
    (if (sx - px) * (sx - px) + (sz - pz) * (sz - pz) < 196 {
      !res
    } else {
      true
    }) &&
    (if !is_night || light >= 8 || grace_ms > 0 { !res } else { true }) &&
    (if res {
      is_night &&
      light < 8 &&
      grace_ms == 0 &&
      (sx - 56) * (sx - 56) + (sz - 56) * (sz - 56) >= 324 &&
      (sx - px) * (sx - px) + (sz - pz) * (sz - pz) >= 196
    } else {
      true
    }),
} {
  let dx = sx - 56
  let dz = sz - 56
  let rx = sx - px
  let rz = sz - pz
  is_night &&
  light < 8 &&
  grace_ms == 0 &&
  rx * rx + rz * rz >= 196 &&
  !in_shrine_sanctuary(dx, dz)
}

///|
/// Advances spawn sanctuary grace timer `grace_ms` by `dt_ms`, guaranteeing
/// non-negativity, monotonic decrease, strict decrease when both are positive,
/// and exact zero saturation.
pub fn step_spawn_grace(grace_ms : Int, dt_ms : Int) -> Int where {
  proof_require: 0 <= grace_ms &&
    grace_ms <= 60000 &&
    0 <= dt_ms &&
    dt_ms <= 10000,
  proof_ensure: res => 0 <= res &&
    res <= grace_ms &&
    res <= 60000 &&
    (if dt_ms >= grace_ms { res == 0 } else { res == grace_ms - dt_ms }) &&
    (if grace_ms > 0 && dt_ms > 0 { res < grace_ms } else { true }) &&
    (if grace_ms == 0 { res == 0 } else { true }),
} {
  if dt_ms >= grace_ms {
    0
  } else {
    grace_ms - dt_ms
  }
}

///|
/// Advances spawn grace timer and reports whether the current tick is covered
/// by sanctuary protection (`bridge.mbt` grace window invariant).
pub fn step_spawn_grace_protection(
  grace_ms : Int,
  dt_ms : Int,
) -> (Int, Bool) where {
  proof_require: 0 <= grace_ms &&
    grace_ms <= 60000 &&
    0 <= dt_ms &&
    dt_ms <= 10000,
  proof_ensure: res => match res {
    (next_grace, is_protected) =>
      0 <= next_grace &&
      next_grace <= grace_ms &&
      next_grace <= 60000 &&
      is_protected == (grace_ms > 0) &&
      (if !is_protected { next_grace == 0 } else { true }) &&
      (if is_protected && dt_ms > 0 { next_grace < grace_ms } else { true })
  },
} {
  if grace_ms > 0 {
    (step_spawn_grace(grace_ms, dt_ms), true)
  } else {
    (0, false)
  }
}
