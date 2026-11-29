///|
/// Pure-MoonBit column-major 4×4 64-bit matrix math matching WebGL2 clip
/// conventions (`NDC z in [-1, 1]`) and SelûneCraft's FPS camera basis
/// (`yaw = 0, pitch = 0` looks along `+Z`, right is `-X`, up is `+Y`).
pub struct Mat4 {
  m : FixedArray[Double]
}

///|
/// Convert degrees to radians.
pub fn deg_to_rad(deg : Double) -> Double {
  deg * (@math.PI / 180.0)
}

///|
/// Return the 4×4 zero matrix.
pub fn Mat4::zero() -> Mat4 {
  { m: FixedArray::make(16, 0.0), }
}

///|
/// Return the 4×4 identity matrix.
pub fn Mat4::identity() -> Mat4 {
  let out = FixedArray::make(16, 0.0)
  out[0] = 1.0
  out[5] = 1.0
  out[10] = 1.0
  out[15] = 1.0
  { m: out, }
}

///|
/// Copy up to 16 column-major entries into a fresh `Mat4`.
pub fn Mat4::from_raw(src : FixedArray[Double]) -> Mat4 {
  let out = FixedArray::make(16, 0.0)
  let limit = if src.length() < 16 { src.length() } else { 16 }
  for i in 0..<limit {
    out[i] = src[i]
  }
  { m: out, }
}

///|
/// Read flat column-major element `idx` (`0 <= idx < 16`), returning `0.0` if out of bounds.
pub fn Mat4::get(self : Mat4, idx : Int32) -> Double {
  if idx >= 0 && idx < 16 {
    self.m[idx]
  } else {
    0.0
  }
}

///|
/// Read matrix element at `(row, col)` (0-indexed, column-major storage `col * 4 + row`).
pub fn Mat4::at(self : Mat4, row : Int32, col : Int32) -> Double {
  if row >= 0 && row < 4 && col >= 0 && col < 4 {
    self.m[col * 4 + row]
  } else {
    0.0
  }
}

///|
/// Return `true` iff all 16 entries are finite (neither NaN nor ±Inf).
pub fn Mat4::is_finite(self : Mat4) -> Bool {
  for i in 0..<16 {
    let v = self.m[i]
    if v.is_nan() || v.is_inf() {
      return false
    }
  }
  true
}

///|
/// Perspective projection matrix matching WebGL2 / OpenGL clip conventions (`z in [-1, 1]`).
/// Mirrors `mat4Perspective(fovyRad, aspect, near, far)` from `web/webgl.js`.
pub fn Mat4::perspective(
  fovy_rad : Double,
  aspect : Double,
  near : Double,
  far : Double,
) -> Mat4 {
  if fovy_rad.is_nan() ||
    fovy_rad.is_inf() ||
    aspect.is_nan() ||
    aspect.is_inf() ||
    near.is_nan() ||
    near.is_inf() ||
    far.is_nan() ||
    far.is_inf() ||
    fovy_rad <= 0.0 ||
    fovy_rad >= @math.PI ||
    aspect <= 0.0 ||
    near <= 0.0 ||
    far <= near {
    return Mat4::identity()
  }
  let tan_half = @math.tan(fovy_rad * 0.5)
  if tan_half.abs() < 1.0e-12 || (near - far).abs() < 1.0e-12 {
    return Mat4::identity()
  }
  let f = 1.0 / tan_half
  let nf = 1.0 / (near - far)
  let out = FixedArray::make(16, 0.0)
  out[0] = f / aspect
  out[5] = f
  out[10] = (far + near) * nf
  out[11] = -1.0
  out[14] = 2.0 * far * near * nf
  { m: out, }
}

///|
/// Unit forward look direction for `(yaw, pitch)`.
/// Matches `src/physics/raycast.mbt` and `web/webgl.js`: at `(0, 0)`, looks along `(0, 0, +1)`.
pub fn look_forward(yaw : Double, pitch : Double) -> (Double, Double, Double) {
  let cp = @math.cos(pitch)
  (@math.sin(yaw) * cp, @math.sin(pitch), @math.cos(yaw) * cp)
}

