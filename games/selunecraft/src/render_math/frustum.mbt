///|
/// Inward-facing clipping plane `a*x + b*y + c*z + d >= 0` (unit normal when finite).
pub(all) struct Plane {
  a : Double
  b : Double
  c : Double
  d : Double
}

///|
/// Six Gribb–Hartmann view-frustum planes extracted from a WebGL2 `view_proj` matrix
/// (`NDC x, y, z in [-1, 1]`).
pub(all) struct Frustum {
  left : Plane
  right : Plane
  bottom : Plane
  top : Plane
  near : Plane
  far : Plane
  valid : Bool
}

///|
/// Signed distance from point `(x, y, z)` to `self` (`>= 0` is inside the frustum half-space).
pub fn Plane::signed_distance(
  self : Plane,
  x : Double,
  y : Double,
  z : Double,
) -> Double {
  self.a * x + self.b * y + self.c * z + self.d
}

///|
fn invalid_plane() -> Plane {
  { a: 0.0, b: 0.0, c: 0.0, d: -1.0, }
}

///|
fn normalize_plane(
  a : Double,
  b : Double,
  c : Double,
  d : Double,
  allow_infinite_far : Bool,
) -> (Plane, Bool) {
  if a.is_nan() ||
    a.is_inf() ||
    b.is_nan() ||
    b.is_inf() ||
    c.is_nan() ||
    c.is_inf() ||
    d.is_nan() ||
    d.is_inf() {
    return (invalid_plane(), false)
  }
  let len = (a * a + b * b + c * c).sqrt()
  if len.is_nan() || len.is_inf() {
    return (invalid_plane(), false)
  }
  if len > 1.0e-12 {
    let inv = 1.0 / len
    ({ a: a * inv, b: b * inv, c: c * inv, d: d * inv, }, true)
  } else if allow_infinite_far && d > 0.0 {
    // Valid infinite-far projection plane: 0*x + 0*y + 0*z + 1 >= 0 accepts all finite points.
    ({ a: 0.0, b: 0.0, c: 0.0, d: 1.0, }, true)
  } else {
    (invalid_plane(), false)
  }
}

///|
/// Extract 6 normalized inward-facing frustum planes from a column-major WebGL2
/// `view_proj` matrix using the Gribb–Hartmann method (`r3 ± r0`, `r3 ± r1`, `r3 ± r2`).
/// Non-finite or degenerate matrices yield `valid = false` with NaN-free fallback planes.
pub fn Frustum::from_view_proj(view_proj : Mat4) -> Frustum {
  let m = view_proj.m
  // Matrix rows of column-major M:
  // row 0: (m[0], m[4], m[8],  m[12])
  // row 1: (m[1], m[5], m[9],  m[13])
  // row 2: (m[2], m[6], m[10], m[14])
  // row 3: (m[3], m[7], m[11], m[15])
  let (left, ok_l) = normalize_plane(
    m[3] + m[0],
    m[7] + m[4],
    m[11] + m[8],
    m[15] + m[12],
    false,
  )
  let (right, ok_r) = normalize_plane(
    m[3] - m[0],
    m[7] - m[4],
    m[11] - m[8],
    m[15] - m[12],
    false,
  )
  let (bottom, ok_b) = normalize_plane(
    m[3] + m[1],
    m[7] + m[5],
    m[11] + m[9],
    m[15] + m[13],
    false,
  )
  let (top, ok_t) = normalize_plane(
    m[3] - m[1],
    m[7] - m[5],
    m[11] - m[9],
    m[15] - m[13],
    false,
  )
  let (near, ok_n) = normalize_plane(
    m[3] + m[2],
    m[7] + m[6],
    m[11] + m[10],
    m[15] + m[14],
    false,
  )
  let (far, ok_f) = normalize_plane(
    m[3] - m[2],
    m[7] - m[6],
    m[11] - m[10],
    m[15] - m[14],
    true,
  )
  {
    left,
    right,
    bottom,
    top,
    near,
    far,
    valid: ok_l && ok_r && ok_b && ok_t && ok_n && ok_f,
  }
}

///|
/// Return the 6 planes in canonical order `[left, right, bottom, top, near, far]`.
pub fn Frustum::planes(self : Frustum) -> FixedArray[Plane] {
  [self.left, self.right, self.bottom, self.top, self.near, self.far]
}

