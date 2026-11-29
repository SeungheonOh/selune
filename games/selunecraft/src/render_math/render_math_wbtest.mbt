///|
fn approx(a : Double, b : Double, eps : Double) -> Bool {
  (a - b).abs() <= eps
}

///|
fn mat4_approx(a : Mat4, b : Mat4, eps : Double) -> Bool {
  for i in 0..<16 {
    if (a.get(i) - b.get(i)).abs() > eps {
      return false
    }
  }
  true
}

///|
test "Mat4::identity, mul, pack_f32, and invert preserve column-major algebra" {
  let id = Mat4::identity()
  for r in 0..<4 {
    for c in 0..<4 {
      let expected = if r == c { 1.0 } else { 0.0 }
      assert_eq(id.at(r, c), expected)
    }
  }

  let m = Mat4::trs(3.5, -2.0, 11.25, 0.2, -0.7, 0.35, 1.5, 2.0, 0.75)
  assert_true(mat4_approx(id.mul(m), m, 1.0e-12))
  assert_true(mat4_approx(m.mul(id), m, 1.0e-12))

  let inv = m.invert()
  assert_true(mat4_approx(m.mul(inv), id, 1.0e-11))
  assert_true(mat4_approx(inv.mul(m), id, 1.0e-11))

  // Singular matrix returns None from try_invert and zero matrix from invert
  assert_true(Mat4::zero().try_invert() is None)
  assert_true(mat4_approx(Mat4::zero().invert(), Mat4::zero(), 0.0))

  // pack_f32 and pack_f32_into match column-major f32 layout
  let f32 = m.pack_f32()
  assert_eq(f32.length(), 16)
  for i in 0..<16 {
    let diff = (f32[i].to_double() - m.get(i)).abs()
    assert_true(diff < 1.0e-5)
  }
  let packed = FixedArray::make(32, 0.0F)
  m.pack_f32_into(packed, 16)
  for i in 0..<16 {
    assert_eq(packed[16 + i], f32[i])
  }
}

///|
test "Mat4::perspective matches WebGL2 [-1, 1] clip conventions" {
  let fovy = deg_to_rad(90.0)
  let aspect = 16.0 / 9.0
  let near = 0.08
  let far = 220.0
  let proj = Mat4::perspective(fovy, aspect, near, far)

  // Near plane center (0, 0, -near) maps to NDC (0, 0, -1)
  let (nx, ny, nz, nw) = proj.project_point(0.0, 0.0, -near)
  assert_true(approx(nx, 0.0, 1.0e-12))
  assert_true(approx(ny, 0.0, 1.0e-12))
  assert_true(approx(nz, -1.0, 1.0e-12))
  assert_true(approx(nw, near, 1.0e-12))

  // Far plane center (0, 0, -far) maps to NDC (0, 0, +1)
  let (fx, fy, fz, fw) = proj.project_point(0.0, 0.0, -far)
  assert_true(approx(fx, 0.0, 1.0e-12))
  assert_true(approx(fy, 0.0, 1.0e-12))
  assert_true(approx(fz, 1.0, 1.0e-12))
  assert_true(approx(fw, far, 1.0e-12))

  // 90° vertical FOV at z = -10: top edge y = +10 -> ndc_y = +1; right edge x = +10*aspect -> ndc_x = +1
  let (rx, ry, rz, rw) = proj.project_point(10.0 * aspect, 10.0, -10.0)
  assert_true(approx(rx, 1.0, 1.0e-12))
  assert_true(approx(ry, 1.0, 1.0e-12))
  assert_true(rz > -1.0 && rz < 1.0)
  assert_true(approx(rw, 10.0, 1.0e-12))

  // Midpoint in camera space maps strictly inside (-1, 1)
  let (_, _, mz, _) = proj.project_point(0.0, 0.0, -10.0)
  assert_true(mz > -1.0 && mz < 1.0)

  // Degenerate or NaN perspective inputs safely fall back to identity
  let nan = 0.0 / 0.0
  assert_true(
    mat4_approx(
      Mat4::perspective(nan, aspect, near, far),
      Mat4::identity(),
      0.0,
    ),
  )
  assert_true(
    mat4_approx(Mat4::perspective(fovy, 0.0, near, far), Mat4::identity(), 0.0),
  )
  assert_true(
    mat4_approx(
      Mat4::perspective(fovy, aspect, far, near),
      Mat4::identity(),
      0.0,
    ),
  )
}

