///|
/// Pure URL query string parser (`LaunchConfig`) and 2-second double-R
/// confirmation state machine (`ResetGuard`), ported from `parseLaunchParams()`
/// and `requestWorldRegenerate()` in `games/selunecraft/web/main.js`.

///|
pub const DEFAULT_SEED : UInt64 = 42UL

///|
pub const TOD_DAY : Double = 0.25

///|
pub const TOD_TWILIGHT : Double = 0.50

///|
pub const TOD_NIGHT : Double = 0.75

///|
pub const RESET_CONFIRM_WINDOW_MS : Double = 2000.0

///|
pub const REGEN_SEED_MIN : UInt64 = 1000UL

///|
pub const REGEN_SEED_SPAN : UInt64 = 900000UL

///|
#derive(Eq, Debug)
pub(all) enum LaunchMode {
  Survival
  Creative
}

///|
pub fn LaunchMode::to_name(self : LaunchMode) -> String {
  match self {
    Survival => "survival"
    Creative => "creative"
  }
}

///|
pub fn LaunchMode::to_int(self : LaunchMode) -> Int32 {
  match self {
    Survival => 0
    Creative => 1
  }
}

///|
#derive(Eq, Debug)
pub(all) enum LaunchDifficulty {
  Moonmeadow
  Astral
}

///|
pub fn LaunchDifficulty::to_name(self : LaunchDifficulty) -> String {
  match self {
    Moonmeadow => "moonmeadow"
    Astral => "astral"
  }
}

///|
pub fn LaunchDifficulty::to_int(self : LaunchDifficulty) -> Int32 {
  match self {
    Moonmeadow => 0
    Astral => 1
  }
}

///|
/// Parsed URL launch configuration (`?seed=&mode=&difficulty=&tod=&bench=&autostart=`).
#derive(Eq, Debug)
pub(all) struct LaunchConfig {
  seed : UInt64
  tod_override : Double?
  game_mode : LaunchMode
  difficulty : LaunchDifficulty
  start_flying : Bool
  open_bench : Bool
  autostart : Bool
}

///|
pub fn LaunchConfig::defaults() -> LaunchConfig {
  {
    seed: DEFAULT_SEED,
    tod_override: None,
    game_mode: Survival,
    difficulty: Moonmeadow,
    start_flying: false,
    open_bench: false,
    autostart: false,
  }
}

///|
pub fn LaunchConfig::seed_hi(self : LaunchConfig) -> Int32 {
  (self.seed >> 32).to_uint().reinterpret_as_int()
}

///|
pub fn LaunchConfig::seed_lo(self : LaunchConfig) -> Int32 {
  (self.seed & 0xFFFFFFFFUL).to_uint().reinterpret_as_int()
}

///|
fn ascii_lower_string(s : String) -> String {
  let buf = StringBuilder(capacity=s.length())
  for ch in s {
    let cp = ch.to_int()
    if cp >= 65 && cp <= 90 {
      buf.write_char((cp + 32).unsafe_to_char())
    } else {
      buf.write_char(ch)
    }
  }
  buf.to_string()
}

///|
fn hex_nibble(cu : Int32) -> Int32 {
  if cu >= 48 && cu <= 57 {
    cu - 48
  } else if cu >= 65 && cu <= 70 {
    cu - 55
  } else if cu >= 97 && cu <= 102 {
    cu - 87
  } else {
    -1
  }
}

///|
fn decode_percent_byte(s : String, i : Int32) -> Int32 {
  if i + 2 >= s.length() || s[i].to_int() != 37 {
    return -1
  }
  let hi = hex_nibble(s[i + 1].to_int())
  let lo = hex_nibble(s[i + 2].to_int())
  if hi < 0 || lo < 0 {
    -1
  } else {
    (hi << 4) | lo
  }
}

