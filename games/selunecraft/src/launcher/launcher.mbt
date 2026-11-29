///|
/// Pure MoonBit 1.0 RC1 SelûneCraft Launcher Controller.
/// Replaces the pure business rules of `games/selunecraft/launcher.js` with
/// zero-dependency MoonBit compiled directly to JS ESM:
/// - Seed sanitization & clamping (`[0..2147483647]`, default `42`)
/// - Preset seed resolution (`42`, `1337`, `777`, `random` in `[100..999998]`)
/// - Launch URL & query-parameter formatting (`seed`, `mode`, `difficulty`, `tod`, `bench`, `autostart=1`)
/// - Daytime default (`tod=day`), survival default (`mode=survival`)
/// - Embedded stage badge formatting (`Seed N · Mode [· Difficulty] · Time [· Bench]`)
/// - Theme persistence & toggling (`midnight` <-> `vellum`)

///|
pub const THEME_KEY : String = "selunecraft-launcher-theme"

///|
pub const THEME_MIDNIGHT : String = "midnight"

///|
pub const THEME_VELLUM : String = "vellum"

///|
pub const DEFAULT_BASE_URL : String = "web/index.html"

///|
pub const DEFAULT_SEED : Int32 = 42

///|
pub const MIN_SEED : Int32 = 0

///|
pub const MAX_SEED : Int32 = 2147483647

///|
pub const DEFAULT_MODE : String = "survival"

///|
pub const DEFAULT_DIFFICULTY : String = "moonmeadow"

///|
pub const DEFAULT_TOD : String = "day"

///|
pub const RANDOM_SEED_MIN : Int32 = 100

///|
pub const RANDOM_SEED_SPAN : Int32 = 999899

///|
/// Structured launcher launch configuration matching `readConfig()` in `launcher.js`.
#derive(Eq, Debug)
pub struct LauncherConfig {
  seed : Int32
  mode : String
  difficulty : String
  tod : String
  bench : Bool
}

///|
/// Default launcher configuration: seed 42, Survival, Moonmeadow, daytime (`tod=day`), bench off.
pub fn LauncherConfig::default() -> LauncherConfig {
  {
    seed: DEFAULT_SEED,
    mode: DEFAULT_MODE,
    difficulty: DEFAULT_DIFFICULTY,
    tod: DEFAULT_TOD,
    bench: false,
  }
}

///|
/// Construct a normalized `LauncherConfig` with seed clamped to `[0..2147483647]`
/// and empty `mode`/`tod` resolved to `"survival"` / `"day"`.
pub fn LauncherConfig::new(
  seed : Int32,
  mode : String,
  difficulty : String,
  tod : String,
  bench : Bool,
) -> LauncherConfig {
  {
    seed: clamp_seed(seed),
    mode: resolve_mode(mode),
    difficulty,
    tod: resolve_tod(tod),
    bench,
  }
}

///|
/// Internal pure xorshift32 PRNG fallback used only if `preset_seed("random", rand_unit)`
/// is invoked with an out-of-domain (`< 0` / `NaN` / JS `undefined`) `rand_unit`.
let prng_state : Ref[UInt32] = { val: 0x5E10_4EC7U, }

///|
fn next_prng_u32() -> UInt32 {
  let mut x = prng_state.val
  if x == 0U {
    x = 0x5E10_4EC7U
  }
  x = x ^ (x << 13)
  x = x ^ (x >> 17)
  x = x ^ (x << 5)
  prng_state.val = x
  x
}

///|
/// Clamp a 32-bit signed integer seed into `[0..2147483647]`.
pub fn clamp_seed(seed : Int32) -> Int32 {
  if seed < MIN_SEED {
    MIN_SEED
  } else if seed > MAX_SEED {
    MAX_SEED
  } else {
    seed
  }
}

///|
/// Clamp an arbitrary 64-bit integer seed into `[0..2147483647]`.
pub fn clamp_seed_i64(seed : Int64) -> Int32 {
  let min64 = MIN_SEED.to_int64()
  let max64 = MAX_SEED.to_int64()
  if seed < min64 {
    MIN_SEED
  } else if seed > max64 {
    MAX_SEED
  } else {
    seed.to_int()
  }
}