///|
test "Mat4::look_at_fps matches Mat4::look_at and SeluneCraft FPS basis" {
  let angles : FixedArray[(Double, Double)] = [
    (0.0, 0.0),
    (0.0, -0.15),
    (0.75, 0.42),
    (-1.9, -1.2),
    (3.141592653589793, 1.54),
    (-2.35, -1.54),
  ]
  for pair in angles {
    let (yaw, pitch) = pair
    let eye_x = 56.5
    let eye_y = 21.52
    let eye_z = 56.5
    let (fx, fy, fz) = look_forward(yaw, pitch)
    let fps = Mat4::look_at_fps(eye_x, eye_y, eye_z, yaw, pitch)
    let gen = Mat4::look_at(
      eye_x,
      eye_y,
      eye_z,
      eye_x + fx,
      eye_y + fy,
      eye_z + fz,
      0.0,
      1.0,
      0.0,
    )
    // Near ±1.54 rad, eye - (eye + f) in general look_at loses ~1e-11 precision
    // when dividing by cos(1.54) ≈ 0.0308 and scaling by eye coordinates (~56.5).
    assert_true(mat4_approx(fps, gen, 1.0e-10))

    // At the origin (no eye subtraction cancellation), fps and look_at agree to 1e-14
    let fps0 = Mat4::look_at_fps(0.0, 0.0, 0.0, yaw, pitch)
    let gen0 = Mat4::look_at(0.0, 0.0, 0.0, fx, fy, fz, 0.0, 1.0, 0.0)
    assert_true(mat4_approx(fps0, gen0, 1.0e-14))

    // Rotation rows of look_at_fps are strictly orthonormal (R * R^T = I)
    for r1 in 0..<3 {
      for r2 in 0..<3 {
        let dot = fps.at(r1, 0) * fps.at(r2, 0) +
          fps.at(r1, 1) * fps.at(r2, 1) +
          fps.at(r1, 2) * fps.at(r2, 2)
        let expected = if r1 == r2 { 1.0 } else { 0.0 }
        assert_true(approx(dot, expected, 1.0e-14))
      }
    }

    // Eye maps to camera origin (0, 0, 0, 1)
    let (ox, oy, oz, ow) = fps.transform_vec4(eye_x, eye_y, eye_z, 1.0)
    assert_true(approx(ox, 0.0, 1.0e-11))
    assert_true(approx(oy, 0.0, 1.0e-11))
    assert_true(approx(oz, 0.0, 1.0e-11))
    assert_true(approx(ow, 1.0, 1.0e-12))

    // Point 10 units ahead along look_forward maps to (0, 0, -10, 1)
    let (tx, ty, tz, _) = fps.transform_vec4(
      eye_x + fx * 10.0,
      eye_y + fy * 10.0,
      eye_z + fz * 10.0,
      1.0,
    )
    assert_true(approx(tx, 0.0, 1.0e-11))
    assert_true(approx(ty, 0.0, 1.0e-11))
    assert_true(approx(tz, -10.0, 1.0e-11))
  }

  // At yaw = 0, pitch = 0, world point to the right (-X) projects to +NDC X
  let proj = Mat4::perspective(deg_to_rad(72.0), 16.0 / 9.0, 0.08, 220.0)
  let view = Mat4::look_at_fps(0.0, 0.0, 0.0, 0.0, 0.0)
  let vp = proj.mul(view)
  let (ndc_x, ndc_y, ndc_z, cw) = vp.project_point(-2.0, 1.0, 10.0)
  assert_true(cw > 0.0)
  assert_true(ndc_x > 0.0 && ndc_x < 1.0)
  assert_true(ndc_y > 0.0 && ndc_y < 1.0)
  assert_true(ndc_z > -1.0 && ndc_z < 1.0)
}