///|
/// Horizontal camera right vector for `yaw`: `(-cos(yaw), 0, sin(yaw))`.
/// Matches `web/webgl.js` view-bobbing lateral axis.
pub fn look_right(yaw : Double) -> (Double, Double, Double) {
  (-@math.cos(yaw), 0.0, @math.sin(yaw))
}

///|
/// General right-handed view matrix looking from `eye` toward `center` with `up`.
/// Mirrors `mat4LookAt(eye, center, up)` from `web/webgl.js`.
pub fn Mat4::look_at(
  eye_x : Double,
  eye_y : Double,
  eye_z : Double,
  center_x : Double,
  center_y : Double,
  center_z : Double,
  up_x : Double,
  up_y : Double,
  up_z : Double,
) -> Mat4 {
  let mut zx = eye_x - center_x
  let mut zy = eye_y - center_y
  let mut zz = eye_z - center_z
  let z_len = (zx * zx + zy * zy + zz * zz).sqrt()
  if z_len > 1.0e-15 {
    zx = zx / z_len
    zy = zy / z_len
    zz = zz / z_len
  } else {
    zx = 0.0
    zy = 0.0
    zz = 1.0
  }

  let mut xx = up_y * zz - up_z * zy
  let mut xy = up_z * zx - up_x * zz
  let mut xz = up_x * zy - up_y * zx
  let x_len = (xx * xx + xy * xy + xz * xz).sqrt()
  if x_len > 1.0e-15 {
    xx = xx / x_len
    xy = xy / x_len
    xz = xz / x_len
  } else {
    xx = 1.0
    xy = 0.0
    xz = 0.0
  }

  let yx = zy * xz - zz * xy
  let yy = zz * xx - zx * xz
  let yz = zx * xy - zy * xx

  let out = FixedArray::make(16, 0.0)
  out[0] = xx
  out[1] = yx
  out[2] = zx
  out[3] = 0.0
  out[4] = xy
  out[5] = yy
  out[6] = zy
  out[7] = 0.0
  out[8] = xz
  out[9] = yz
  out[10] = zz
  out[11] = 0.0
  out[12] = -(xx * eye_x + xy * eye_y + xz * eye_z)
  out[13] = -(yx * eye_x + yy * eye_y + yz * eye_z)
  out[14] = -(zx * eye_x + zy * eye_y + zz * eye_z)
  out[15] = 1.0
  { m: out, }
}

///|
/// Analytical right-handed FPS view matrix from eye position and 64-bit `(yaw, pitch)`.
/// Equivalent to `Mat4::look_at(eye, eye + look_forward(yaw, pitch), (0, 1, 0))` for all
/// `|pitch| < pi / 2`, while remaining strictly orthonormal without cross-product collapse
/// near the poles.
pub fn Mat4::look_at_fps(
  eye_x : Double,
  eye_y : Double,
  eye_z : Double,
  yaw : Double,
  pitch : Double,
) -> Mat4 {
  let sy = @math.sin(yaw)
  let cy = @math.cos(yaw)
  let sp = @math.sin(pitch)
  let cp = @math.cos(pitch)

  let xx = -cy
  let xy = 0.0
  let xz = sy

  let yx = -sy * sp
  let yy = cp
  let yz = -cy * sp

  let zx = -sy * cp
  let zy = -sp
  let zz = -cy * cp

  let out = FixedArray::make(16, 0.0)
  out[0] = xx
  out[1] = yx
  out[2] = zx
  out[3] = 0.0
  out[4] = xy
  out[5] = yy
  out[6] = zy
  out[7] = 0.0
  out[8] = xz
  out[9] = yz
  out[10] = zz
  out[11] = 0.0
  out[12] = -(xx * eye_x + xz * eye_z)
  out[13] = -(yx * eye_x + yy * eye_y + yz * eye_z)
  out[14] = -(zx * eye_x + zy * eye_y + zz * eye_z)
  out[15] = 1.0
  { m: out, }
}