///|
/// Sanitize a raw seed input string with exact parity to `sanitizeSeed(raw)` in `launcher.js`:
/// 1. Strip every character other than ASCII `'0'..'9'` and `'-'`.
/// 2. Parse base-10 integer prefix (optional single leading `'-'`, stops at any later `'-'`).
/// 3. Return `42` (`DEFAULT_SEED`) if no valid integer digits are present.
/// 4. Take absolute value and clamp into `[0..2147483647]` without integer overflow.
pub fn sanitize_seed(raw : String) -> Int32 {
  let max64 = MAX_SEED.to_int64()
  // state 0 = before any digit or '-', state 1 = saw single leading '-', state 2 = reading digits
  let mut state = 0
  let mut acc : Int64 = 0L
  for i in 0..<raw.length() {
    let cu = raw[i].to_int()
    if cu == 45 {
      // '-'
      if state == 0 {
        state = 1
      } else if state == 1 {
        // Double leading minus "--..." -> parseInt yields NaN -> default 42
        return DEFAULT_SEED
      } else {
        // '-' after digits terminates parseInt prefix
        break
      }
    } else if cu >= 48 && cu <= 57 {
      // '0'..'9'
      let digit = (cu - 48).to_int64()
      if state != 2 {
        state = 2
        acc = digit
      } else if acc < max64 {
        let next = acc * 10L + digit
        acc = if next >= max64 { max64 } else { next }
      }
    }
    // Any non-digit, non-minus character is stripped.
  }
  if state != 2 {
    DEFAULT_SEED
  } else {
    acc.to_int()
  }
}

///|
/// Resolve a seed preset chip (`"42"`, `"1337"`, `"777"`, `"random"`) or fallback raw seed.
/// For `"random"`, `rand_unit` in `[0.0, 1.0)` deterministically maps to
/// `100 + floor(rand_unit * 999899)` (range `[100..999998]`, matching `launcher.js`).
/// Values `>= 1.0` clamp to `999998`; `< 0.0`, `NaN`, or JS `undefined` advance the
/// built-in pure xorshift32 fallback so callers always receive a valid seed in `[100..999998]`.
pub fn preset_seed(preset : String, rand_unit : Double) -> Int32 {
  let key = trim_ascii_ws(preset)
  match key {
    "42" => 42
    "1337" => 1337
    "777" => 777
    "random" | "RANDOM" | "Random" => random_seed_from_unit(rand_unit)
    _ => sanitize_seed(preset)
  }
}

///|
fn random_seed_from_unit(rand_unit : Double) -> Int32 {
  let max_offset = RANDOM_SEED_SPAN - 1
  if rand_unit >= 0.0 && rand_unit < 1.0 {
    let raw_off = (rand_unit * RANDOM_SEED_SPAN.to_double()).to_int()
    let off = if raw_off < 0 {
      0
    } else if raw_off > max_offset {
      max_offset
    } else {
      raw_off
    }
    RANDOM_SEED_MIN + off
  } else if rand_unit >= 1.0 {
    RANDOM_SEED_MIN + max_offset
  } else {
    let span_u = RANDOM_SEED_SPAN.reinterpret_as_uint()
    RANDOM_SEED_MIN + (next_prng_u32() % span_u).reinterpret_as_int()
  }
}

///|
/// Check whether a preset chip's `data-seed-preset` attribute matches the active seed
/// (matching `syncPresetHighlights` in `launcher.js`).
pub fn is_preset_active(preset : String, seed : Int32) -> Bool {
  preset == clamp_seed(seed).to_string()
}

///|
/// Normalize a theme identifier to `"vellum"` or `"midnight"` (default `"midnight"`).
pub fn normalize_theme(raw : String) -> String {
  if raw == THEME_VELLUM {
    THEME_VELLUM
  } else {
    THEME_MIDNIGHT
  }
}

///|
/// Toggle launcher color theme between `"midnight"` and `"vellum"`.
pub fn toggle_theme(current : String) -> String {
  if normalize_theme(current) == THEME_VELLUM {
    THEME_MIDNIGHT
  } else {
    THEME_VELLUM
  }
}

///|
/// Return the theme toggle button label (`"Midnight"` when active theme is Vellum,
/// `"Vellum"` when active theme is Midnight), matching `applyTheme` in `launcher.js`.
pub fn theme_button_label(theme : String) -> String {
  if normalize_theme(theme) == THEME_VELLUM {
    "Midnight"
  } else {
    "Vellum"
  }
}

///|
/// Return `true` iff the normalized theme is `"vellum"` (`aria-pressed` on `#theme-toggle`).
pub fn theme_is_vellum(theme : String) -> Bool {
  normalize_theme(theme) == THEME_VELLUM
}

///|
/// Resolve mode with default `"survival"` when empty.
pub fn resolve_mode(mode : String) -> String {
  if mode == "" {
    DEFAULT_MODE
  } else {
    mode
  }
}

///|
/// Resolve time-of-day with daytime default `"day"` when empty.
pub fn resolve_tod(tod : String) -> String {
  if tod == "" {
    DEFAULT_TOD
  } else {
    tod
  }
}

///|
/// Resolve game base URL with default `"web/index.html"` when empty.
pub fn resolve_base_url(base_url : String) -> String {
  if base_url == "" {
    DEFAULT_BASE_URL
  } else {
    base_url
  }
}

