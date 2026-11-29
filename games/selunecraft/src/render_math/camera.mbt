///|
/// Camera constants mirrored verbatim from `games/selunecraft/web/main.js` and `webgl.js`.
pub const MAX_PITCH : Double = 1.54

///|
pub const DEFAULT_YAW : Double = 0.0

///|
pub const DEFAULT_PITCH : Double = -0.15

///|
pub const BASE_LOOK_SENSITIVITY : Double = 0.0020

///|
pub const BASE_DRAG_SENSITIVITY : Double = 0.0032

///|
/// Exponential smoothing rate in Hz (`~20 ms` settling, kills mouse polling micro-stutter).
pub const LOOK_SMOOTH_RATE : Double = 48.0

///|
/// Snap threshold in radians (`0.01 mrad`) once smoothed camera converges to target.
pub const LOOK_SNAP_EPS : Double = 1.0e-5

///|
/// Per-event pixel clamp for extreme hardware glitches without dropping fast flick turns.
pub const MAX_LOCKED_DELTA_PX : Double = 450.0

///|
/// Grace window in milliseconds after pointer lock acquisition to drop OS cursor-warp spikes.
pub const POINTER_LOCK_GRACE_MS : Double = 80.0

///|
/// Spike threshold in pixels during the 80 ms pointer-lock grace window.
pub const POINTER_LOCK_SPIKE_PX : Double = 180.0

///|
pub const DEFAULT_FOV_DEG : Double = 72.0

///|
pub const SPRINT_FOV_BOOST : Double = 5.0

///|
pub const SPRINT_FOV_SPEED_THRESHOLD : Double = 1.0

///|
pub const FOV_BLEND_RATE : Double = 10.0

///|
pub const BOB_SPEED_THRESHOLD : Double = 0.4

///|
pub const BOB_BLEND_RATE : Double = 10.0

///|
pub const BOB_MAX_HSPEED : Double = 9.5

///|
pub const BOB_PHASE_SCALE : Double = 1.95

///|
pub const BOB_AMP_X : Double = 0.022

///|
pub const BOB_AMP_Y : Double = 0.042

///|
pub const LANDING_TRIGGER_VY : Double = -2.2

///|
pub const LANDING_DIP_MAX : Double = -0.16

///|
pub const LANDING_DIP_SCALE : Double = -0.025

///|
pub const LANDING_DIP_MAX_SPEED : Double = 8.0

///|
pub const LANDING_DIP_DECAY_RATE : Double = 14.0

///|
pub const LANDING_DIP_EPS : Double = 0.0005

///|
pub const DEFAULT_NEAR : Double = 0.08

///|
pub const DEFAULT_FAR : Double = 220.0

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
/// Clamp a pitch angle to `[-MAX_PITCH, +MAX_PITCH]` (`±1.54 rad`).
pub fn clamp_pitch(pitch : Double) -> Double {
  if !is_finite(pitch) {
    return DEFAULT_PITCH
  }
  clamp_double(pitch, -MAX_PITCH, MAX_PITCH)
}

///|
/// 64-bit IEEE FPS camera controller owning unquantized look smoothing,
/// pointer-lock spike protection, delta & pitch clamping, sprint FOV blending,
/// walk view-bobbing, and landing impact dip.
pub(all) struct CameraController {
  mut yaw : Double
  mut pitch : Double
  mut target_yaw : Double
  mut target_pitch : Double
  mut base_fov_deg : Double
  mut current_fov_deg : Double
  mut bob_phase : Double
  mut bob_blend : Double
  mut bob_x : Double
  mut bob_y : Double
  mut landing_dip : Double
  mut prev_on_ground : Bool
  mut drop_next_locked_move : Bool
  mut pointer_lock_grace_until_ms : Double
}

///|
/// Complete camera matrices and frustum computed for a single frame.
pub(all) struct CameraMatrices {
  eye_x : Double
  eye_y : Double
  eye_z : Double
  proj : Mat4
  view : Mat4
  view_proj : Mat4
  inv_view_proj : Mat4
  frustum : Frustum
}

