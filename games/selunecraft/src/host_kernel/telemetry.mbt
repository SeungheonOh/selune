///|
/// Pure-MoonBit rolling ring-buffer telemetry, sparkline normalization,
/// micro-benchmark aggregation, and face-culling calculations
/// (ported from `games/selunecraft/web/main.js`).

///|
pub const RING_SIZE : Int32 = 120

///|
pub const TOTAL_CHUNKS : Int32 = 49

///|
pub const WORLD_VOXELS : Int32 = 602112

///|
pub const TELEMETRY_UI_INTERVAL_MS : Double = 100.0

///|
pub const SPARKLINE_MIN_PEAK_MS : Double = 2.0

///|
pub const SPARKLINE_HEADROOM : Double = 1.25

///|
pub const SPARKLINE_DEFAULT_PAD : Double = 3.0

///|
pub const MAX_REPORTED_FPS : Int32 = 1000000

///|
fn finite_or_zero(v : Double) -> Double {
  if v.is_nan() || v.is_inf() {
    0.0
  } else {
    v
  }
}

///|
fn clamp_double(v : Double, lo : Double, hi : Double) -> Double {
  let x = finite_or_zero(v)
  if x < lo {
    lo
  } else if x > hi {
    hi
  } else {
    x
  }
}

///|
fn ms_to_fps(ms : Double) -> Int32 {
  let safe = finite_or_zero(ms)
  if safe <= 0.0 {
    return 0
  }
  let raw = 1000.0 / safe
  if raw.is_nan() || raw.is_inf() || raw >= MAX_REPORTED_FPS.to_double() {
    MAX_REPORTED_FPS
  } else {
    @math.round(raw).to_int()
  }
}

///|
/// In-place zero-allocation Shell sort (Ciura gap sequence) over `arr[0..<n]`.
fn sort_prefix_in_place(arr : FixedArray[Double], n : Int32) -> Unit {
  if n <= 1 {
    return
  }
  let gaps : FixedArray[Int32] = [57, 23, 10, 4, 1]
  for g = 0; g < gaps.length(); g = g + 1 {
    let gap = gaps[g]
    if gap >= n {
      continue
    }
    for i = gap; i < n; i = i + 1 {
      let key = arr[i]
      let mut j = i
      while j >= gap && arr[j - gap] > key {
        arr[j] = arr[j - gap]
        j = j - gap
      }
      arr[j] = key
    }
  }
}

///|
/// Summary statistics computed from a `RingStats` window.
#derive(Eq, Debug)
pub(all) struct RingSummary {
  p50 : Double
  p95 : Double
  p99 : Double
  avg : Double
  last : Double
  min : Double
  max : Double
  fps : Int32
  fps_1pct_low : Int32
  count : Int32
}

///|
pub fn RingSummary::empty() -> RingSummary {
  {
    p50: 0.0,
    p95: 0.0,
    p99: 0.0,
    avg: 0.0,
    last: 0.0,
    min: 0.0,
    max: 0.0,
    fps: 0,
    fps_1pct_low: 0,
    count: 0,
  }
}

///|
/// Fixed-capacity rolling ring buffer with an internal scratch buffer so
/// percentile calculations perform zero heap allocations per query.
pub struct RingStats {
  priv cap : Int32
  priv buf : FixedArray[Double]
  priv scratch : FixedArray[Double]
  priv mut count : Int32
  priv mut head : Int32
}

///|
/// Create a standard 120-sample telemetry ring buffer (`RING_SIZE`).
pub fn RingStats::new() -> RingStats {
  RingStats::with_capacity(RING_SIZE)
}

///|
/// Create a ring buffer with explicit capacity (falls back to `RING_SIZE` if `cap <= 0`).
pub fn RingStats::with_capacity(cap : Int32) -> RingStats {
  let effective_cap = if cap > 0 { cap } else { RING_SIZE }
  {
    cap: effective_cap,
    buf: FixedArray::make(effective_cap, 0.0),
    scratch: FixedArray::make(effective_cap, 0.0),
    count: 0,
    head: 0,
  }
}