///|
/// Column-major 4×4 matrix product `self * rhs`.
/// Mirrors `mat4Multiply(a, b)` from `web/webgl.js`.
pub fn Mat4::mul(self : Mat4, rhs : Mat4) -> Mat4 {
  let a = self.m
  let b = rhs.m
  let out = FixedArray::make(16, 0.0)
  for col in 0..<4 {
    let c = col * 4
    let b0 = b[c]
    let b1 = b[c + 1]
    let b2 = b[c + 2]
    let b3 = b[c + 3]
    out[c] = a[0] * b0 + a[4] * b1 + a[8] * b2 + a[12] * b3
    out[c + 1] = a[1] * b0 + a[5] * b1 + a[9] * b2 + a[13] * b3
    out[c + 2] = a[2] * b0 + a[6] * b1 + a[10] * b2 + a[14] * b3
    out[c + 3] = a[3] * b0 + a[7] * b1 + a[11] * b2 + a[15] * b3
  }
  { m: out, }
}

///|
/// Translation-Rotation(YXZ)-Scale model matrix.
/// Mirrors `mat4TRS(tx, ty, tz, rx, ry, rz, sx, sy, sz)` from `web/webgl.js`.
pub fn Mat4::trs(
  tx : Double,
  ty : Double,
  tz : Double,
  rx : Double,
  ry : Double,
  rz : Double,
  sx : Double,
  sy : Double,
  sz : Double,
) -> Mat4 {
  let cx = @math.cos(rx)
  let sxr = @math.sin(rx)
  let cy = @math.cos(ry)
  let syr = @math.sin(ry)
  let cz = @math.cos(rz)
  let szr = @math.sin(rz)

  let r00 = cy * cz + syr * sxr * szr
  let r01 = cz * syr * sxr - cy * szr
  let r02 = cx * syr
  let r10 = cx * szr
  let r11 = cx * cz
  let r12 = -sxr
  let r20 = cy * sxr * szr - cz * syr
  let r21 = syr * szr + cy * cz * sxr
  let r22 = cy * cx

  let out = FixedArray::make(16, 0.0)
  out[0] = r00 * sx
  out[1] = r10 * sx
  out[2] = r20 * sx
  out[3] = 0.0
  out[4] = r01 * sy
  out[5] = r11 * sy
  out[6] = r21 * sy
  out[7] = 0.0
  out[8] = r02 * sz
  out[9] = r12 * sz
  out[10] = r22 * sz
  out[11] = 0.0
  out[12] = tx
  out[13] = ty
  out[14] = tz
  out[15] = 1.0
  { m: out, }
}

///|
/// Pure translation matrix `(tx, ty, tz)`.
pub fn Mat4::translation(tx : Double, ty : Double, tz : Double) -> Mat4 {
  let out = FixedArray::make(16, 0.0)
  out[0] = 1.0
  out[5] = 1.0
  out[10] = 1.0
  out[12] = tx
  out[13] = ty
  out[14] = tz
  out[15] = 1.0
  { m: out, }
}