///|
/// Create a new `CameraController` at SelûneCraft defaults (`yaw = 0.0`,
/// `pitch = -0.15`, `fov = 72.0 deg`).
pub fn CameraController::new(
  yaw~ : Double = DEFAULT_YAW,
  pitch~ : Double = DEFAULT_PITCH,
  base_fov_deg~ : Double = DEFAULT_FOV_DEG,
) -> CameraController {
  let ny = if is_finite(yaw) { yaw } else { DEFAULT_YAW }
  let np = clamp_pitch(pitch)
  let fov = if is_finite(base_fov_deg) {
    clamp_double(base_fov_deg, 30.0, 120.0)
  } else {
    DEFAULT_FOV_DEG
  }
  {
    yaw: ny,
    pitch: np,
    target_yaw: ny,
    target_pitch: np,
    base_fov_deg: fov,
    current_fov_deg: fov,
    bob_phase: 0.0,
    bob_blend: 0.0,
    bob_x: 0.0,
    bob_y: 0.0,
    landing_dip: 0.0,
    prev_on_ground: true,
    drop_next_locked_move: false,
    pointer_lock_grace_until_ms: 0.0,
  }
}

///|
/// Snap both current and target angles cleanly (used on world load, teleport, respawn).
/// Mirrors `setCameraAngles(nextYaw, nextPitch)` in `web/main.js`.
pub fn CameraController::set_angles(
  self : CameraController,
  next_yaw : Double,
  next_pitch : Double,
) -> Unit {
  let ny = if is_finite(next_yaw) { next_yaw } else { DEFAULT_YAW }
  let np = clamp_pitch(next_pitch)
  self.yaw = ny
  self.pitch = np
  self.target_yaw = ny
  self.target_pitch = np
}

///|
/// Update base FOV setting in degrees (`[30, 120]`).
pub fn CameraController::set_base_fov(
  self : CameraController,
  fov_deg : Double,
) -> Unit {
  if !is_finite(fov_deg) {
    return
  }
  self.base_fov_deg = clamp_double(fov_deg, 30.0, 120.0)
}

///|
/// Arm the 80 ms pointer-lock spike guard and drop the first post-lock move event.
/// Mirrors `pointerlockchange` acquisition handling in `web/main.js`.
pub fn CameraController::on_pointer_lock_acquired(
  self : CameraController,
  now_ms : Double,
) -> Unit {
  self.drop_next_locked_move = true
  self.pointer_lock_grace_until_ms = if is_finite(now_ms) {
    now_ms + POINTER_LOCK_GRACE_MS
  } else {
    POINTER_LOCK_GRACE_MS
  }
}

///|
/// Clear pointer-lock spike guard state when pointer lock is released.
pub fn CameraController::on_pointer_lock_released(
  self : CameraController,
) -> Unit {
  self.drop_next_locked_move = false
  self.pointer_lock_grace_until_ms = 0.0
}

///|
/// Apply a raw pointer-locked `mousemove` delta `(raw_x, raw_y)` at timestamp `now_ms`.
/// Enforces:
/// 1. First post-lock move drop (`drop_next_locked_move`),
/// 2. 80 ms grace-window OS warp spike rejection (`|raw| > 180px`),
/// 3. `±450px` per-event clamp (`MAX_LOCKED_DELTA_PX`),
/// 4. `±1.54 rad` target pitch clamp (`MAX_PITCH`).
/// Returns `true` if the delta updated target angles, `false` if dropped/ignored.
pub fn CameraController::apply_locked_mouse_delta(
  self : CameraController,
  raw_x : Double,
  raw_y : Double,
  now_ms : Double,
  sensitivity : Double,
  invert_y : Bool,
) -> Bool {
  if !is_finite(raw_x) ||
    !is_finite(raw_y) ||
    !is_finite(now_ms) ||
    !is_finite(sensitivity) {
    return false
  }
  if self.drop_next_locked_move {
    self.drop_next_locked_move = false
    return false
  }
  if raw_x == 0.0 && raw_y == 0.0 {
    return false
  }
  if now_ms < self.pointer_lock_grace_until_ms &&
    (raw_x.abs() > POINTER_LOCK_SPIKE_PX || raw_y.abs() > POINTER_LOCK_SPIKE_PX) {
    return false
  }
  let mx = clamp_double(raw_x, -MAX_LOCKED_DELTA_PX, MAX_LOCKED_DELTA_PX)
  let my = clamp_double(raw_y, -MAX_LOCKED_DELTA_PX, MAX_LOCKED_DELTA_PX)
  let y_sign = if invert_y { -1.0 } else { 1.0 }
  let sens = BASE_LOOK_SENSITIVITY * sensitivity
  self.target_yaw = self.target_yaw - mx * sens
  self.target_pitch = clamp_pitch(self.target_pitch - my * sens * y_sign)
  true
}