///|
fn append_utf8_bytes(buf : StringBuilder, bytes : Array[Int32]) -> Unit {
  let n = bytes.length()
  let mut i = 0
  while i < n {
    let b0 = bytes[i]
    if b0 < 0x80 {
      buf.write_char(b0.unsafe_to_char())
      i = i + 1
    } else if b0 >= 0xC2 && b0 <= 0xDF && i + 1 < n {
      let b1 = bytes[i + 1]
      if (b1 & 0xC0) == 0x80 {
        let cp = ((b0 & 0x1F) << 6) | (b1 & 0x3F)
        buf.write_char(cp.unsafe_to_char())
        i = i + 2
      } else {
        buf.write_char('\u{FFFD}')
        i = i + 1
      }
    } else if b0 >= 0xE0 && b0 <= 0xEF && i + 2 < n {
      let b1 = bytes[i + 1]
      let b2 = bytes[i + 2]
      if (b1 & 0xC0) == 0x80 && (b2 & 0xC0) == 0x80 {
        let cp = ((b0 & 0x0F) << 12) | ((b1 & 0x3F) << 6) | (b2 & 0x3F)
        if cp >= 0x800 && !(cp >= 0xD800 && cp <= 0xDFFF) {
          buf.write_char(cp.unsafe_to_char())
          i = i + 3
        } else {
          buf.write_char('\u{FFFD}')
          i = i + 1
        }
      } else {
        buf.write_char('\u{FFFD}')
        i = i + 1
      }
    } else if b0 >= 0xF0 && b0 <= 0xF4 && i + 3 < n {
      let b1 = bytes[i + 1]
      let b2 = bytes[i + 2]
      let b3 = bytes[i + 3]
      if (b1 & 0xC0) == 0x80 && (b2 & 0xC0) == 0x80 && (b3 & 0xC0) == 0x80 {
        let cp = ((b0 & 0x07) << 18) |
          ((b1 & 0x3F) << 12) |
          ((b2 & 0x3F) << 6) |
          (b3 & 0x3F)
        if cp >= 0x10000 && cp <= 0x10FFFF {
          buf.write_char(cp.unsafe_to_char())
          i = i + 4
        } else {
          buf.write_char('\u{FFFD}')
          i = i + 1
        }
      } else {
        buf.write_char('\u{FFFD}')
        i = i + 1
      }
    } else {
      buf.write_char('\u{FFFD}')
      i = i + 1
    }
  }
}

///|
/// Decode `application/x-www-form-urlencoded` slice `s[start..<end]` (`+` -> space, `%XX` UTF-8).
/// Invalid or truncated `%` escapes are preserved verbatim.
fn decode_url_slice(s : String, start : Int32, end : Int32) -> String {
  let buf = StringBuilder(capacity=end - start)
  let pending : Array[Int32] = []
  let mut i = start
  while i < end {
    let cu = s[i].to_int()
    if cu == 37 && i + 2 < end {
      let b = decode_percent_byte(s, i)
      if b >= 0 {
        pending.push(b)
        i = i + 3
        continue
      }
    }
    if pending.length() > 0 {
      append_utf8_bytes(buf, pending)
      pending.clear()
    }
    if cu == 43 {
      buf.write_char(' ')
      i = i + 1
    } else if cu >= 0xD800 && cu <= 0xDBFF && i + 1 < end {
      let lo = s[i + 1].to_int()
      if lo >= 0xDC00 && lo <= 0xDFFF {
        let cp = 0x10000 + ((cu - 0xD800) << 10) + (lo - 0xDC00)
        buf.write_char(cp.unsafe_to_char())
        i = i + 2
      } else {
        buf.write_char('\u{FFFD}')
        i = i + 1
      }
    } else if cu >= 0xDC00 && cu <= 0xDFFF {
      buf.write_char('\u{FFFD}')
      i = i + 1
    } else {
      buf.write_char(cu.unsafe_to_char())
      i = i + 1
    }
  }
  if pending.length() > 0 {
    append_utf8_bytes(buf, pending)
  }
  buf.to_string()
}