///|
fn plane_accepts_aabb(
  p : Plane,
  min_x : Double,
  min_y : Double,
  min_z : Double,
  max_x : Double,
  max_y : Double,
  max_z : Double,
) -> Bool {
  if p.a.is_nan() ||
    p.b.is_nan() ||
    p.c.is_nan() ||
    p.d.is_nan() ||
    p.a.is_inf() ||
    p.b.is_inf() ||
    p.c.is_inf() ||
    p.d.is_inf() {
    return false
  }
  // Positive vertex (furthest corner in the direction of the inward normal).
  let px = if p.a >= 0.0 { max_x } else { min_x }
  let py = if p.b >= 0.0 { max_y } else { min_y }
  let pz = if p.c >= 0.0 { max_z } else { min_z }
  let dist = p.a * px + p.b * py + p.c * pz + p.d
  !dist.is_nan() && dist >= 0.0
}

///|
/// Conservative, NaN-safe AABB-vs-frustum visibility test for chunk culling.
/// Returns `false` if the AABB is strictly outside any of the 6 frustum planes,
/// or if the frustum or AABB contains any `NaN` (or non-finite frustum plane).
/// Returns `true` if the AABB is inside or straddles the frustum.
pub fn aabb_visible(
  planes : Frustum,
  min_x : Double,
  min_y : Double,
  min_z : Double,
  max_x : Double,
  max_y : Double,
  max_z : Double,
) -> Bool {
  if !planes.valid {
    return false
  }
  if min_x.is_nan() ||
    min_y.is_nan() ||
    min_z.is_nan() ||
    max_x.is_nan() ||
    max_y.is_nan() ||
    max_z.is_nan() {
    return false
  }
  let (x0, x1) = if min_x <= max_x { (min_x, max_x) } else { (max_x, min_x) }
  let (y0, y1) = if min_y <= max_y { (min_y, max_y) } else { (max_y, min_y) }
  let (z0, z1) = if min_z <= max_z { (min_z, max_z) } else { (max_z, min_z) }
  plane_accepts_aabb(planes.left, x0, y0, z0, x1, y1, z1) &&
  plane_accepts_aabb(planes.right, x0, y0, z0, x1, y1, z1) &&
  plane_accepts_aabb(planes.bottom, x0, y0, z0, x1, y1, z1) &&
  plane_accepts_aabb(planes.top, x0, y0, z0, x1, y1, z1) &&
  plane_accepts_aabb(planes.near, x0, y0, z0, x1, y1, z1) &&
  plane_accepts_aabb(planes.far, x0, y0, z0, x1, y1, z1)
}

///|
/// Method alias for `aabb_visible`.
pub fn Frustum::aabb_visible(
  self : Frustum,
  min_x : Double,
  min_y : Double,
  min_z : Double,
  max_x : Double,
  max_y : Double,
  max_z : Double,
) -> Bool {
  aabb_visible(self, min_x, min_y, min_z, max_x, max_y, max_z)
}

///|
/// Convenience chunk-column visibility helper for 16×H×16 SelûneCraft chunks.
pub fn chunk_visible(
  planes : Frustum,
  cx : Int32,
  cz : Int32,
  min_y : Double,
  max_y : Double,
) -> Bool {
  let x0 = (cx * 16).to_double()
  let z0 = (cz * 16).to_double()
  aabb_visible(planes, x0, min_y, z0, x0 + 16.0, max_y, z0 + 16.0)
}

///|
/// NaN-safe point-vs-frustum test.
pub fn Frustum::point_visible(
  self : Frustum,
  x : Double,
  y : Double,
  z : Double,
) -> Bool {
  aabb_visible(self, x, y, z, x, y, z)
}

///|
/// NaN-safe bounding-sphere-vs-frustum test.
pub fn Frustum::sphere_visible(
  self : Frustum,
  x : Double,
  y : Double,
  z : Double,
  radius : Double,
) -> Bool {
  if !self.valid ||
    x.is_nan() ||
    y.is_nan() ||
    z.is_nan() ||
    radius.is_nan() ||
    radius < 0.0 {
    return false
  }
  let check = fn(p : Plane) -> Bool {
    if p.a.is_nan() ||
      p.b.is_nan() ||
      p.c.is_nan() ||
      p.d.is_nan() ||
      p.a.is_inf() ||
      p.b.is_inf() ||
      p.c.is_inf() ||
      p.d.is_inf() {
      return false
    }
    let d = p.signed_distance(x, y, z)
    !d.is_nan() && d >= -radius
  }
  check(self.left) &&
  check(self.right) &&
  check(self.bottom) &&
  check(self.top) &&
  check(self.near) &&
  check(self.far)
}
