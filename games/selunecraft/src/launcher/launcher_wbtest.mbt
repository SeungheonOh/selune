///|
/// White-box unit tests for `hoskinson/selunecraft/src/launcher`.
/// Covers seed sanitization & `[0..2147483647]` clamping, preset seed resolution,
/// canonical URL query ordering (`seed`, `mode`, `difficulty`, `tod`, `bench`, `autostart=1`),
/// daytime (`tod=day`) and survival defaults, URL percent-encoding, stage badge formatting,
/// and `midnight` <-> `vellum` theme toggling.

///|
test "sanitize_seed parses valid seeds and defaults invalid input to 42" {
  assert_eq(sanitize_seed("42"), 42)
  assert_eq(sanitize_seed("1337"), 1337)
  assert_eq(sanitize_seed("777"), 777)
  assert_eq(sanitize_seed("0"), 0)
  assert_eq(sanitize_seed("-0"), 0)
  assert_eq(sanitize_seed("000042"), 42)
  assert_eq(sanitize_seed("0000000000000000000000"), 0)
  assert_eq(sanitize_seed(""), 42)
  assert_eq(sanitize_seed("   "), 42)
  assert_eq(sanitize_seed("abc"), 42)
  assert_eq(sanitize_seed("-"), 42)
  assert_eq(sanitize_seed("---"), 42)
  assert_eq(sanitize_seed("--42"), 42)
}

///|
test "sanitize_seed strips non-digits, takes abs, and clamps to [0..2147483647]" {
  assert_eq(sanitize_seed("  1337 "), 1337)
  assert_eq(sanitize_seed("seed: 777!"), 777)
  assert_eq(sanitize_seed("12,345"), 12345)
  assert_eq(sanitize_seed("-42"), 42)
  assert_eq(sanitize_seed("-98765"), 98765)
  assert_eq(sanitize_seed("a-b123"), 123)
  assert_eq(sanitize_seed("12-34"), 12)
  assert_eq(sanitize_seed("2147483647"), 2147483647)
  assert_eq(sanitize_seed("2147483648"), 2147483647)
  assert_eq(sanitize_seed("-2147483648"), 2147483647)
  assert_eq(sanitize_seed("-2147483649"), 2147483647)
  assert_eq(sanitize_seed("99999999999999999999999999"), 2147483647)
  assert_eq(sanitize_seed("1e5"), 15)
  assert_eq(lc_sanitize_seed("2147483649"), 2147483647)
  assert_eq(lc_sanitize_seed("-7"), 7)
}

///|
test "clamp_seed and clamp_seed_i64 enforce [0..2147483647] bounds" {
  assert_eq(clamp_seed(0), 0)
  assert_eq(clamp_seed(42), 42)
  assert_eq(clamp_seed(2147483647), 2147483647)
  assert_eq(clamp_seed(-1), 0)
  assert_eq(clamp_seed(-2147483648), 0)
  assert_eq(clamp_seed_i64(-100L), 0)
  assert_eq(clamp_seed_i64(0L), 0)
  assert_eq(clamp_seed_i64(2147483647L), 2147483647)
  assert_eq(clamp_seed_i64(2147483648L), 2147483647)
  assert_eq(clamp_seed_i64(999999999999L), 2147483647)
}

///|
test "build_launch_url enforces exact canonical query order" {
  // Matches verifier.mbt assertion exactly
  let full = lc_build_url(
    "web/index.html", 1337, "creative", "astral", "twilight", true,
  )
  assert_eq(
    full, "web/index.html?seed=1337&mode=creative&difficulty=astral&tod=twilight&bench=1&autostart=1",
  )

  // Optional params omitted when empty/false, preserving order of remaining keys
  let minimal = build_launch_url(
    "web/index.html", 77, "creative", "", "night", true,
  )
  assert_eq(
    minimal, "web/index.html?seed=77&mode=creative&tod=night&bench=1&autostart=1",
  )

  let no_bench = build_launch_url(
    "web/index.html", 42, "survival", "moonmeadow", "day", false,
  )
  assert_eq(
    no_bench, "web/index.html?seed=42&mode=survival&difficulty=moonmeadow&tod=day&autostart=1",
  )

  let neither = build_launch_url(
    "web/index.html", 0, "survival", "", "day", false,
  )
  assert_eq(neither, "web/index.html?seed=0&mode=survival&tod=day&autostart=1")
}

///|
test "build_launch_url applies daytime tod=day, survival mode, and base URL defaults" {
  let default_url = lc_build_url("", 42, "", "moonmeadow", "", false)
  assert_eq(
    default_url, "web/index.html?seed=42&mode=survival&difficulty=moonmeadow&tod=day&autostart=1",
  )

  let cfg = LauncherConfig::default()
  assert_eq(cfg.seed, 42)
  assert_eq(cfg.mode, "survival")
  assert_eq(cfg.difficulty, "moonmeadow")
  assert_eq(cfg.tod, "day")
  assert_eq(cfg.bench, false)
  assert_eq(
    format_query_params(cfg),
    "seed=42&mode=survival&difficulty=moonmeadow&tod=day&autostart=1",
  )

  // Negative seed clamps to 0 in URL builder
  let clamped = lc_build_url("web/index.html", -99, "", "", "", false)
  assert_eq(clamped, "web/index.html?seed=0&mode=survival&tod=day&autostart=1")
}