///|
test "Frustum Gribb-Hartmann extraction culls behind/side/far and keeps in-front & straddling AABBs" {
  // Camera at (56, 20, 56) looking along +Z (yaw = 0, pitch = 0), FOV 72°, near 0.08, far 120
  let proj = Mat4::perspective(deg_to_rad(72.0), 16.0 / 9.0, 0.08, 120.0)
  let view = Mat4::look_at_fps(56.0, 20.0, 56.0, 0.0, 0.0)
  let vp = proj.mul(view)
  let frustum = Frustum::from_view_proj(vp)
  assert_true(frustum.valid)

  // All 6 extracted plane normals must be unit-length
  for p in frustum.planes() {
    let nlen = (p.a * p.a + p.b * p.b + p.c * p.c).sqrt()
    assert_true(approx(nlen, 1.0, 1.0e-12))
  }

  // Chunk directly ahead (z in [64, 80]) is visible
  assert_true(aabb_visible(frustum, 48.0, 0.0, 64.0, 64.0, 48.0, 80.0))
  assert_true(chunk_visible(frustum, 3, 4, 0.0, 48.0))

  // Chunk strictly behind camera (z in [20, 40] < 56) is culled
  assert_false(aabb_visible(frustum, 48.0, 0.0, 20.0, 64.0, 48.0, 40.0))
  assert_false(chunk_visible(frustum, 3, 1, 0.0, 48.0))

  // Chunk strictly beyond far plane (z in [180, 196], eye at 56 + 120 = 176) is culled
  assert_false(aabb_visible(frustum, 48.0, 0.0, 180.0, 64.0, 48.0, 196.0))

  // Chunk far to the left (+X when facing +Z) and right (-X) outside horizontal FOV are culled
  assert_false(aabb_visible(frustum, 120.0, 15.0, 66.0, 136.0, 25.0, 74.0))
  assert_false(aabb_visible(frustum, -24.0, 15.0, 66.0, -8.0, 25.0, 74.0))

  // Chunk far above and far below vertical FOV are culled
  assert_false(aabb_visible(frustum, 52.0, 80.0, 64.0, 60.0, 96.0, 72.0))
  assert_false(aabb_visible(frustum, 52.0, -60.0, 64.0, 60.0, -44.0, 72.0))

  // Chunk straddling camera position (contains eye) is visible
  assert_true(aabb_visible(frustum, 48.0, 0.0, 48.0, 64.0, 48.0, 64.0))

  // Chunk straddling the far plane (z = 176) is conservatively visible
  assert_true(aabb_visible(frustum, 50.0, 16.0, 170.0, 62.0, 24.0, 186.0))

  // Inverted min/max bounds still work cleanly
  assert_true(aabb_visible(frustum, 64.0, 48.0, 80.0, 48.0, 0.0, 64.0))
  assert_false(aabb_visible(frustum, 64.0, 48.0, 40.0, 48.0, 0.0, 20.0))

  // Rotating 180° (yaw = PI) swaps front and behind visibility
  let vp_back = proj.mul(Mat4::look_at_fps(56.0, 20.0, 56.0, @math.PI, 0.0))
  let frustum_back = Frustum::from_view_proj(vp_back)
  assert_true(frustum_back.valid)
  assert_false(aabb_visible(frustum_back, 48.0, 0.0, 64.0, 64.0, 48.0, 80.0))
  assert_true(aabb_visible(frustum_back, 48.0, 0.0, 20.0, 64.0, 48.0, 40.0))

  // Point & sphere visibility agree
  assert_true(frustum.point_visible(56.0, 20.0, 76.0))
  assert_false(frustum.point_visible(56.0, 20.0, 40.0))
  assert_true(frustum.sphere_visible(56.0, 20.0, 177.5, 2.0))
  assert_false(frustum.sphere_visible(56.0, 20.0, 180.0, 2.0))
}