///|
/// Human-readable mode label matching `MODE_LABELS` in `launcher.js`.
pub fn mode_label(mode : String) -> String {
  let resolved = resolve_mode(mode)
  match resolved {
    "survival" => "Survival"
    "creative" => "Creative"
    "walk" => "Walk"
    "fly" => "Fly"
    _ => resolved
  }
}

///|
/// Human-readable time-of-day label matching `TOD_LABELS` in `launcher.js`.
pub fn tod_label(tod : String) -> String {
  let resolved = resolve_tod(tod)
  match resolved {
    "day" => "Sunlit Day"
    "twilight" => "Twilight"
    "night" => "Astral Midnight"
    _ => resolved
  }
}

///|
/// Human-readable difficulty label matching `DIFF_LABELS` in `launcher.js`.
/// Returns `""` when difficulty is omitted.
pub fn difficulty_label(difficulty : String) -> String {
  match difficulty {
    "" => ""
    "moonmeadow" => "Moonmeadow"
    "astral" => "Astral"
    _ => difficulty
  }
}

///|
/// Encode a single query component using WHATWG `application/x-www-form-urlencoded`
/// byte serialization (exact match for JS `URLSearchParams.toString()`).
pub fn encode_query_component(value : String) -> String {
  let buf = StringBuilder(capacity=value.length() + 8)
  for ch in value {
    let cp = ch.to_int()
    if cp == 0x20 {
      buf.write_char('+')
    } else if is_urlencoded_unreserved(cp) {
      buf.write_char(ch)
    } else if cp < 0x80 {
      write_pct_byte(buf, cp)
    } else if cp < 0x800 {
      write_pct_byte(buf, 0xC0 | (cp >> 6))
      write_pct_byte(buf, 0x80 | (cp & 0x3F))
    } else if cp < 0x10000 {
      write_pct_byte(buf, 0xE0 | (cp >> 12))
      write_pct_byte(buf, 0x80 | ((cp >> 6) & 0x3F))
      write_pct_byte(buf, 0x80 | (cp & 0x3F))
    } else {
      write_pct_byte(buf, 0xF0 | (cp >> 18))
      write_pct_byte(buf, 0x80 | ((cp >> 12) & 0x3F))
      write_pct_byte(buf, 0x80 | ((cp >> 6) & 0x3F))
      write_pct_byte(buf, 0x80 | (cp & 0x3F))
    }
  }
  buf.to_string()
}

///|
fn is_urlencoded_unreserved(cp : Int32) -> Bool {
  (cp >= 0x30 && cp <= 0x39) || // 0-9
  (cp >= 0x41 && cp <= 0x5A) || // A-Z
  (cp >= 0x61 && cp <= 0x7A) || // a-z
  cp == 0x2A || // *
  cp == 0x2D || // -
  cp == 0x2E || // .
  cp == 0x5F // _
}

///|
fn hex_upper(nibble : Int32) -> Char {
  let v = nibble & 0xF
  if v < 10 {
    Int32::unsafe_to_char(48 + v)
  } else {
    Int32::unsafe_to_char(55 + v)
  }
}

///|
fn write_pct_byte(buf : StringBuilder, byte : Int32) -> Unit {
  let b = byte & 0xFF
  buf.write_char('%')
  buf.write_char(hex_upper(b >> 4))
  buf.write_char(hex_upper(b & 0xF))
}

///|
fn trim_ascii_ws(s : String) -> String {
  let len = s.length()
  let mut start = 0
  while start < len && is_ascii_ws(s[start].to_int()) {
    start = start + 1
  }
  let mut end = len
  while end > start && is_ascii_ws(s[end - 1].to_int()) {
    end = end - 1
  }
  if start == 0 && end == len {
    return s
  }
  s.clamped_view(start~, end~).to_owned()
}

///|
fn is_ascii_ws(cu : Int32) -> Bool {
  cu == 0x20 || cu == 0x09 || cu == 0x0A || cu == 0x0D
}

///|
fn has_query_separator(s : String) -> Bool {
  for i in 0..<s.length() {
    if s[i].to_int() == 63 {
      // '?'
      return true
    }
  }
  false
}

///|
/// Format URL query parameters in exact canonical order:
/// `seed=<n>&mode=<m>[&difficulty=<d>]&tod=<t>[&bench=1]&autostart=1`
pub fn format_query_params(cfg : LauncherConfig) -> String {
  let seed = clamp_seed(cfg.seed)
  let mode = resolve_mode(cfg.mode)
  let tod = resolve_tod(cfg.tod)
  let buf = StringBuilder(capacity=96)
  buf.write_string("seed=")
  buf.write_string(seed.to_string())
  buf.write_string("&mode=")
  buf.write_string(encode_query_component(mode))
  if cfg.difficulty != "" {
    buf.write_string("&difficulty=")
    buf.write_string(encode_query_component(cfg.difficulty))
  }
  buf.write_string("&tod=")
  buf.write_string(encode_query_component(tod))
  if cfg.bench {
    buf.write_string("&bench=1")
  }
  buf.write_string("&autostart=1")
  buf.to_string()
}

