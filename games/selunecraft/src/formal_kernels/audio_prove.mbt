///|
/// SelûneCraft Formal Z3-Proved Audio Kernel.
///
/// Pure integer/boolean arithmetic (zero imports) verified live via `moon prove`
/// (Why3 + Z3 SMT). Proves volume percentage clamping `[0..100]`, underwater
/// lowpass cutoff strict binary domain `{800, 22000}`, footstep stride
/// accumulator non-negativity & firing predicate (`450` milli-blocks = `0.45`
/// blocks), and 10-track OST wrap-around `[0..9]`.

///|
/// Clamps a user mixer volume percentage into `[0, 100]`.
pub fn clamp_volume_pct(vol : Int) -> Int where {
  proof_ensure: res => 0 <= res &&
    res <= 100 &&
    (if 0 <= vol && vol <= 100 { res == vol } else { true }) &&
    (if vol < 0 { res == 0 } else { true }) &&
    (if vol > 100 { res == 100 } else { true }),
} {
  if vol < 0 {
    0
  } else if vol > 100 {
    100
  } else {
    vol
  }
}

///|
/// Computes effective bus volume percentage in `[0, 100]`, returning `0` when
/// muted and `clamp_volume_pct(vol)` otherwise.
pub fn effective_volume_pct(vol : Int, muted : Bool) -> Int where {
  proof_ensure: res => 0 <= res &&
    res <= 100 &&
    (if muted {
      res == 0
    } else if vol < 0 {
      res == 0
    } else if vol > 100 {
      res == 100
    } else {
      res == vol
    }),
} {
  if muted {
    0
  } else {
    clamp_volume_pct(vol)
  }
}

///|
/// Selects Web Audio BiquadFilter low-pass cutoff frequency strictly in
/// `{800, 22000}` Hz (`800` while eye is submerged, `22000` in air).
pub fn underwater_cutoff_hz(eye_in_water : Bool) -> Int where {
  proof_ensure: res => (res == 800 || res == 22000) &&
    (if eye_in_water { res == 800 } else { res == 22000 }),
} {
  if eye_in_water {
    800
  } else {
    22000
  }
}

///|
/// Advances footstep stride accumulator (in milli-blocks; `450` = `0.45` blocks,
/// carry cap `225` = `0.225` blocks) and returns `(next_accum_mm, fired)`.
///
/// Proves:
/// - `0 <= next_accum_mm < 450` (inductive non-negativity and upper bound),
/// - inactive / flying / airborne states reset accumulator to `0` and never fire,
/// - active grounded or swimming motion fires iff `walk_accum_mm + max(0, horiz_dist_mm) >= 450`,
/// - post-fire remainder is capped at `<= 225`.
pub fn step_footstep_stride(
  walk_accum_mm : Int,
  horiz_dist_mm : Int,
  active : Bool,
  on_ground : Bool,
  in_water : Bool,
  flying : Bool,
) -> (Int, Bool) where {
  proof_require: 0 <= walk_accum_mm &&
    walk_accum_mm < 450 &&
    -100000 <= horiz_dist_mm &&
    horiz_dist_mm <= 100000,
  proof_ensure: res => match res {
    (next_accum, fired) =>
      0 <= next_accum &&
      next_accum < 450 &&
      (if !active || flying || (!on_ground && !in_water) {
        next_accum == 0 && !fired
      } else if horiz_dist_mm <= 0 {
        !fired && next_accum == walk_accum_mm
      } else {
        fired == (walk_accum_mm + horiz_dist_mm >= 450) &&
        (if fired {
          next_accum <= 225
        } else {
          next_accum == walk_accum_mm + horiz_dist_mm
        })
      })
  },
} {
  if !active || flying || (!on_ground && !in_water) {
    (0, false)
  } else {
    let step = if horiz_dist_mm > 0 { horiz_dist_mm } else { 0 }
    let total = walk_accum_mm + step
    if total < 450 {
      (total, false)
    } else {
      let excess = total - 450
      let carry = if excess > 225 { 225 } else { excess }
      (carry, true)
    }
  }
}

///|
/// Wraps any OST track index into the closed 10-track range `[0, 9]`,
/// preserving exact congruence modulo 10 and exact +/-10 single-wrap shifts.
pub fn wrap_ost_track_index(raw_idx : Int) -> Int where {
  proof_require: -1000000 <= raw_idx && raw_idx <= 1000000,
  proof_ensure: res => 0 <= res &&
    res <= 9 &&
    (raw_idx - res) % 10 == 0 &&
    (if 0 <= raw_idx && raw_idx <= 9 { res == raw_idx } else { true }) &&
    (if 10 <= raw_idx && raw_idx <= 19 { res == raw_idx - 10 } else { true }) &&
    (if -10 <= raw_idx && raw_idx <= -1 { res == raw_idx + 10 } else { true }),
} {
  let rem = raw_idx % 10
  if rem < 0 {
    rem + 10
  } else {
    rem
  }
}

///|
/// Steps the 10-track OST index (`[0..9]`) by `delta` with exact cyclic
/// wrap-around (`9 + 1 -> 0`, `0 - 1 -> 9`).
pub fn step_ost_track_index(cur_idx : Int, delta : Int) -> Int where {
  proof_require: 0 <= cur_idx && cur_idx <= 9 && -10 <= delta && delta <= 10,
  proof_ensure: res => 0 <= res &&
    res <= 9 &&
    (if delta == 0 { res == cur_idx } else { true }) &&
    (if delta == 1 && cur_idx == 9 { res == 0 } else { true }) &&
    (if delta == -1 && cur_idx == 0 { res == 9 } else { true }) &&
    (if delta == 1 && cur_idx < 9 { res == cur_idx + 1 } else { true }) &&
    (if delta == -1 && cur_idx > 0 { res == cur_idx - 1 } else { true }),
} {
  wrap_ost_track_index(cur_idx + delta)
}