///|
test "Frustum culling is strictly NaN-safe on corrupt AABBs, planes, and matrices" {
  let nan = 0.0 / 0.0
  let inf = 1.0 / 0.0
  let proj = Mat4::perspective(deg_to_rad(72.0), 16.0 / 9.0, 0.08, 220.0)
  let vp = proj.mul(Mat4::look_at_fps(0.0, 0.0, 0.0, 0.0, 0.0))
  let frustum = Frustum::from_view_proj(vp)

  // NaN in any AABB bound must return false (never NaN-comparison fallthrough to true)
  assert_false(aabb_visible(frustum, nan, 0.0, 10.0, 1.0, 1.0, 11.0))
  assert_false(aabb_visible(frustum, 0.0, nan, 10.0, 1.0, 1.0, 11.0))
  assert_false(aabb_visible(frustum, 0.0, 0.0, nan, 1.0, 1.0, 11.0))
  assert_false(aabb_visible(frustum, 0.0, 0.0, 10.0, nan, 1.0, 11.0))
  assert_false(aabb_visible(frustum, 0.0, 0.0, 10.0, 1.0, nan, 11.0))
  assert_false(aabb_visible(frustum, 0.0, 0.0, 10.0, 1.0, 1.0, nan))
  assert_false(frustum.sphere_visible(0.0, 0.0, 10.0, nan))
  assert_false(frustum.sphere_visible(nan, 0.0, 10.0, 1.0))

  // NaN or Inf in view_proj yields valid = false and safely rejects AABBs
  let raw_nan = FixedArray::make(16, 0.0)
  for i in 0..<16 {
    raw_nan[i] = vp.get(i)
  }
  raw_nan[0] = nan
  let frustum_nan = Frustum::from_view_proj(Mat4::from_raw(raw_nan))
  assert_false(frustum_nan.valid)
  assert_false(aabb_visible(frustum_nan, -1.0, -1.0, 5.0, 1.0, 1.0, 15.0))

  let raw_inf = FixedArray::make(16, 0.0)
  for i in 0..<16 {
    raw_inf[i] = vp.get(i)
  }
  raw_inf[14] = inf
  let frustum_inf = Frustum::from_view_proj(Mat4::from_raw(raw_inf))
  assert_false(frustum_inf.valid)
  assert_false(aabb_visible(frustum_inf, -1.0, -1.0, 5.0, 1.0, 1.0, 15.0))

  // Zero matrix is invalid and rejects cleanly
  let frustum_zero = Frustum::from_view_proj(Mat4::zero())
  assert_false(frustum_zero.valid)
  assert_false(aabb_visible(frustum_zero, -1.0, -1.0, 5.0, 1.0, 1.0, 15.0))

  // Hand-built Frustum with NaN inside a plane despite valid = true still fails closed
  let poisoned : Frustum = {
    ..frustum,
    near: { a: nan, b: 0.0, c: 1.0, d: 0.0, },
  }
  assert_false(aabb_visible(poisoned, -1.0, -1.0, 5.0, 1.0, 1.0, 15.0))
  assert_false(poisoned.sphere_visible(0.0, 0.0, 10.0, 1.0))
}