///|
/// Invert a 4×4 matrix, returning `None` if singular or non-finite.
/// Mirrors `mat4Invert(m)` from `web/webgl.js`.
pub fn Mat4::try_invert(self : Mat4) -> Mat4? {
  let m = self.m
  let a00 = m[0]
  let a01 = m[1]
  let a02 = m[2]
  let a03 = m[3]
  let a10 = m[4]
  let a11 = m[5]
  let a12 = m[6]
  let a13 = m[7]
  let a20 = m[8]
  let a21 = m[9]
  let a22 = m[10]
  let a23 = m[11]
  let a30 = m[12]
  let a31 = m[13]
  let a32 = m[14]
  let a33 = m[15]

  let b00 = a00 * a11 - a01 * a10
  let b01 = a00 * a12 - a02 * a10
  let b02 = a00 * a13 - a03 * a10
  let b03 = a01 * a12 - a02 * a11
  let b04 = a01 * a13 - a03 * a11
  let b05 = a02 * a13 - a03 * a12
  let b06 = a20 * a31 - a21 * a30
  let b07 = a20 * a32 - a22 * a30
  let b08 = a20 * a33 - a23 * a30
  let b09 = a21 * a32 - a22 * a31
  let b10 = a21 * a33 - a23 * a31
  let b11 = a22 * a33 - a23 * a32

  let det = b00 * b11 -
    b01 * b10 +
    b02 * b09 +
    b03 * b08 -
    b04 * b07 +
    b05 * b06
  if det.abs() < 1.0e-12 || det.is_nan() || det.is_inf() {
    return None
  }
  let inv_det = 1.0 / det
  let out = FixedArray::make(16, 0.0)
  out[0] = (a11 * b11 - a12 * b10 + a13 * b09) * inv_det
  out[1] = (a02 * b10 - a01 * b11 - a03 * b09) * inv_det
  out[2] = (a31 * b05 - a32 * b04 + a33 * b03) * inv_det
  out[3] = (a22 * b04 - a21 * b05 - a23 * b03) * inv_det
  out[4] = (a12 * b08 - a10 * b11 - a13 * b07) * inv_det
  out[5] = (a00 * b11 - a02 * b08 + a03 * b07) * inv_det
  out[6] = (a32 * b02 - a30 * b05 - a33 * b01) * inv_det
  out[7] = (a20 * b05 - a22 * b02 + a23 * b01) * inv_det
  out[8] = (a10 * b10 - a11 * b08 + a13 * b06) * inv_det
  out[9] = (a01 * b08 - a00 * b10 - a03 * b06) * inv_det
  out[10] = (a30 * b04 - a31 * b02 + a33 * b00) * inv_det
  out[11] = (a21 * b02 - a20 * b04 - a23 * b00) * inv_det
  out[12] = (a11 * b07 - a10 * b09 - a12 * b06) * inv_det
  out[13] = (a00 * b09 - a01 * b07 + a02 * b06) * inv_det
  out[14] = (a31 * b01 - a30 * b03 - a32 * b00) * inv_det
  out[15] = (a20 * b03 - a21 * b01 + a22 * b00) * inv_det
  Some({ m: out, })
}

///|
/// Invert a 4×4 matrix, returning `Mat4::zero()` if singular (matching `web/webgl.js`).
pub fn Mat4::invert(self : Mat4) -> Mat4 {
  match self.try_invert() {
    Some(inv) => inv
    None => Mat4::zero()
  }
}

///|
/// Multiply column-major matrix by homogeneous 4-vector `(x, y, z, w)`.
pub fn Mat4::transform_vec4(
  self : Mat4,
  x : Double,
  y : Double,
  z : Double,
  w : Double,
) -> (Double, Double, Double, Double) {
  let m = self.m
  let ox = m[0] * x + m[4] * y + m[8] * z + m[12] * w
  let oy = m[1] * x + m[5] * y + m[9] * z + m[13] * w
  let oz = m[2] * x + m[6] * y + m[10] * z + m[14] * w
  let ow = m[3] * x + m[7] * y + m[11] * z + m[15] * w
  (ox, oy, oz, ow)
}

///|
/// Project a 3D point `(x, y, z, 1)` to `(ndc_x, ndc_y, ndc_z, clip_w)`.
/// When `|clip_w| < 1e-12`, returns `(0.0, 0.0, 0.0, clip_w)` without dividing by zero.
pub fn Mat4::project_point(
  self : Mat4,
  x : Double,
  y : Double,
  z : Double,
) -> (Double, Double, Double, Double) {
  let (cx, cy, cz, cw) = self.transform_vec4(x, y, z, 1.0)
  if cw.abs() < 1.0e-12 {
    (0.0, 0.0, 0.0, cw)
  } else {
    (cx / cw, cy / cw, cz / cw, cw)
  }
}

///|
/// Pack the 16 column-major entries into a WebGL2-ready `FixedArray[Float]`.
pub fn Mat4::pack_f32(self : Mat4) -> FixedArray[Float] {
  let out = FixedArray::make(16, 0.0F)
  for i in 0..<16 {
    out[i] = Float::from_double(self.m[i])
  }
  out
}

///|
/// Pack the 16 column-major entries into `dst[offset ..< offset + 16]`.
pub fn Mat4::pack_f32_into(
  self : Mat4,
  dst : FixedArray[Float],
  offset : Int32,
) -> Unit {
  if offset < 0 || offset + 16 > dst.length() {
    return
  }
  for i in 0..<16 {
    dst[offset + i] = Float::from_double(self.m[i])
  }
}