///|
/// Build the full launch URL with canonical query parameter order and `tod=day` default:
/// `<base_url>?seed=<seed>&mode=<mode>[&difficulty=<diff>]&tod=<tod>[&bench=1]&autostart=1`
pub fn build_launch_url(
  base_url : String,
  seed : Int32,
  mode : String,
  difficulty : String,
  tod : String,
  bench : Bool,
) -> String {
  let base = resolve_base_url(base_url)
  let cfg = LauncherConfig::new(seed, mode, difficulty, tod, bench)
  let query = format_query_params(cfg)
  let len = base.length()
  let last = base[len - 1].to_int()
  if last == 63 || last == 38 {
    // base already ends with '?' or '&'
    base + query
  } else if has_query_separator(base) {
    base + "&" + query
  } else {
    base + "?" + query
  }
}

///|
/// Build the embedded stage badge caption matching `openEmbeddedStage()` in `launcher.js`:
/// `Seed <seed> · <Mode>[ · <Difficulty>] · <TimeOfDay>[ · Bench]`
pub fn stage_badge_text(
  seed : Int32,
  mode : String,
  difficulty : String,
  tod : String,
  bench : Bool,
) -> String {
  let s = clamp_seed(seed)
  let mode_txt = mode_label(mode)
  let diff_txt = difficulty_label(difficulty)
  let tod_txt = tod_label(tod)
  let buf = StringBuilder(capacity=64)
  buf.write_string("Seed ")
  buf.write_string(s.to_string())
  buf.write_string(" · ")
  buf.write_string(mode_txt)
  if diff_txt != "" {
    buf.write_string(" · ")
    buf.write_string(diff_txt)
  }
  buf.write_string(" · ")
  buf.write_string(tod_txt)
  if bench {
    buf.write_string(" · Bench")
  }
  buf.to_string()
}

///|
/// JS ESM export: sanitize raw seed input string into `[0..2147483647]` (default `42`).
#export_name("lc_sanitize_seed")
pub fn lc_sanitize_seed(raw : String) -> Int32 {
  sanitize_seed(raw)
}

///|
/// JS ESM export: build launch URL with exact query order and `tod=day` default.
#export_name("lc_build_url")
pub fn lc_build_url(
  base_url : String,
  seed : Int32,
  mode : String,
  difficulty : String,
  tod : String,
  bench : Bool,
) -> String {
  build_launch_url(base_url, seed, mode, difficulty, tod, bench)
}

///|
/// JS ESM export: format embedded stage seed/mode/difficulty/tod/bench badge text.
#export_name("lc_stage_badge")
pub fn lc_stage_badge(
  seed : Int32,
  mode : String,
  difficulty : String,
  tod : String,
  bench : Bool,
) -> String {
  stage_badge_text(seed, mode, difficulty, tod, bench)
}

///|
/// JS ESM export: toggle color theme between `"midnight"` and `"vellum"`.
#export_name("lc_toggle_theme")
pub fn lc_toggle_theme(current : String) -> String {
  toggle_theme(current)
}

///|
/// JS ESM export: resolve a preset chip (`"42"`, `"1337"`, `"777"`, `"random"`) into a seed.
#export_name("lc_preset_seed")
pub fn lc_preset_seed(preset : String, rand_unit : Double) -> Int32 {
  preset_seed(preset, rand_unit)
}

///|
/// JS ESM export: normalize stored theme value (`"vellum"` or `"midnight"`).
#export_name("lc_normalize_theme")
pub fn lc_normalize_theme(raw : String) -> String {
  normalize_theme(raw)
}

///|
/// JS ESM export: compute `#theme-toggle` button label (`"Midnight"` or `"Vellum"`).
#export_name("lc_theme_label")
pub fn lc_theme_label(theme : String) -> String {
  theme_button_label(theme)
}

///|
/// JS ESM export: check if a preset chip should be marked `aria-pressed="true"`.
#export_name("lc_is_preset_active")
pub fn lc_is_preset_active(preset : String, seed : Int32) -> Bool {
  is_preset_active(preset, seed)
}

///|
/// JS ESM export: format standalone query string (`seed=...&autostart=1`).
#export_name("lc_format_query")
pub fn lc_format_query(
  seed : Int32,
  mode : String,
  difficulty : String,
  tod : String,
  bench : Bool,
) -> String {
  format_query_params(LauncherConfig::new(seed, mode, difficulty, tod, bench))
}