///|
test "CameraController 64-bit 48 Hz exponential look smoothing preserves sub-milliradian precision" {
  let cam = CameraController::new(yaw=0.0, pitch=0.0)
  // Inject a sub-milliradian target step (0.4 mrad yaw, -0.3 mrad pitch)
  cam.add_look_radians(0.0004, -0.0003)
  assert_true(approx(cam.target_yaw, 0.0004, 1.0e-15))
  assert_true(approx(cam.target_pitch, -0.0003, 1.0e-15))

  // After one 60 Hz frame (dt = 1/60), alpha = 1 - exp(-48 / 60) = 1 - exp(-0.8)
  let dt = 1.0 / 60.0
  let expected_alpha = 1.0 - @math.exp(-LOOK_SMOOTH_RATE * dt)
  cam.step_look(dt)
  assert_true(approx(cam.yaw, 0.0004 * expected_alpha, 1.0e-15))
  assert_true(approx(cam.pitch, -0.0003 * expected_alpha, 1.0e-15))
  // Strictly between 0 and target (smooth, not quantized to 1e-3 steps)
  assert_true(cam.yaw > 0.0002 && cam.yaw < 0.0003)

  // Verify frame-rate independence: two 120 Hz steps match one 60 Hz step
  let cam_a = CameraController::new(yaw=0.0, pitch=0.0)
  let cam_b = CameraController::new(yaw=0.0, pitch=0.0)
  cam_a.add_look_radians(0.5, 0.25)
  cam_b.add_look_radians(0.5, 0.25)
  cam_a.step_look(1.0 / 60.0)
  cam_b.step_look(1.0 / 120.0)
  cam_b.step_look(1.0 / 120.0)
  assert_true(approx(cam_a.yaw, cam_b.yaw, 1.0e-12))
  assert_true(approx(cam_a.pitch, cam_b.pitch, 1.0e-12))

  // After 10 frames (~167 ms), sub-milliradian delta converges and snaps cleanly to exact target
  for _i in 0..<10 {
    cam.step_look(dt)
  }
  assert_eq(cam.yaw, cam.target_yaw)
  assert_eq(cam.pitch, cam.target_pitch)
}