///|
pub fn RingStats::capacity(self : RingStats) -> Int32 {
  self.cap
}

///|
pub fn RingStats::len(self : RingStats) -> Int32 {
  self.count
}

///|
pub fn RingStats::is_empty(self : RingStats) -> Bool {
  self.count == 0
}

///|
pub fn RingStats::clear(self : RingStats) -> Unit {
  self.count = 0
  self.head = 0
  for i = 0; i < self.cap; i = i + 1 {
    self.buf[i] = 0.0
    self.scratch[i] = 0.0
  }
}

///|
/// Push one sample into the ring buffer, sanitizing non-finite values to `0.0`.
pub fn RingStats::push(self : RingStats, val : Double) -> Unit {
  self.buf[self.head] = finite_or_zero(val)
  self.head = (self.head + 1) % self.cap
  if self.count < self.cap {
    self.count = self.count + 1
  }
}

///|
/// Return the most recently pushed sample (`0.0` when empty).
pub fn RingStats::last(self : RingStats) -> Double {
  if self.count == 0 {
    return 0.0
  }
  let last_idx = (self.head - 1 + self.cap) % self.cap
  self.buf[last_idx]
}

///|
/// Zero-allocation chronological lookup (`0` = oldest, `len() - 1` = newest).
pub fn RingStats::ordered_at(self : RingStats, index : Int32) -> Double {
  if index < 0 || index >= self.count {
    return 0.0
  }
  let start = if self.count < self.cap { 0 } else { self.head }
  self.buf[(start + index) % self.cap]
}

///|
/// Copy samples in chronological order (oldest -> newest) into a caller-provided buffer.
/// Returns the number of samples written.
pub fn RingStats::ordered_into(
  self : RingStats,
  out : FixedArray[Double],
) -> Int32 {
  let n = if self.count < out.length() { self.count } else { out.length() }
  let start = if self.count < self.cap { 0 } else { self.head }
  for i = 0; i < n; i = i + 1 {
    out[i] = self.buf[(start + i) % self.cap]
  }
  n
}

///|
/// Return samples in chronological order (oldest -> newest).
pub fn RingStats::ordered(self : RingStats) -> Array[Double] {
  let out : Array[Double] = Array(capacity=self.count)
  let start = if self.count < self.cap { 0 } else { self.head }
  for i = 0; i < self.count; i = i + 1 {
    out.push(self.buf[(start + i) % self.cap])
  }
  out
}

///|
fn percentile_index(p : Int32, n : Int32) -> Int32 {
  let idx = p * n / 100
  if idx >= n {
    n - 1
  } else if idx < 0 {
    0
  } else {
    idx
  }
}

///|
/// Compute `p50`, `p95`, `p99`, `avg`, `fps`, `fps_1pct_low`, `min`, `max`, and `last`
/// using the pre-allocated scratch buffer (zero sorting allocations).
pub fn RingStats::percentiles(self : RingStats) -> RingSummary {
  let n = self.count
  if n == 0 {
    return RingSummary::empty()
  }
  let mut sum = 0.0
  for i = 0; i < n; i = i + 1 {
    let v = self.buf[i]
    self.scratch[i] = v
    sum = sum + v
  }
  sort_prefix_in_place(self.scratch, n)
  let p50 = self.scratch[percentile_index(50, n)]
  let p95 = self.scratch[percentile_index(95, n)]
  let p99 = self.scratch[percentile_index(99, n)]
  let avg = sum / n.to_double()
  {
    p50,
    p95,
    p99,
    avg,
    last: self.last(),
    min: self.scratch[0],
    max: self.scratch[n - 1],
    fps: ms_to_fps(avg),
    fps_1pct_low: ms_to_fps(p99),
    count: n,
  }
}

///|
pub fn RingStats::fps(self : RingStats) -> Int32 {
  if self.count == 0 {
    return 0
  }
  let mut sum = 0.0
  for i = 0; i < self.count; i = i + 1 {
    sum = sum + self.buf[i]
  }
  ms_to_fps(sum / self.count.to_double())
}

///|
pub fn RingStats::fps_1pct_low(self : RingStats) -> Int32 {
  self.percentiles().fps_1pct_low
}