///|
/// Extract the query portion `[start, end)` from a raw query string (`?a=1`, `a=1`, or `url?a=1#frag`).
fn extract_query_bounds(raw : String) -> (Int32, Int32) {
  let len = raw.length()
  let mut end = len
  for i = 0; i < len; i = i + 1 {
    if raw[i].to_int() == 35 {
      // '#' fragment starts here
      end = i
      break
    }
  }
  let mut start = 0
  for i = 0; i < end; i = i + 1 {
    let cu = raw[i].to_int()
    if cu == 63 {
      // '?' starts the query string
      start = i + 1
      break
    }
    if cu == 61 {
      // '=' before any '?' means the input is already a bare query string
      break
    }
  }
  (start, end)
}

///|
/// Pure URL query string parser returning ordered `(key, value)` pairs.
/// Handles leading `?`, full URLs with `#fragment`, empty `&` segments, bare keys,
/// `+` spaces, and UTF-8 `%XX` escapes.
pub fn parse_query_params(query : String) -> Array[(String, String)] {
  let (q_start, q_end) = extract_query_bounds(query)
  let pairs : Array[(String, String)] = []
  let mut seg_start = q_start
  for i = q_start; i <= q_end; i = i + 1 {
    if i == q_end || query[i].to_int() == 38 {
      if i > seg_start {
        let mut eq = -1
        for j = seg_start; j < i; j = j + 1 {
          if query[j].to_int() == 61 {
            eq = j
            break
          }
        }
        if eq >= 0 {
          let k = decode_url_slice(query, seg_start, eq)
          let v = decode_url_slice(query, eq + 1, i)
          pairs.push((k, v))
        } else {
          let k = decode_url_slice(query, seg_start, i)
          pairs.push((k, ""))
        }
      }
      seg_start = i + 1
    }
  }
  pairs
}

///|
/// Look up the first value for `key` (matching WHATWG `URLSearchParams.get`).
pub fn query_get(params : Array[(String, String)], key : String) -> String? {
  for pair in params {
    if pair.0 == key {
      return Some(pair.1)
    }
  }
  None
}

///|
fn is_ascii_space(cu : Int32) -> Bool {
  cu == 32 || cu == 9 || cu == 10 || cu == 13
}

///|
/// Parse a positive seed (`> 0`, flooring decimal fractions) with overflow protection.
/// Returns `None` on empty, negative, zero, non-numeric, or overflowing input.
fn parse_positive_seed(raw : String) -> UInt64? {
  let len = raw.length()
  let mut start = 0
  let mut end = len
  while start < end && is_ascii_space(raw[start].to_int()) {
    start = start + 1
  }
  while end > start && is_ascii_space(raw[end - 1].to_int()) {
    end = end - 1
  }
  if start >= end {
    return None
  }
  if raw[start].to_int() == 43 {
    // optional leading '+'
    start = start + 1
    if start >= end {
      return None
    }
  } else if raw[start].to_int() == 45 {
    // negative numbers are not > 0
    return None
  }
  let mut int_part : UInt64 = 0UL
  let mut int_digits = 0
  let mut frac_digits = 0
  let mut seen_dot = false
  let max_div10 : UInt64 = 1844674407370955161UL
  let max_mod10 : UInt64 = 5UL
  for i = start; i < end; i = i + 1 {
    let cu = raw[i].to_int()
    if cu == 46 {
      if seen_dot {
        return None
      }
      seen_dot = true
    } else if cu >= 48 && cu <= 57 {
      let d = (cu - 48).to_uint64()
      if !seen_dot {
        if int_part > max_div10 || (int_part == max_div10 && d > max_mod10) {
          return None
        }
        int_part = int_part * 10UL + d
        int_digits = int_digits + 1
      } else {
        frac_digits = frac_digits + 1
      }
    } else {
      return None
    }
  }
  if int_digits == 0 && frac_digits == 0 {
    return None
  }
  if int_part == 0UL {
    None
  } else {
    Some(int_part)
  }
}

