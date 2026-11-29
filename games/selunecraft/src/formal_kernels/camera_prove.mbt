///|
/// SelûneCraft Formal Z3-Proved Camera Kernel.
///
/// Pure integer arithmetic (zero imports) verified live via `moon prove`
/// (Why3 + Z3 SMT). Proves milliradian pitch clamp (`[-1540, 1540]`),
/// pointer-lock spike delta clamp (`[-450, 450]`), FOV clamp (`[60, 100]`),
/// and composed look/sprint FOV transitions.

///|
/// Clamps camera pitch in milliradians into `[-1540, 1540]` (`+/- 1.54 rad`).
pub fn clamp_pitch_mrad(p : Int) -> Int where {
  proof_ensure: res => -1540 <= res &&
    res <= 1540 &&
    (if -1540 <= p && p <= 1540 { res == p } else { true }) &&
    (if p < -1540 { res == -1540 } else { true }) &&
    (if p > 1540 { res == 1540 } else { true }),
} {
  if p < -1540 {
    -1540
  } else if p > 1540 {
    1540
  } else {
    p
  }
}

///|
/// Clamps pointer-lock / drag pixel delta spikes into `[-450, 450]`
/// (`MAX_LOCKED_DELTA_PX = 450`).
pub fn clamp_delta(d : Int) -> Int where {
  proof_ensure: res => -450 <= res &&
    res <= 450 &&
    (if -450 <= d && d <= 450 { res == d } else { true }) &&
    (if d < -450 { res == -450 } else { true }) &&
    (if d > 450 { res == 450 } else { true }),
} {
  if d < -450 {
    -450
  } else if d > 450 {
    450
  } else {
    d
  }
}

///|
/// Clamps vertical field of view in degrees into `[60, 100]`.
pub fn clamp_fov_deg(fov : Int) -> Int where {
  proof_ensure: res => 60 <= res &&
    res <= 100 &&
    (if 60 <= fov && fov <= 100 { res == fov } else { true }) &&
    (if fov < 60 { res == 60 } else { true }) &&
    (if fov > 100 { res == 100 } else { true }),
} {
  if fov < 60 {
    60
  } else if fov > 100 {
    100
  } else {
    fov
  }
}

///|
/// Applies a spike-clamped pointer-lock vertical mouse delta to current pitch
/// (milliradians), preserving `[-1540, 1540]` with zero-delta identity.
pub fn apply_pitch_step_mrad(
  pitch_mrad : Int,
  raw_delta_px : Int,
  sens_mrad_per_px : Int,
  invert_y : Bool,
) -> Int where {
  proof_require: -1540 <= pitch_mrad &&
    pitch_mrad <= 1540 &&
    0 <= sens_mrad_per_px &&
    sens_mrad_per_px <= 10,
  proof_ensure: res => -1540 <= res &&
    res <= 1540 &&
    (if raw_delta_px == 0 || sens_mrad_per_px == 0 {
      res == pitch_mrad
    } else {
      true
    }),
} {
  let clamped_d = clamp_delta(raw_delta_px)
  let delta_mrad = clamped_d * sens_mrad_per_px
  let next_pitch = if invert_y {
    pitch_mrad + delta_mrad
  } else {
    pitch_mrad - delta_mrad
  }
  clamp_pitch_mrad(next_pitch)
}

///|
/// Computes effective FOV in degrees with the `+5` deg sprint boost clamped to
/// `[60, 100]`, preserving monotonic non-decrease under sprinting.
pub fn effective_fov_deg(base_fov : Int, sprinting : Bool) -> Int where {
  proof_require: 60 <= base_fov && base_fov <= 100,
  proof_ensure: res => 60 <= res &&
    res <= 100 &&
    res >= base_fov &&
    (if !sprinting { res == base_fov } else { res <= base_fov + 5 }),
} {
  if sprinting {
    clamp_fov_deg(base_fov + 5)
  } else {
    clamp_fov_deg(base_fov)
  }
}