///|
/// Compute sparkline vertical ceiling in milliseconds (`max(2.0, peak * 1.25)`),
/// matching `drawSparkline()` in `main.js`.
pub fn RingStats::sparkline_scale_ms(self : RingStats) -> Double {
  let mut peak = SPARKLINE_MIN_PEAK_MS
  for i = 0; i < self.count; i = i + 1 {
    let v = self.buf[i]
    if v > peak {
      peak = v
    }
  }
  let scaled = peak * SPARKLINE_HEADROOM
  if scaled < SPARKLINE_MIN_PEAK_MS {
    SPARKLINE_MIN_PEAK_MS
  } else {
    scaled
  }
}

///|
/// Normalize chronological samples into `[0.0, 1.0]` relative to `scale_ms`
/// without heap allocation. Returns the number of normalized values written.
pub fn RingStats::sparkline_normalized_into(
  self : RingStats,
  scale_ms : Double,
  out : FixedArray[Double],
) -> Int32 {
  let denom = if scale_ms.is_nan() ||
    scale_ms.is_inf() ||
    scale_ms < SPARKLINE_MIN_PEAK_MS {
    SPARKLINE_MIN_PEAK_MS
  } else {
    scale_ms
  }
  let n = if self.count < out.length() { self.count } else { out.length() }
  let start = if self.count < self.cap { 0 } else { self.head }
  for i = 0; i < n; i = i + 1 {
    let v = self.buf[(start + i) % self.cap]
    out[i] = clamp_double(v / denom, 0.0, 1.0)
  }
  n
}

///|
/// Normalize chronological samples into `[0.0, 1.0]` relative to `scale_ms`.
pub fn RingStats::sparkline_normalized(
  self : RingStats,
  scale_ms : Double,
) -> Array[Double] {
  let denom = if scale_ms.is_nan() ||
    scale_ms.is_inf() ||
    scale_ms < SPARKLINE_MIN_PEAK_MS {
    SPARKLINE_MIN_PEAK_MS
  } else {
    scale_ms
  }
  let out : Array[Double] = Array(capacity=self.count)
  let start = if self.count < self.cap { 0 } else { self.head }
  for i = 0; i < self.count; i = i + 1 {
    let v = self.buf[(start + i) % self.cap]
    out.push(clamp_double(v / denom, 0.0, 1.0))
  }
  out
}

///|
/// Normalized sparkline frame combining primary (`cpu_frame`) and secondary (`step`) series.
#derive(Eq, Debug)
pub(all) struct SparklineFrame {
  scale_ms : Double
  ready : Bool
  primary_norm : Array[Double]
  secondary_norm : Array[Double]
}

///|
/// Compute normalized sparkline traces for primary (CPU frame) and secondary (physics step) rings.
pub fn compute_sparkline(
  primary : RingStats,
  secondary : RingStats,
) -> SparklineFrame {
  if primary.len() < 2 {
    return {
      scale_ms: SPARKLINE_MIN_PEAK_MS * SPARKLINE_HEADROOM,
      ready: false,
      primary_norm: [],
      secondary_norm: [],
    }
  }
  let scale_ms = primary.sparkline_scale_ms()
  let primary_norm = primary.sparkline_normalized(scale_ms)
  let secondary_norm = if secondary.len() >= 2 {
    secondary.sparkline_normalized(scale_ms)
  } else {
    []
  }
  { scale_ms, ready: true, primary_norm, secondary_norm, }
}

///|
/// Map a normalized sample index and `[0.0, 1.0]` value to canvas `(x, y)` coordinates
/// with vertical padding (`pad = 3.0` matches `main.js`).
pub fn sparkline_point_xy(
  index : Int32,
  capacity : Int32,
  norm_value : Double,
  width : Double,
  height : Double,
  pad : Double,
) -> (Double, Double) {
  let safe_w = if width > 0.0 && !width.is_nan() && !width.is_inf() {
    width
  } else {
    0.0
  }
  let safe_h = if height > 0.0 && !height.is_nan() && !height.is_inf() {
    height
  } else {
    0.0
  }
  let safe_pad = clamp_double(pad, 0.0, safe_h * 0.5)
  let x_norm = if capacity > 1 {
    clamp_double(index.to_double() / (capacity - 1).to_double(), 0.0, 1.0)
  } else {
    0.0
  }
  let y_norm = clamp_double(norm_value, 0.0, 1.0)
  let x = x_norm * safe_w
  let usable_h = safe_h - 2.0 * safe_pad
  let y = safe_h - y_norm * usable_h - safe_pad
  (x, y)
}