///|
fn parse_tod_param(raw : String) -> Double? {
  match ascii_lower_string(raw) {
    "night" | "midnight" => Some(TOD_NIGHT)
    "day" | "noon" => Some(TOD_DAY)
    "twilight" | "dusk" | "sunset" => Some(TOD_TWILIGHT)
    _ => None
  }
}

///|
fn parse_flag(raw : String?) -> Bool {
  match raw {
    Some("1") | Some("true") => true
    _ => false
  }
}

///|
/// Parse URL launch query string (`?seed=&mode=&difficulty=&tod=&bench=&autostart=`)
/// into a typed `LaunchConfig` matching `parseLaunchParams()` in `main.js`.
pub fn LaunchConfig::parse(query : String) -> LaunchConfig {
  let params = parse_query_params(query)
  let seed = match query_get(params, "seed") {
    Some(s) =>
      match parse_positive_seed(s) {
        Some(v) => v
        None => DEFAULT_SEED
      }
    None => DEFAULT_SEED
  }
  let tod_override = match query_get(params, "tod") {
    Some(t) => parse_tod_param(t)
    None => None
  }
  let mode_str = match query_get(params, "mode") {
    Some(m) => ascii_lower_string(m)
    None => ""
  }
  let (game_mode, start_flying) = match mode_str {
    "creative" => (Creative, false)
    "fly" => (Creative, true)
    "survival" | "walk" | _ => (Survival, false)
  }
  let difficulty = match query_get(params, "difficulty") {
    Some(d) =>
      if ascii_lower_string(d) == "astral" {
        Astral
      } else {
        Moonmeadow
      }
    None => Moonmeadow
  }
  let open_bench = parse_flag(query_get(params, "bench"))
  let autostart = parse_flag(query_get(params, "autostart"))
  {
    seed,
    tod_override,
    game_mode,
    difficulty,
    start_flying,
    open_bench,
    autostart,
  }
}

///|
/// Serialize `LaunchConfig` to compact JSON matching the JS `parseLaunchParams()` object shape.
pub fn LaunchConfig::to_json_string(self : LaunchConfig) -> String {
  let buf = StringBuilder(capacity=160)
  buf.write_string("{\"seed\":")
  buf.write_string(self.seed.to_string())
  buf.write_string(",\"todOverride\":")
  match self.tod_override {
    Some(t) => buf.write_string(t.to_string())
    None => buf.write_string("null")
  }
  buf.write_string(",\"gameMode\":\"")
  buf.write_string(self.game_mode.to_name())
  buf.write_string("\",\"difficulty\":\"")
  buf.write_string(self.difficulty.to_name())
  buf.write_string("\",\"startFlying\":")
  buf.write_string(if self.start_flying { "true" } else { "false" })
  buf.write_string(",\"openBench\":")
  buf.write_string(if self.open_bench { "true" } else { "false" })
  buf.write_string(",\"autostart\":")
  buf.write_string(if self.autostart { "true" } else { "false" })
  buf.write_char('}')
  buf.to_string()
}

///|
/// Decision returned by `ResetGuard::request`.
#derive(Eq, Debug)
pub(all) enum ResetDecision {
  /// First R-key press (or press after window expiry): arm confirmation until `deadline_ms`.
  ArmConfirmation(Double)
  /// Confirmed regeneration (second R-key press within 2 s, or direct UI button click).
  Confirmed
}

///|
pub fn ResetDecision::is_confirmed(self : ResetDecision) -> Bool {
  match self {
    Confirmed => true
    ArmConfirmation(_) => false
  }
}

///|
/// Pure 2-second double-R confirmation state machine for world regeneration.
/// Unlike the JS `resetConfirmUntil = 0` sentinel, uses explicit `Option` timestamps
/// so timestamp `0.0` ms works cleanly without false immediate confirmation.
#derive(Eq, Debug)
pub struct ResetGuard {
  window_ms : Double
  priv mut armed_at_ms : Double?
  priv mut armed_until_ms : Double?
}