///|
test "CameraController pointer-lock 80 ms spike guard, 450px clamp, and ±1.54 rad pitch clamp" {
  let cam = CameraController::new(yaw=0.0, pitch=0.0)

  // Acquire pointer lock at t = 1000 ms
  cam.on_pointer_lock_acquired(1000.0)

  // 1. Very first locked move event is always dropped (drop_next_locked_move)
  assert_false(cam.apply_locked_mouse_delta(12.0, -4.0, 1005.0, 1.0, false))
  assert_eq(cam.target_yaw, 0.0)
  assert_eq(cam.target_pitch, 0.0)

  // 2. Inside 80 ms grace window (t = 1040 ms < 1080 ms), warp spike > 180px is rejected
  assert_false(cam.apply_locked_mouse_delta(320.0, 0.0, 1040.0, 1.0, false))
  assert_false(cam.apply_locked_mouse_delta(0.0, -250.0, 1079.9, 1.0, false))
  assert_eq(cam.target_yaw, 0.0)
  assert_eq(cam.target_pitch, 0.0)

  // 3. Normal small motion inside grace window (<= 180px) is accepted smoothly
  assert_true(cam.apply_locked_mouse_delta(50.0, 20.0, 1050.0, 1.0, false))
  assert_true(approx(cam.target_yaw, -50.0 * BASE_LOOK_SENSITIVITY, 1.0e-12))
  assert_true(approx(cam.target_pitch, -20.0 * BASE_LOOK_SENSITIVITY, 1.0e-12))

  // 4. After 80 ms grace window (t = 1080 ms), extreme glitch > 450px is clamped to ±450px
  let yaw_before = cam.target_yaw
  assert_true(cam.apply_locked_mouse_delta(1200.0, 0.0, 1080.0, 1.0, false))
  assert_true(
    approx(
      cam.target_yaw,
      yaw_before - MAX_LOCKED_DELTA_PX * BASE_LOOK_SENSITIVITY,
      1.0e-12,
    ),
  )

  // Negative glitch clamps to -450px
  let yaw_before_neg = cam.target_yaw
  assert_true(cam.apply_locked_mouse_delta(-999.0, 0.0, 1100.0, 1.0, false))
  assert_true(
    approx(
      cam.target_yaw,
      yaw_before_neg + MAX_LOCKED_DELTA_PX * BASE_LOOK_SENSITIVITY,
      1.0e-12,
    ),
  )

  // 5. Pitch clamping strictly holds within [-1.54, +1.54] rad regardless of sensitivity or invertY
  for _i in 0..<20 {
    let _ = cam.apply_locked_mouse_delta(0.0, -450.0, 1200.0, 2.0, false)
  }
  assert_eq(cam.target_pitch, MAX_PITCH)
  cam.step_look(1.0)
  assert_true(cam.pitch <= MAX_PITCH && cam.pitch >= -MAX_PITCH)

  for _i in 0..<40 {
    let _ = cam.apply_locked_mouse_delta(0.0, 450.0, 1250.0, 2.0, false)
  }
  assert_eq(cam.target_pitch, -MAX_PITCH)
  cam.step_look(1.0)
  assert_eq(cam.pitch, -MAX_PITCH)

  // invert_y flips vertical look direction
  cam.set_angles(0.0, 0.0)
  assert_true(cam.apply_locked_mouse_delta(0.0, 100.0, 1300.0, 1.0, true))
  assert_true(approx(cam.target_pitch, 100.0 * BASE_LOOK_SENSITIVITY, 1.0e-12))

  // NaN input is rejected without corrupting state
  let nan = 0.0 / 0.0
  assert_false(cam.apply_locked_mouse_delta(nan, 0.0, 1400.0, 1.0, false))
  assert_true(approx(cam.target_pitch, 100.0 * BASE_LOOK_SENSITIVITY, 1.0e-12))

  // set_angles clamps out-of-range pitch
  cam.set_angles(1.25, 3.0)
  assert_eq(cam.yaw, 1.25)
  assert_eq(cam.pitch, MAX_PITCH)
  assert_eq(cam.target_pitch, MAX_PITCH)
}

///|
test "CameraController sprint FOV blend (+5 deg), view bobbing, landing dip, and matrices" {
  let cam = CameraController::new(yaw=0.0, pitch=0.0, base_fov_deg=72.0)

  // Sprint on ground at h_speed = 7.0 -> FOV blends smoothly toward 77.0 deg (+5 deg)
  for _i in 0..<60 {
    cam.step(1.0 / 60.0, true, true, false, false, true, 7.0, 0.0)
  }
  assert_true(approx(cam.current_fov_deg, 77.0, 0.05))
  // Bobbing active while moving on ground and bounded by exact amplitudes
  assert_true(cam.bob_blend > 0.99)
  assert_true(cam.bob_x.abs() <= BOB_AMP_X + 1.0e-12)
  assert_true(cam.bob_y.abs() <= BOB_AMP_Y + 1.0e-12)
  assert_true(cam.bob_phase > 1.0)

  // Stop moving & stop sprinting -> FOV blends back to 72.0 deg and bob fades out
  for _i in 0..<60 {
    cam.step(1.0 / 60.0, true, true, false, false, false, 0.0, 0.0)
  }
  assert_true(approx(cam.current_fov_deg, 72.0, 0.05))
  assert_true(cam.bob_blend < 0.01)
  assert_true(cam.bob_x.abs() < 0.001)
  assert_true(cam.bob_y.abs() < 0.001)

  // Airborne -> hard landing triggers capped landing dip (-0.16 max) that decays to 0
  cam.step(1.0 / 60.0, true, false, false, false, false, 0.0, -9.0)
  assert_eq(cam.landing_dip, 0.0)
  cam.step(1.0 / 60.0, true, true, false, false, false, 0.0, -9.0)
  // Triggered at -0.16, decayed by exp(-14 / 60) in the same tick
  let expected_first = LANDING_DIP_MAX *
    @math.exp(-LANDING_DIP_DECAY_RATE / 60.0)
  assert_true(approx(cam.landing_dip, expected_first, 1.0e-12))

  // Eye position reflects landing dip immediately
  let (ex, ey, ez) = cam.eye_position(56.5, 21.52, 56.5)
  assert_true(approx(ex, 56.5, 0.002))
  assert_true(ey < 21.52)
  assert_true(approx(ez, 56.5, 0.002))

  // After 1 second on ground, landing dip settles to exact 0.0
  for _i in 0..<60 {
    cam.step(1.0 / 60.0, true, true, false, false, false, 0.0, 0.0)
  }
  assert_eq(cam.landing_dip, 0.0)

  // build_matrices produces consistent view_proj, inv_view_proj, and frustum
  let mats = cam.build_matrices(56.5, 21.52, 56.5, 16.0 / 9.0)
  assert_true(mats.frustum.valid)
  assert_true(
    mat4_approx(
      mats.view_proj.mul(mats.inv_view_proj),
      Mat4::identity(),
      1.0e-9,
    ),
  )
  assert_true(aabb_visible(mats.frustum, 50.0, 16.0, 68.0, 62.0, 26.0, 80.0))
  assert_false(aabb_visible(mats.frustum, 50.0, 16.0, 20.0, 62.0, 26.0, 36.0))
}