///|
test "build_launch_url handles custom base URLs and query encoding safely" {
  let custom_base = build_launch_url(
    "/play/index.html", 777, "creative", "astral", "day", false,
  )
  assert_eq(
    custom_base, "/play/index.html?seed=777&mode=creative&difficulty=astral&tod=day&autostart=1",
  )

  let existing_q = build_launch_url(
    "web/index.html?v=2", 42, "survival", "", "day", false,
  )
  assert_eq(
    existing_q, "web/index.html?v=2&seed=42&mode=survival&tod=day&autostart=1",
  )

  let trailing_q = build_launch_url(
    "web/index.html?", 42, "survival", "", "day", false,
  )
  assert_eq(
    trailing_q, "web/index.html?seed=42&mode=survival&tod=day&autostart=1",
  )

  // Special characters and UTF-8 (2-byte + 4-byte) encode per WHATWG URLSearchParams rules
  assert_eq(encode_query_component("hello world"), "hello+world")
  assert_eq(encode_query_component("a&b=c?d#e%f"), "a%26b%3Dc%3Fd%23e%25f")
  assert_eq(encode_query_component("Az09*-._"), "Az09*-._")
  assert_eq(encode_query_component("Selûne"), "Sel%C3%BBne")
  assert_eq(encode_query_component("🌙"), "%F0%9F%8C%99")

  let encoded_url = lc_format_query(42, "custom mode", "a&b=1", "day", false)
  assert_eq(
    encoded_url, "seed=42&mode=custom+mode&difficulty=a%26b%3D1&tod=day&autostart=1",
  )
}

///|
test "stage_badge_text formats seed, mode, difficulty, time-of-day, and bench" {
  assert_eq(
    lc_stage_badge(42, "survival", "moonmeadow", "day", false),
    "Seed 42 · Survival · Moonmeadow · Sunlit Day",
  )
  assert_eq(
    lc_stage_badge(1337, "creative", "astral", "twilight", true),
    "Seed 1337 · Creative · Astral · Twilight · Bench",
  )
  assert_eq(
    stage_badge_text(777, "walk", "", "night", false),
    "Seed 777 · Walk · Astral Midnight",
  )
  assert_eq(
    stage_badge_text(0, "fly", "", "day", true),
    "Seed 0 · Fly · Sunlit Day · Bench",
  )
  // Empty mode/tod default to Survival and Sunlit Day
  assert_eq(
    stage_badge_text(42, "", "", "", false),
    "Seed 42 · Survival · Sunlit Day",
  )
  // Unknown labels pass through verbatim, matching launcher.js fallback
  assert_eq(
    stage_badge_text(99, "hardcore", "eclipse", "dawn", false),
    "Seed 99 · hardcore · eclipse · dawn",
  )
}

///|
test "toggle_theme and theme helpers switch cleanly between midnight and vellum" {
  assert_eq(normalize_theme("midnight"), "midnight")
  assert_eq(normalize_theme("vellum"), "vellum")
  assert_eq(normalize_theme(""), "midnight")
  assert_eq(normalize_theme("unknown"), "midnight")
  assert_eq(lc_normalize_theme("vellum"), "vellum")

  // Full cycle midnight -> vellum -> midnight
  let t0 = normalize_theme("")
  let t1 = lc_toggle_theme(t0)
  let t2 = lc_toggle_theme(t1)
  assert_eq(t0, "midnight")
  assert_eq(t1, "vellum")
  assert_eq(t2, "midnight")

  // Button label shows target theme; aria-pressed matches is_vellum
  assert_eq(lc_theme_label("midnight"), "Vellum")
  assert_eq(lc_theme_label("vellum"), "Midnight")
  assert_eq(theme_is_vellum("midnight"), false)
  assert_eq(theme_is_vellum("vellum"), true)
}

///|
test "preset_seed resolves 42, 1337, 777, random, and custom seeds" {
  assert_eq(lc_preset_seed("42", 0.5), 42)
  assert_eq(lc_preset_seed("1337", 0.5), 1337)
  assert_eq(lc_preset_seed("777", 0.5), 777)
  assert_eq(lc_preset_seed("  1337 ", 0.0), 1337)

  // Deterministic unit float mapping matching 100 + Math.floor(r * 999899)
  assert_eq(lc_preset_seed("random", 0.0), 100)
  assert_eq(lc_preset_seed("random", 0.5), 500049)
  assert_eq(lc_preset_seed("random", 0.9999999), 999998)
  assert_eq(lc_preset_seed("random", 1.0), 999998)

  // Out-of-domain rand_unit uses pure PRNG fallback in [100..999998]
  let r1 = lc_preset_seed("random", -1.0)
  let r2 = lc_preset_seed("random", -1.0)
  assert_true(r1 >= 100 && r1 <= 999998)
  assert_true(r2 >= 100 && r2 <= 999998)
  assert_true(r1 != r2)

  // Custom numeric or invalid presets fall back to sanitize_seed
  assert_eq(preset_seed("2026", 0.0), 2026)
  assert_eq(preset_seed(" 🌙1337 ", 0.0), 1337)
  assert_eq(preset_seed("", 0.0), 42)
  assert_eq(preset_seed("999999999999", 0.0), 2147483647)

  // Preset highlight matching
  assert_eq(lc_is_preset_active("42", 42), true)
  assert_eq(lc_is_preset_active("1337", 42), false)
  assert_eq(lc_is_preset_active("random", 42), false)
}