///|
pub fn ResetGuard::new() -> ResetGuard {
  ResetGuard::with_window(RESET_CONFIRM_WINDOW_MS)
}

///|
pub fn ResetGuard::with_window(window_ms : Double) -> ResetGuard {
  let safe_window = if window_ms.is_nan() ||
    window_ms.is_inf() ||
    window_ms < 0.0 {
    RESET_CONFIRM_WINDOW_MS
  } else {
    window_ms
  }
  { window_ms: safe_window, armed_at_ms: None, armed_until_ms: None, }
}

///|
pub fn ResetGuard::cancel(self : ResetGuard) -> Unit {
  self.armed_at_ms = None
  self.armed_until_ms = None
}

///|
/// Return `true` if the guard is currently armed at `now_ms`.
pub fn ResetGuard::is_armed(self : ResetGuard, now_ms : Double) -> Bool {
  if now_ms.is_nan() || now_ms.is_inf() {
    return false
  }
  match (self.armed_at_ms, self.armed_until_ms) {
    (Some(armed_at), Some(deadline)) => now_ms >= armed_at && now_ms <= deadline
    _ => false
  }
}

///|
/// Return remaining milliseconds in the confirmation window (`0.0` if disarmed or expired).
pub fn ResetGuard::remaining_ms(self : ResetGuard, now_ms : Double) -> Double {
  if now_ms.is_nan() || now_ms.is_inf() {
    return 0.0
  }
  match (self.armed_at_ms, self.armed_until_ms) {
    (Some(armed_at), Some(deadline)) =>
      if now_ms >= armed_at && now_ms <= deadline {
        deadline - now_ms
      } else {
        0.0
      }
    _ => 0.0
  }
}

///|
/// Advance the double-R confirmation state machine.
/// - `from_key = false` (explicit UI button): immediately confirms and clears any armed window.
/// - `from_key = true` (keyboard `R`): first press arms `[now_ms, now_ms + window_ms]`;
///   a second press inside that window confirms and disarms; a press after expiry re-arms.
pub fn ResetGuard::request(
  self : ResetGuard,
  now_ms : Double,
  from_key : Bool,
) -> ResetDecision {
  if !from_key {
    self.cancel()
    return Confirmed
  }
  let safe_now = if now_ms.is_nan() || now_ms.is_inf() { 0.0 } else { now_ms }
  if self.is_armed(safe_now) {
    self.cancel()
    Confirmed
  } else {
    let deadline = safe_now + self.window_ms
    self.armed_at_ms = Some(safe_now)
    self.armed_until_ms = Some(deadline)
    ArmConfirmation(deadline)
  }
}

///|
/// Deterministic pure-MoonBit replacement for `Math.floor(Math.random() * 900000) + 1000`.
/// Mixes `current_seed` and `entropy_ms` via SplitMix64 into `[1000, 900999]`, guaranteed
/// never to repeat `current_seed`.
pub fn next_regen_seed(current_seed : UInt64, entropy_ms : Double) -> UInt64 {
  let e = if entropy_ms.is_nan() || entropy_ms.is_inf() {
    0UL
  } else {
    entropy_ms.reinterpret_as_uint64()
  }
  let mut z = (current_seed ^ (e * 0x9E3779B97F4A7C15UL)) + 0x9E3779B97F4A7C15UL
  z = (z ^ (z >> 30)) * 0xBF58476D1CE4E5B9UL
  z = (z ^ (z >> 27)) * 0x94D049BB133111EBUL
  z = z ^ (z >> 31)
  let candidate = REGEN_SEED_MIN + z % REGEN_SEED_SPAN
  if candidate == current_seed {
    REGEN_SEED_MIN + (z + 1UL) % REGEN_SEED_SPAN
  } else {
    candidate
  }
}