///|
test "CameraController drag look, water/flying landing suppression, and base FOV clamps" {
  let cam = CameraController::new(yaw=0.0, pitch=0.0, base_fov_deg=72.0)

  // Drag look clamps to ±450px and uses BASE_DRAG_SENSITIVITY
  assert_true(cam.apply_drag_delta(800.0, -100.0, 1.0, false))
  assert_true(
    approx(
      cam.target_yaw,
      -MAX_LOCKED_DELTA_PX * BASE_DRAG_SENSITIVITY,
      1.0e-12,
    ),
  )
  assert_true(approx(cam.target_pitch, 100.0 * BASE_DRAG_SENSITIVITY, 1.0e-12))

  // Landing in water or while flying does not trigger landing dip
  cam.step(1.0 / 60.0, true, false, false, false, false, 0.0, -8.0)
  cam.step(1.0 / 60.0, true, true, false, true, false, 0.0, -8.0)
  assert_eq(cam.landing_dip, 0.0)

  // Gentle fall (est_vy = -1.5 > -2.2) does not trigger landing dip
  cam.step(1.0 / 60.0, true, false, false, false, false, 0.0, -1.5)
  cam.step(1.0 / 60.0, true, true, false, false, false, 0.0, -1.5)
  assert_eq(cam.landing_dip, 0.0)

  // Sprint FOV does not trigger while flying or while stationary
  cam.step(0.5, true, false, true, false, true, 10.0, 0.0)
  assert_true(approx(cam.current_fov_deg, 72.0, 1.0e-12))
  cam.step(0.5, true, true, false, false, true, 0.5, 0.0)
  assert_true(approx(cam.current_fov_deg, 72.0, 1.0e-12))

  // Base FOV clamps safely to [30, 120] and ignores NaN
  cam.set_base_fov(200.0)
  assert_eq(cam.base_fov_deg, 120.0)
  cam.set_base_fov(10.0)
  assert_eq(cam.base_fov_deg, 30.0)
  cam.set_base_fov(0.0 / 0.0)
  assert_eq(cam.base_fov_deg, 30.0)

  // Pointer lock release clears pending drop flag
  cam.on_pointer_lock_acquired(500.0)
  assert_true(cam.drop_next_locked_move)
  cam.on_pointer_lock_released()
  assert_false(cam.drop_next_locked_move)
  assert_eq(cam.pointer_lock_grace_until_ms, 0.0)
}