///|
/// Exact statistical median of an arbitrary array of samples (`medianOf` in `main.js`).
pub fn median_of(samples : Array[Double]) -> Double {
  let n = samples.length()
  if n == 0 {
    return 0.0
  }
  let buf = FixedArray::make(n, 0.0)
  for i = 0; i < n; i = i + 1 {
    buf[i] = finite_or_zero(samples[i])
  }
  sort_prefix_in_place(buf, n)
  let mid = n / 2
  if n % 2 == 1 {
    buf[mid]
  } else {
    (buf[mid - 1] + buf[mid]) * 0.5
  }
}

///|
/// Face-culling telemetry snapshot (`bm-cull` calculation in `main.js`).
#derive(Eq, Debug)
pub(all) struct FaceCullTelemetry {
  naive_faces : Double
  rendered_quads : Int32
  live_cull_pct : Double
  display_cull_pct : Double
  used_cached_ratio : Bool
}

///|
/// Compute naive face count, live face-culling percentage `[0.0, 99.99]`, and display percentage.
/// Uses `solid_blocks * 6` when `solid_blocks > 0`, otherwise estimates from
/// `(loaded_chunks / TOTAL_CHUNKS) * WORLD_VOXELS * 6`.
/// If `cached_cull_ratio` is `Some(r)` with finite `r > 0.0`, `display_cull_pct` uses `r * 100`.
pub fn compute_face_culling(
  solid_blocks : Int32,
  loaded_chunks : Int32,
  rendered_quads : Int32,
  cached_cull_ratio : Double?,
) -> FaceCullTelemetry {
  let safe_quads = if rendered_quads > 0 { rendered_quads } else { 0 }
  let naive_faces = if solid_blocks > 0 {
    solid_blocks.to_double() * 6.0
  } else {
    let safe_chunks = if loaded_chunks > 0 {
      loaded_chunks.to_double()
    } else {
      0.0
    }
    let estimated = safe_chunks /
      TOTAL_CHUNKS.to_double() *
      WORLD_VOXELS.to_double() *
      6.0
    if estimated < 1.0 {
      1.0
    } else {
      estimated
    }
  }
  let raw_live = (1.0 - safe_quads.to_double() / naive_faces) * 100.0
  let live_cull_pct = clamp_double(raw_live, 0.0, 99.99)
  let (display_cull_pct, used_cached_ratio) = match cached_cull_ratio {
    Some(r) if !r.is_nan() && !r.is_inf() && r > 0.0 =>
      (clamp_double(r * 100.0, 0.0, 100.0), true)
    _ => (live_cull_pct, false)
  }
  {
    naive_faces,
    rendered_quads: safe_quads,
    live_cull_pct,
    display_cull_pct,
    used_cached_ratio,
  }
}

///|
/// Aggregated micro-benchmark throughput metrics (`runMoonBitMicroBench` in `main.js`).
#derive(Eq, Debug)
pub(all) struct MicroBenchSummary {
  iterations : Int32
  ray_ms : Double
  step_ms : Double
  mesh_ms : Double
  raycasts_per_sec : Int32
  steps_per_sec : Int32
  chunks_per_sec_tenths : Int32
  quads_per_sec : Int32
  quads : Int32
}

///|
fn safe_rate(count : Double, ms : Double) -> Int32 {
  let safe_ms = if ms.is_nan() || ms.is_inf() || ms < 0.01 { 0.01 } else { ms }
  let safe_cnt = if count > 0.0 { count } else { 0.0 }
  let rate = safe_cnt / (safe_ms / 1000.0)
  if rate.is_nan() || rate.is_inf() || rate >= 2147483647.0 {
    2147483647
  } else {
    @math.round(rate).to_int()
  }
}