///|
/// Apply unlocked drag-look delta `(dx, dy)` using `BASE_DRAG_SENSITIVITY` and `±450px` clamp.
pub fn CameraController::apply_drag_delta(
  self : CameraController,
  dx : Double,
  dy : Double,
  sensitivity : Double,
  invert_y : Bool,
) -> Bool {
  if !is_finite(dx) || !is_finite(dy) || !is_finite(sensitivity) {
    return false
  }
  if dx == 0.0 && dy == 0.0 {
    return false
  }
  let cx = clamp_double(dx, -MAX_LOCKED_DELTA_PX, MAX_LOCKED_DELTA_PX)
  let cy = clamp_double(dy, -MAX_LOCKED_DELTA_PX, MAX_LOCKED_DELTA_PX)
  let y_sign = if invert_y { -1.0 } else { 1.0 }
  let sens = BASE_DRAG_SENSITIVITY * sensitivity
  self.target_yaw = self.target_yaw - cx * sens
  self.target_pitch = clamp_pitch(self.target_pitch - cy * sens * y_sign)
  true
}

///|
/// Add direct radian deltas to `target_yaw` / `target_pitch` (clamping pitch to `±1.54 rad`).
pub fn CameraController::add_look_radians(
  self : CameraController,
  dyaw : Double,
  dpitch : Double,
) -> Unit {
  if is_finite(dyaw) {
    self.target_yaw = self.target_yaw + dyaw
  }
  if is_finite(dpitch) {
    self.target_pitch = clamp_pitch(self.target_pitch + dpitch)
  }
}

///|
/// Advance frame-rate-independent 48 Hz exponential look smoothing in 64-bit IEEE precision.
/// Mirrors `web/main.js` lines 1649–1653.
pub fn CameraController::step_look(
  self : CameraController,
  dt_sec : Double,
) -> Unit {
  if !is_finite(dt_sec) || dt_sec <= 0.0 {
    return
  }
  let look_alpha = 1.0 - @math.exp(-LOOK_SMOOTH_RATE * dt_sec)
  let dyaw = self.target_yaw - self.yaw
  let dpitch = self.target_pitch - self.pitch
  self.yaw = if dyaw.abs() < LOOK_SNAP_EPS {
    self.target_yaw
  } else {
    self.yaw + dyaw * look_alpha
  }
  let next_pitch = if dpitch.abs() < LOOK_SNAP_EPS {
    self.target_pitch
  } else {
    self.pitch + dpitch * look_alpha
  }
  self.pitch = clamp_pitch(next_pitch)
}

///|
/// Trigger a landing camera dip directly from vertical impact velocity `est_vy` (`< -2.2`).
pub fn CameraController::trigger_landing_dip(
  self : CameraController,
  est_vy : Double,
) -> Unit {
  if !is_finite(est_vy) || est_vy >= LANDING_TRIGGER_VY {
    return
  }
  let speed = est_vy.abs()
  let clamped_speed = if speed < LANDING_DIP_MAX_SPEED {
    speed
  } else {
    LANDING_DIP_MAX_SPEED
  }
  let dip = LANDING_DIP_SCALE * clamped_speed
  self.landing_dip = if dip > LANDING_DIP_MAX { dip } else { LANDING_DIP_MAX }
}

///|
/// Advance landing dip, view bobbing (`bob_x`, `bob_y`), and sprint FOV blend (`+5 deg`).
/// Mirrors `web/main.js` lines 1714–1734 and 1770–1771.
pub fn CameraController::step_motion(
  self : CameraController,
  dt_sec : Double,
  can_move : Bool,
  on_ground : Bool,
  flying : Bool,
  in_water : Bool,
  sprinting : Bool,
  h_speed : Double,
  est_vy : Double,
) -> Unit {
  if !is_finite(dt_sec) || dt_sec <= 0.0 {
    return
  }
  let safe_h_speed = if is_finite(h_speed) && h_speed > 0.0 {
    h_speed
  } else {
    0.0
  }
  let safe_vy = if is_finite(est_vy) { est_vy } else { 0.0 }

  if !self.prev_on_ground &&
    on_ground &&
    !flying &&
    !in_water &&
    safe_vy < LANDING_TRIGGER_VY {
    self.trigger_landing_dip(safe_vy)
  }
  self.landing_dip = self.landing_dip *
    @math.exp(-LANDING_DIP_DECAY_RATE * dt_sec)
  if self.landing_dip.abs() < LANDING_DIP_EPS {
    self.landing_dip = 0.0
  }

  let moving_on_ground = can_move &&
    on_ground &&
    !flying &&
    safe_h_speed > BOB_SPEED_THRESHOLD
  let bob_target = if moving_on_ground { 1.0 } else { 0.0 }
  let bob_alpha = clamp_double(dt_sec * BOB_BLEND_RATE, 0.0, 1.0)
  self.bob_blend = self.bob_blend + (bob_target - self.bob_blend) * bob_alpha
  if moving_on_ground {
    let capped_speed = if safe_h_speed < BOB_MAX_HSPEED {
      safe_h_speed
    } else {
      BOB_MAX_HSPEED
    }
    self.bob_phase = self.bob_phase + dt_sec * capped_speed * BOB_PHASE_SCALE
  }
  self.bob_x = @math.cos(self.bob_phase) * BOB_AMP_X * self.bob_blend
  self.bob_y = @math.sin(self.bob_phase * 2.0) * BOB_AMP_Y * self.bob_blend

  let sprinting_now = can_move &&
    !flying &&
    sprinting &&
    safe_h_speed > SPRINT_FOV_SPEED_THRESHOLD
  let target_fov = self.base_fov_deg +
    (if sprinting_now { SPRINT_FOV_BOOST } else { 0.0 })
  let fov_alpha = clamp_double(dt_sec * FOV_BLEND_RATE, 0.0, 1.0)
  self.current_fov_deg = self.current_fov_deg +
    (target_fov - self.current_fov_deg) * fov_alpha

  self.prev_on_ground = on_ground
}

///|
/// Convenience single-frame update: look smoothing followed by motion juice.
pub fn CameraController::step(
  self : CameraController,
  dt_sec : Double,
  can_move : Bool,
  on_ground : Bool,
  flying : Bool,
  in_water : Bool,
  sprinting : Bool,
  h_speed : Double,
  est_vy : Double,
) -> Unit {
  self.step_look(dt_sec)
  self.step_motion(
    dt_sec, can_move, on_ground, flying, in_water, sprinting, h_speed, est_vy,
  )
}

///|
/// Unit forward vector of the smoothed camera.
pub fn CameraController::forward(
  self : CameraController,
) -> (Double, Double, Double) {
  look_forward(self.yaw, self.pitch)
}

///|
/// Horizontal camera right vector of the smoothed camera.
pub fn CameraController::right(
  self : CameraController,
) -> (Double, Double, Double) {
  look_right(self.yaw)
}

///|
/// Compute world-space camera eye position including lateral bob, vertical bob, and landing dip.
/// Mirrors `web/webgl.js` lines 1420–1426.
pub fn CameraController::eye_position(
  self : CameraController,
  player_x : Double,
  player_eye_y : Double,
  player_z : Double,
) -> (Double, Double, Double) {
  let (rx, _ry, rz) = look_right(self.yaw)
  (
    player_x + rx * self.bob_x,
    player_eye_y + self.bob_y + self.landing_dip,
    player_z + rz * self.bob_x,
  )
}

///|
/// Build `proj`, `view`, `view_proj`, `inv_view_proj`, and Gribb–Hartmann `frustum`
/// from the smoothed camera state and player position.
pub fn CameraController::build_matrices(
  self : CameraController,
  player_x : Double,
  player_eye_y : Double,
  player_z : Double,
  aspect : Double,
  near~ : Double = DEFAULT_NEAR,
  far~ : Double = DEFAULT_FAR,
) -> CameraMatrices {
  let (eye_x, eye_y, eye_z) = self.eye_position(
    player_x, player_eye_y, player_z,
  )
  let proj = Mat4::perspective(
    deg_to_rad(self.current_fov_deg),
    aspect,
    near,
    far,
  )
  let view = Mat4::look_at_fps(eye_x, eye_y, eye_z, self.yaw, self.pitch)
  let view_proj = proj.mul(view)
  let inv_view_proj = view_proj.invert()
  let frustum = Frustum::from_view_proj(view_proj)
  { eye_x, eye_y, eye_z, proj, view, view_proj, inv_view_proj, frustum, }
}