///|
/// Compute median timings and throughput rates from raw micro-benchmark run samples.
pub fn compute_micro_bench(
  iterations : Int32,
  ray_samples : Array[Double],
  step_samples : Array[Double],
  mesh_samples : Array[Double],
  quads : Int32,
) -> MicroBenchSummary {
  let safe_iters = if iterations > 0 { iterations } else { 0 }
  let safe_quads = if quads > 0 { quads } else { 0 }
  let ray_ms = median_of(ray_samples)
  let step_ms = median_of(step_samples)
  let mesh_ms = median_of(mesh_samples)
  let raycasts_per_sec = safe_rate(safe_iters.to_double(), ray_ms)
  let steps_per_sec = safe_rate(safe_iters.to_double(), step_ms)
  let chunks_per_sec_tenths = safe_rate(10.0, mesh_ms)
  let quads_per_sec = safe_rate(safe_quads.to_double(), mesh_ms)
  {
    iterations: safe_iters,
    ray_ms,
    step_ms,
    mesh_ms,
    raycasts_per_sec,
    steps_per_sec,
    chunks_per_sec_tenths,
    quads_per_sec,
    quads: safe_quads,
  }
}

///|
/// Complete non-DOM host telemetry collector owning all 5 rolling 120-sample rings,
/// 10 Hz HUD refresh throttle, and cached mesh cull ratio.
pub struct TelemetryHost {
  raf : RingStats
  cpu_frame : RingStats
  step : RingStats
  mesh_mbt : RingStats
  mesh_parse : RingStats
  mut cached_cull_ratio : Double?
  mut last_ui_update_ms : Double?
}

///|
pub fn TelemetryHost::new() -> TelemetryHost {
  {
    raf: RingStats::new(),
    cpu_frame: RingStats::new(),
    step: RingStats::new(),
    mesh_mbt: RingStats::new(),
    mesh_parse: RingStats::new(),
    cached_cull_ratio: None,
    last_ui_update_ms: None,
  }
}

///|
/// Record a mesh cull ratio (`(0.0, 1.0]`); ignores non-finite or non-positive values.
pub fn TelemetryHost::record_cull_ratio(
  self : TelemetryHost,
  ratio : Double,
) -> Unit {
  if !ratio.is_nan() && !ratio.is_inf() && ratio > 0.0 {
    self.cached_cull_ratio = Some(clamp_double(ratio, 0.0, 1.0))
  }
}

///|
/// 10 Hz HUD update throttle (`TELEMETRY_UI_INTERVAL_MS = 100.0`).
/// Returns `true` and records `now_ms` when `force` is set, on first update,
/// or when at least 100 ms have elapsed since the previous update.
pub fn TelemetryHost::should_refresh_ui(
  self : TelemetryHost,
  now_ms : Double,
  force : Bool,
) -> Bool {
  let safe_now = finite_or_zero(now_ms)
  if force {
    self.last_ui_update_ms = Some(safe_now)
    return true
  }
  match self.last_ui_update_ms {
    None => {
      self.last_ui_update_ms = Some(safe_now)
      true
    }
    Some(prev) =>
      if safe_now - prev >= TELEMETRY_UI_INTERVAL_MS || safe_now < prev {
        self.last_ui_update_ms = Some(safe_now)
        true
      } else {
        false
      }
  }
}

///|
/// Compute face-culling telemetry using the collector's cached cull ratio (if any).
pub fn TelemetryHost::face_culling(
  self : TelemetryHost,
  solid_blocks : Int32,
  loaded_chunks : Int32,
  rendered_quads : Int32,
) -> FaceCullTelemetry {
  compute_face_culling(
    solid_blocks,
    loaded_chunks,
    rendered_quads,
    self.cached_cull_ratio,
  )
}

///|
/// Compute normalized sparkline frame from `cpu_frame` and `step` rings.
pub fn TelemetryHost::sparkline(self : TelemetryHost) -> SparklineFrame {
  compute_sparkline(self.cpu_frame, self.step)
}
