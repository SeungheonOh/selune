///|
/// Pure MoonBit 1.0 RC1 (`--target js`) protocol, typed CLI parser,
/// request/response JSON telemetry serializer, CDP/HTTP command builder,
/// and smooth look/move step generator for the SelûneCraft v2 GPU Agent Player.
///
/// Zero FFI in this file: all CLI parsing, validation, JSON serialization,
/// URL/MIME/Chromium config building, CDP command synthesis, and look/move
/// math execute in pure MoonBit.

///|
pub let default_port : Int32 = 9101

///|
pub let default_seed : Int32 = 42

///|
pub let default_width : Int32 = 1280

///|
pub let default_height : Int32 = 720

///|
pub let default_sample_ms : Int32 = 600

///|
pub let default_look_steps : Int32 = 20

///|
pub let min_look_steps : Int32 = 1

///|
pub let max_look_steps : Int32 = 120

///|
pub let default_move_ms : Int32 = 800

///|
pub let min_move_ms : Int32 = 50

///|
pub let max_move_ms : Int32 = 10000

///|
pub let default_hold_ms : Int32 = 0

///|
pub let min_hold_ms : Int32 = 0

///|
pub let max_hold_ms : Int32 = 20000

///|
pub let default_http_timeout_ms : Int32 = 30000

///|
pub let health_poll_timeout_ms : Int32 = 25000

///|
pub let health_poll_interval_ms : Int32 = 250

///|
pub let health_request_timeout_ms : Int32 = 2000

///|
pub let look_drag_frame_ms : Int32 = 16

///|
pub let move_settle_ms : Int32 = 80

///|
pub fn usage_text() -> String {
  "Usage: agent-player <start|enter|hud|audio|look|move|press|click|screenshot|eval|stop> --port N [options]\n" +
  "Subcommands:\n" +
  "  start       --port 9101 [--seed 42] [--mode survival|creative] [--difficulty moonmeadow|astral] [--tod NAME] [--autostart] [--width 1280] [--height 720] [--headed] [--no-gesture-autoplay] [--url URL]\n" +
  "  enter       --port 9101\n" +
  "  hud         --port 9101\n" +
  "  audio       --port 9101 [--sample-ms 600]\n" +
  "  look        --port 9101 --dx 180 --dy -30 [--steps 20] [--mode drag|locked]\n" +
  "  move        --port 9101 --keys KeyW [--ms 800]\n" +
  "  press       --port 9101 --key KeyT\n" +
  "  click       --port 9101 [--button left|right] [--hold-ms 0] [--x 640] [--y 360] [--locked]\n" +
  "  screenshot  --port 9101 --out /path/to/shot.png\n" +
  "  eval        --port 9101 --expr \"window.__SELUNECRAFT__.getState()\"\n" +
  "  stop        --port 9101"
}

///|
#derive(Eq, Debug)
pub(all) enum GameMode {
  Survival
  Creative
}

///|
pub fn GameMode::to_wire(self : GameMode) -> String {
  match self {
    Survival => "survival"
    Creative => "creative"
  }
}

///|
pub fn GameMode::from_wire(s : String) -> GameMode? {
  match s.to_lower() {
    "survival" => Some(Survival)
    "creative" => Some(Creative)
    _ => None
  }
}

///|
#derive(Eq, Debug)
pub(all) enum Difficulty {
  Moonmeadow
  Astral
}

///|
pub fn Difficulty::to_wire(self : Difficulty) -> String {
  match self {
    Moonmeadow => "moonmeadow"
    Astral => "astral"
  }
}

///|
pub fn Difficulty::from_wire(s : String) -> Difficulty? {
  match s.to_lower() {
    "moonmeadow" => Some(Moonmeadow)
    "astral" => Some(Astral)
    _ => None
  }
}

///|
#derive(Eq, Debug)
pub(all) enum LookMode {
  Drag
  Locked
}

///|
pub fn LookMode::to_wire(self : LookMode) -> String {
  match self {
    Drag => "drag"
    Locked => "locked"
  }
}

///|
pub fn LookMode::from_wire(s : String) -> LookMode? {
  match s.to_lower() {
    "drag" => Some(Drag)
    "locked" => Some(Locked)
    _ => None
  }
}

///|
#derive(Eq, Debug)
pub(all) enum MouseButton {
  Left
  Right
}

///|
pub fn MouseButton::to_wire(self : MouseButton) -> String {
  match self {
    Left => "left"
    Right => "right"
  }
}

///|
pub fn MouseButton::from_wire(s : String) -> MouseButton? {
  match s.to_lower() {
    "left" => Some(Left)
    "right" => Some(Right)
    _ => None
  }
}

///|
pub fn MouseButton::dom_code(self : MouseButton) -> Int32 {
  match self {
    Left => 0
    Right => 2
  }
}

///|
pub fn MouseButton::cdp_buttons_mask(self : MouseButton) -> Int32 {
  match self {
    Left => 1
    Right => 2
  }
}

///|
#derive(Eq, Debug)
pub(all) struct StartOptions {
  port : Int32
  seed : Int32
  mode : GameMode
  difficulty : Difficulty
  tod : String
  autostart : Bool
  width : Int32
  height : Int32
  url : String?
  headed : Bool
  no_gesture_autoplay : Bool
}

///|
pub fn StartOptions::default() -> StartOptions {
  {
    port: default_port,
    seed: default_seed,
    mode: Survival,
    difficulty: Moonmeadow,
    tod: "",
    autostart: false,
    width: default_width,
    height: default_height,
    url: None,
    headed: false,
    no_gesture_autoplay: false,
  }
}

///|
#derive(Eq, Debug)
pub(all) enum PlayerCommand {
  Help
  Start(StartOptions)
  Daemon(StartOptions)
  Enter(port~ : Int32)
  Hud(port~ : Int32)
  Audio(port~ : Int32, sample_ms~ : Int32)
  Look(
    port~ : Int32,
    dx~ : Double,
    dy~ : Double,
    steps~ : Int32,
    mode~ : LookMode,
  )
  Move(port~ : Int32, keys~ : Array[String], ms~ : Int32)
  Press(port~ : Int32, key~ : String)
  Click(
    port~ : Int32,
    button~ : MouseButton,
    hold_ms~ : Int32,
    x~ : Double?,
    y~ : Double?,
    locked~ : Bool,
  )
  Screenshot(port~ : Int32, out~ : String)
  Eval(port~ : Int32, expr~ : String)
  Stop(port~ : Int32)
}

///|
#derive(Eq, Debug)
pub(all) enum CliError {
  UnknownCommand(String)
  InvalidInt(String, String)
  InvalidNumber(String, String)
  InvalidEnum(String, String, String)
  InvalidPort(Int32)
}

///|
pub fn format_cli_error(err : CliError) -> String {
  match err {
    UnknownCommand(cmd) => "Unknown command: " + cmd
    InvalidInt(flag, raw) => "Invalid integer for --" + flag + ": " + raw
    InvalidNumber(flag, raw) => "Invalid number for --" + flag + ": " + raw
    InvalidEnum(flag, raw, expected) =>
      "Invalid value for --" +
      flag +
      ": '" +
      raw +
      "' (expected " +
      expected +
      ")"
    InvalidPort(p) => "Invalid port: " + p.to_string() + " (expected 1..65535)"
  }
}

///|
#derive(Eq, Debug)
pub(all) enum RawFlagValue {
  FlagBool(Bool)
  FlagStr(String)
}

///|
#derive(Eq, Debug)
pub(all) struct ParsedRawArgs {
  cmd : String
  opts : Map[String, RawFlagValue]
}

///|
/// Parse raw CLI tokens (after executable & script path), matching `agent-player.mjs`:
/// - `--key=value`
/// - `--key value` (when next token does not start with `"--"`, allowing negative numbers like `--dy -30`)
/// - `--flag` (boolean true)
pub fn parse_raw_args(argv : Array[String]) -> ParsedRawArgs {
  let cmd = if argv.length() > 0 { argv[0] } else { "help" }
  let opts : Map[String, RawFlagValue] = Map([])
  let mut i = 1
  while i < argv.length() {
    let a = argv[i]
    match a.strip_prefix("--") {
      Some(rest) => {
        let rest_str = rest.to_owned()
        match rest_str.split_once("=") {
          Some((k, v)) => opts.set(k.to_owned(), FlagStr(v.to_owned()))
          None =>
            if i + 1 < argv.length() && !argv[i + 1].has_prefix("--") {
              i = i + 1
              opts.set(rest_str, FlagStr(argv[i]))
            } else {
              opts.set(rest_str, FlagBool(true))
            }
        }
      }
      None => ()
    }
    i = i + 1
  }
  { cmd, opts, }
}

///|
fn parse_int_opt(raw : String) -> Int32? {
  let trimmed = raw.trim().to_owned()
  if trimmed.length() == 0 {
    return None
  }
  Some(@string.parse_int(trimmed)) catch {
    _ => None
  }
}

///|
fn parse_double_opt(raw : String) -> Double? {
  let trimmed = raw.trim().to_owned()
  if trimmed.length() == 0 {
    return None
  }
  Some(@string.parse_double(trimmed)) catch {
    _ => None
  }
}

///|
fn opt_string(
  opts : Map[String, RawFlagValue],
  key : String,
  fallback : String,
) -> String {
  match opts.get(key) {
    Some(FlagStr(s)) => s
    Some(FlagBool(true)) => "true"
    Some(FlagBool(false)) => "false"
    None => fallback
  }
}

///|
fn opt_string_maybe(opts : Map[String, RawFlagValue], key : String) -> String? {
  match opts.get(key) {
    Some(FlagStr(s)) => if s.length() > 0 { Some(s) } else { None }
    _ => None
  }
}

///|
fn opt_bool(opts : Map[String, RawFlagValue], key : String) -> Bool {
  match opts.get(key) {
    Some(FlagBool(b)) => b
    Some(FlagStr(s)) => {
      let low = s.trim().to_owned().to_lower()
      low != "false" && low != "0" && low != "" && low != "no"
    }
    None => false
  }
}

///|
fn opt_int(
  opts : Map[String, RawFlagValue],
  key : String,
  fallback : Int32,
) -> Result[Int32, CliError] {
  match opts.get(key) {
    None => Ok(fallback)
    Some(FlagBool(_)) => Err(InvalidInt(key, "true"))
    Some(FlagStr(s)) =>
      match parse_int_opt(s) {
        Some(v) => Ok(v)
        None => Err(InvalidInt(key, s))
      }
  }
}

///|
fn opt_double(
  opts : Map[String, RawFlagValue],
  key : String,
  fallback : Double,
) -> Result[Double, CliError] {
  match opts.get(key) {
    None => Ok(fallback)
    Some(FlagBool(_)) => Err(InvalidNumber(key, "true"))
    Some(FlagStr(s)) =>
      match parse_double_opt(s) {
        Some(v) => Ok(v)
        None => Err(InvalidNumber(key, s))
      }
  }
}

///|
fn opt_double_maybe(
  opts : Map[String, RawFlagValue],
  key : String,
) -> Result[Double?, CliError] {
  match opts.get(key) {
    None => Ok(None)
    Some(FlagBool(_)) => Err(InvalidNumber(key, "true"))
    Some(FlagStr(s)) =>
      match parse_double_opt(s) {
        Some(v) => Ok(Some(v))
        None => Err(InvalidNumber(key, s))
      }
  }
}

///|
fn parse_port(opts : Map[String, RawFlagValue]) -> Result[Int32, CliError] {
  match opt_int(opts, "port", default_port) {
    Err(e) => Err(e)
    Ok(p) => if p >= 1 && p <= 65535 { Ok(p) } else { Err(InvalidPort(p)) }
  }
}

///|
/// Split a comma-separated key list, trimming whitespace and dropping blanks.
/// Defaults to `["KeyW"]` when empty.
pub fn parse_keys_csv(raw : String) -> Array[String] {
  let out : Array[String] = []
  for part in raw.split(",") {
    let trimmed = part.trim().to_owned()
    if trimmed.length() > 0 {
      out.push(trimmed)
    }
  }
  if out.length() == 0 {
    out.push("KeyW")
  }
  out
}

///|
fn parse_start_options(
  opts : Map[String, RawFlagValue],
) -> Result[StartOptions, CliError] {
  let port = match parse_port(opts) {
    Ok(v) => v
    Err(e) => return Err(e)
  }
  let seed = match opt_int(opts, "seed", default_seed) {
    Ok(v) => v
    Err(e) => return Err(e)
  }
  let width = match opt_int(opts, "width", default_width) {
    Ok(v) => v
    Err(e) => return Err(e)
  }
  let height = match opt_int(opts, "height", default_height) {
    Ok(v) => v
    Err(e) => return Err(e)
  }
  let mode_raw = opt_string(opts, "mode", "survival")
  let mode = match GameMode::from_wire(mode_raw) {
    Some(m) => m
    None => return Err(InvalidEnum("mode", mode_raw, "survival|creative"))
  }
  let diff_raw = opt_string(opts, "difficulty", "moonmeadow")
  let difficulty = match Difficulty::from_wire(diff_raw) {
    Some(d) => d
    None => return Err(InvalidEnum("difficulty", diff_raw, "moonmeadow|astral"))
  }
  Ok({
    port,
    seed,
    mode,
    difficulty,
    tod: opt_string(opts, "tod", ""),
    autostart: opt_bool(opts, "autostart"),
    width,
    height,
    url: opt_string_maybe(opts, "url"),
    headed: opt_bool(opts, "headed"),
    no_gesture_autoplay: opt_bool(opts, "no-gesture-autoplay"),
  })
}

///|
/// Parse command-line arguments into a strongly typed `PlayerCommand`.
pub fn parse_cli(argv : Array[String]) -> Result[PlayerCommand, CliError] {
  let raw = parse_raw_args(argv)
  match raw.cmd {
    "help" | "--help" | "-h" => Ok(Help)
    "start" =>
      match parse_start_options(raw.opts) {
        Ok(opts) => Ok(Start(opts))
        Err(e) => Err(e)
      }
    "_daemon" =>
      match parse_start_options(raw.opts) {
        Ok(opts) => Ok(Daemon(opts))
        Err(e) => Err(e)
      }
    "enter" =>
      match parse_port(raw.opts) {
        Ok(port) => Ok(Enter(port~))
        Err(e) => Err(e)
      }
    "hud" =>
      match parse_port(raw.opts) {
        Ok(port) => Ok(Hud(port~))
        Err(e) => Err(e)
      }
    "audio" => {
      let port = match parse_port(raw.opts) {
        Ok(v) => v
        Err(e) => return Err(e)
      }
      let sample_ms = if raw.opts.contains("sample-ms") {
        match opt_int(raw.opts, "sample-ms", default_sample_ms) {
          Ok(v) => v
          Err(e) => return Err(e)
        }
      } else if raw.opts.contains("ms") {
        match opt_int(raw.opts, "ms", default_sample_ms) {
          Ok(v) => v
          Err(e) => return Err(e)
        }
      } else {
        default_sample_ms
      }
      Ok(Audio(port~, sample_ms~))
    }
    "look" => {
      let port = match parse_port(raw.opts) {
        Ok(v) => v
        Err(e) => return Err(e)
      }
      let dx = match opt_double(raw.opts, "dx", 0.0) {
        Ok(v) => v
        Err(e) => return Err(e)
      }
      let dy = match opt_double(raw.opts, "dy", 0.0) {
        Ok(v) => v
        Err(e) => return Err(e)
      }
      let steps = match opt_int(raw.opts, "steps", default_look_steps) {
        Ok(v) => v
        Err(e) => return Err(e)
      }
      let mode_raw = opt_string(raw.opts, "mode", "drag")
      let mode = match LookMode::from_wire(mode_raw) {
        Some(m) => m
        None => return Err(InvalidEnum("mode", mode_raw, "drag|locked"))
      }
      Ok(Look(port~, dx~, dy~, steps~, mode~))
    }
    "move" => {
      let port = match parse_port(raw.opts) {
        Ok(v) => v
        Err(e) => return Err(e)
      }
      let keys = parse_keys_csv(opt_string(raw.opts, "keys", "KeyW"))
      let ms = match opt_int(raw.opts, "ms", default_move_ms) {
        Ok(v) => v
        Err(e) => return Err(e)
      }
      Ok(Move(port~, keys~, ms~))
    }
    "press" => {
      let port = match parse_port(raw.opts) {
        Ok(v) => v
        Err(e) => return Err(e)
      }
      let key = if raw.opts.contains("key") {
        opt_string(raw.opts, "key", "KeyT")
      } else if raw.opts.contains("keys") {
        let parsed = parse_keys_csv(opt_string(raw.opts, "keys", "KeyT"))
        parsed[0]
      } else {
        "KeyT"
      }
      Ok(Press(port~, key~))
    }
    "click" => {
      let port = match parse_port(raw.opts) {
        Ok(v) => v
        Err(e) => return Err(e)
      }
      let btn_raw = opt_string(raw.opts, "button", "left")
      let button = match MouseButton::from_wire(btn_raw) {
        Some(b) => b
        None => return Err(InvalidEnum("button", btn_raw, "left|right"))
      }
      let hold_ms = if raw.opts.contains("hold-ms") {
        match opt_int(raw.opts, "hold-ms", default_hold_ms) {
          Ok(v) => v
          Err(e) => return Err(e)
        }
      } else if raw.opts.contains("ms") {
        match opt_int(raw.opts, "ms", default_hold_ms) {
          Ok(v) => v
          Err(e) => return Err(e)
        }
      } else {
        default_hold_ms
      }
      let x = match opt_double_maybe(raw.opts, "x") {
        Ok(v) => v
        Err(e) => return Err(e)
      }
      let y = match opt_double_maybe(raw.opts, "y") {
        Ok(v) => v
        Err(e) => return Err(e)
      }
      let locked = opt_bool(raw.opts, "locked")
      Ok(Click(port~, button~, hold_ms~, x~, y~, locked~))
    }
    "screenshot" => {
      let port = match parse_port(raw.opts) {
        Ok(v) => v
        Err(e) => return Err(e)
      }
      let out = opt_string(raw.opts, "out", "")
      Ok(Screenshot(port~, out~))
    }
    "eval" => {
      let port = match parse_port(raw.opts) {
        Ok(v) => v
        Err(e) => return Err(e)
      }
      let expr = opt_string(raw.opts, "expr", "null")
      Ok(Eval(port~, expr~))
    }
    "stop" =>
      match parse_port(raw.opts) {
        Ok(port) => Ok(Stop(port~))
        Err(e) => Err(e)
      }
    other => Err(UnknownCommand(other))
  }
}

///|
/// Build detached `_daemon` child process argv from `StartOptions`.
pub fn build_daemon_child_args(
  script_path : String,
  opts : StartOptions,
) -> Array[String] {
  let args : Array[String] = [
    script_path,
    "_daemon",
    "--port=" + opts.port.to_string(),
    "--seed=" + opts.seed.to_string(),
    "--mode=" + opts.mode.to_wire(),
    "--difficulty=" + opts.difficulty.to_wire(),
    "--width=" + opts.width.to_string(),
    "--height=" + opts.height.to_string(),
  ]
  if opts.tod.length() > 0 {
    args.push("--tod=" + opts.tod)
  }
  if opts.autostart {
    args.push("--autostart")
  }
  match opts.url {
    Some(u) => if u.length() > 0 { args.push("--url=" + u) }
    None => ()
  }
  if opts.headed {
    args.push("--headed")
  }
  if opts.no_gesture_autoplay {
    args.push("--no-gesture-autoplay")
  }
  args
}

///|
/// RFC-3986 percent-encoding for URL query parameter values.
pub fn url_encode_component(s : String) -> String {
  let hex = "0123456789ABCDEF"
  let sb = StringBuilder()
  for ch in s {
    let code = ch.to_int()
    let is_unreserved = (code >= 48 && code <= 57) ||
      (code >= 65 && code <= 90) ||
      (code >= 97 && code <= 122) ||
      code == 45 ||
      code == 95 ||
      code == 46 ||
      code == 126
    if is_unreserved {
      sb.write_char(ch)
    } else if code < 128 {
      sb.write_char('%')
      sb.write_char(hex[(code >> 4) & 0xF].to_int().unsafe_to_char())
      sb.write_char(hex[code & 0xF].to_int().unsafe_to_char())
      // UTF-8 multi-byte percent-encoding
    } else if code < 0x800 {
      let b0 = 0xC0 | (code >> 6)
      let b1 = 0x80 | (code & 0x3F)
      write_pct_byte(sb, hex, b0)
      write_pct_byte(sb, hex, b1)
    } else if code < 0x10000 {
      let b0 = 0xE0 | (code >> 12)
      let b1 = 0x80 | ((code >> 6) & 0x3F)
      let b2 = 0x80 | (code & 0x3F)
      write_pct_byte(sb, hex, b0)
      write_pct_byte(sb, hex, b1)
      write_pct_byte(sb, hex, b2)
    } else {
      let b0 = 0xF0 | (code >> 18)
      let b1 = 0x80 | ((code >> 12) & 0x3F)
      let b2 = 0x80 | ((code >> 6) & 0x3F)
      let b3 = 0x80 | (code & 0x3F)
      write_pct_byte(sb, hex, b0)
      write_pct_byte(sb, hex, b1)
      write_pct_byte(sb, hex, b2)
      write_pct_byte(sb, hex, b3)
    }
  }
  sb.to_string()
}

///|
fn write_pct_byte(sb : StringBuilder, hex : String, b : Int32) -> Unit {
  sb.write_char('%')
  sb.write_char(hex[(b >> 4) & 0xF].to_int().unsafe_to_char())
  sb.write_char(hex[b & 0xF].to_int().unsafe_to_char())
}

///|
/// Build target game URL served by the local static HTTP server.
pub fn build_target_url(static_port : Int32, opts : StartOptions) -> String {
  match opts.url {
    Some(u) => if u.length() > 0 { return u }
    None => ()
  }
  let sb = StringBuilder()
  sb.write_string("http://127.0.0.1:")
  sb.write_string(static_port.to_string())
  sb.write_string("/web/index.html?seed=")
  sb.write_string(opts.seed.to_string())
  sb.write_string("&mode=")
  sb.write_string(opts.mode.to_wire())
  sb.write_string("&difficulty=")
  sb.write_string(opts.difficulty.to_wire())
  if opts.tod.length() > 0 {
    sb.write_string("&tod=")
    sb.write_string(url_encode_component(opts.tod))
  }
  if opts.autostart {
    sb.write_string("&autostart=1")
  }
  sb.to_string()
}

///|
/// Build GPU WebGL2 Chromium launch flags matching `agent-player.mjs`.
pub fn build_chromium_launch_args(opts : StartOptions) -> Array[String] {
  let args : Array[String] = [
    "--use-angle=gl", "--enable-webgl", "--ignore-gpu-blocklist", "--disable-dev-shm-usage",
    "--no-sandbox",
  ]
  if opts.no_gesture_autoplay {
    args.push("--autoplay-policy=no-user-gesture-required")
  }
  args
}

///|
/// Resolve static server MIME type from file path extension.
pub fn mime_type_for_path(file_path : String) -> String {
  let low = file_path.to_lower()
  if low.has_suffix(".html") {
    "text/html; charset=utf-8"
  } else if low.has_suffix(".js") || low.has_suffix(".mjs") {
    "text/javascript; charset=utf-8"
  } else if low.has_suffix(".css") {
    "text/css; charset=utf-8"
  } else if low.has_suffix(".json") {
    "application/json; charset=utf-8"
  } else if low.has_suffix(".wasm") {
    "application/wasm"
  } else if low.has_suffix(".png") {
    "image/png"
  } else if low.has_suffix(".svg") {
    "image/svg+xml"
  } else if low.has_suffix(".mp3") {
    "audio/mpeg"
  } else if low.has_suffix(".ico") {
    "image/x-icon"
  } else {
    "application/octet-stream"
  }
}

///|
/// Pure static-server path-traversal check rejecting `..` segments, backslashes, and NUL bytes.
pub fn is_safe_relative_url_path(url_path : String) -> Bool {
  if url_path.contains("\u{0000}") || url_path.contains("\\") {
    return false
  }
  for seg in url_path.split("/") {
    if seg.to_owned() == ".." {
      return false
    }
  }
  true
}

///|
#derive(Eq, Debug)
pub(all) enum HttpMethod {
  Get
  Post
}

///|
pub fn HttpMethod::to_wire(self : HttpMethod) -> String {
  match self {
    Get => "GET"
    Post => "POST"
  }
}

///|
#derive(Eq, Debug)
pub(all) struct HttpRequestSpec {
  host : String
  port : Int32
  http_method : HttpMethod
  route : String
  body : Json?
  timeout_ms : Int32
}

///|
pub fn build_health_request(port : Int32) -> HttpRequestSpec {
  {
    host: "127.0.0.1",
    port,
    http_method: Get,
    route: "/health",
    body: None,
    timeout_ms: health_request_timeout_ms,
  }
}

///|
/// Build the HTTP control request specification and JSON payload for any client subcommand.
/// Returns `None` for local-only commands (`Help`, `Start`, `Daemon`).
pub fn build_http_request(cmd : PlayerCommand) -> HttpRequestSpec? {
  match cmd {
    Help | Start(_) | Daemon(_) => None
    Enter(port~) =>
      Some({
        host: "127.0.0.1",
        port,
        http_method: Post,
        route: "/enter",
        body: Some(Json::object(Map([]))),
        timeout_ms: default_http_timeout_ms,
      })
    Hud(port~) =>
      Some({
        host: "127.0.0.1",
        port,
        http_method: Get,
        route: "/hud",
        body: None,
        timeout_ms: default_http_timeout_ms,
      })
    Audio(port~, sample_ms~) => {
      let obj : Map[String, Json] = Map([])
      obj.set("sampleMs", Json::number(sample_ms.to_double()))
      Some({
        host: "127.0.0.1",
        port,
        http_method: Post,
        route: "/audio",
        body: Some(Json::object(obj)),
        timeout_ms: default_http_timeout_ms,
      })
    }
    Look(port~, dx~, dy~, steps~, mode~) => {
      let obj : Map[String, Json] = Map([])
      obj.set("dx", Json::number(dx))
      obj.set("dy", Json::number(dy))
      obj.set("steps", Json::number(steps.to_double()))
      obj.set("mode", Json::string(mode.to_wire()))
      Some({
        host: "127.0.0.1",
        port,
        http_method: Post,
        route: "/look",
        body: Some(Json::object(obj)),
        timeout_ms: default_http_timeout_ms,
      })
    }
    Move(port~, keys~, ms~) => {
      let obj : Map[String, Json] = Map([])
      let key_arr : Array[Json] = []
      for k in keys {
        key_arr.push(Json::string(k))
      }
      obj.set("keys", Json::array(key_arr))
      obj.set("ms", Json::number(ms.to_double()))
      Some({
        host: "127.0.0.1",
        port,
        http_method: Post,
        route: "/move",
        body: Some(Json::object(obj)),
        timeout_ms: default_http_timeout_ms,
      })
    }
    Press(port~, key~) => {
      let obj : Map[String, Json] = Map([])
      obj.set("key", Json::string(key))
      Some({
        host: "127.0.0.1",
        port,
        http_method: Post,
        route: "/press",
        body: Some(Json::object(obj)),
        timeout_ms: default_http_timeout_ms,
      })
    }
    Click(port~, button~, hold_ms~, x~, y~, locked~) => {
      let obj : Map[String, Json] = Map([])
      obj.set("button", Json::string(button.to_wire()))
      obj.set("holdMs", Json::number(hold_ms.to_double()))
      match x {
        Some(xv) => obj.set("x", Json::number(xv))
        None => ()
      }
      match y {
        Some(yv) => obj.set("y", Json::number(yv))
        None => ()
      }
      obj.set("locked", Json::boolean(locked))
      Some({
        host: "127.0.0.1",
        port,
        http_method: Post,
        route: "/click",
        body: Some(Json::object(obj)),
        timeout_ms: default_http_timeout_ms,
      })
    }
    Screenshot(port~, out~) => {
      let obj : Map[String, Json] = Map([])
      obj.set("out", Json::string(out))
      Some({
        host: "127.0.0.1",
        port,
        http_method: Post,
        route: "/screenshot",
        body: Some(Json::object(obj)),
        timeout_ms: default_http_timeout_ms,
      })
    }
    Eval(port~, expr~) => {
      let obj : Map[String, Json] = Map([])
      obj.set("expr", Json::string(expr))
      Some({
        host: "127.0.0.1",
        port,
        http_method: Post,
        route: "/eval",
        body: Some(Json::object(obj)),
        timeout_ms: default_http_timeout_ms,
      })
    }
    Stop(port~) =>
      Some({
        host: "127.0.0.1",
        port,
        http_method: Post,
        route: "/stop",
        body: Some(Json::object(Map([]))),
        timeout_ms: default_http_timeout_ms,
      })
  }
}

///|
pub fn serialize_http_body(req : HttpRequestSpec) -> String? {
  match req.body {
    Some(j) => Some(j.stringify())
    None => None
  }
}

///|
/// Serialize `StartOptions` + computed Chromium launch args into daemon bootstrap JSON.
pub fn serialize_daemon_config(opts : StartOptions) -> String {
  let obj : Map[String, Json] = Map([])
  obj.set("port", Json::number(opts.port.to_double()))
  obj.set("seed", Json::number(opts.seed.to_double()))
  obj.set("mode", Json::string(opts.mode.to_wire()))
  obj.set("difficulty", Json::string(opts.difficulty.to_wire()))
  obj.set("tod", Json::string(opts.tod))
  obj.set("autostart", Json::boolean(opts.autostart))
  obj.set("width", Json::number(opts.width.to_double()))
  obj.set("height", Json::number(opts.height.to_double()))
  match opts.url {
    Some(u) => obj.set("url", Json::string(u))
    None => ()
  }
  obj.set("headed", Json::boolean(opts.headed))
  obj.set("noGestureAutoplay", Json::boolean(opts.no_gesture_autoplay))
  let launch_json : Array[Json] = []
  for flag in build_chromium_launch_args(opts) {
    launch_json.push(Json::string(flag))
  }
  obj.set("launchArgs", Json::array(launch_json))
  Json::object(obj).stringify()
}

///|
// ---------------------------------------------------------------------------
// Smooth Look & Move Step Generators + Telemetry Math
// ---------------------------------------------------------------------------

///|
pub fn clamp_int(v : Int32, lo : Int32, hi : Int32) -> Int32 {
  if v < lo {
    lo
  } else if v > hi {
    hi
  } else {
    v
  }
}

///|
pub fn clamp_look_steps(steps : Int32) -> Int32 {
  clamp_int(steps, min_look_steps, max_look_steps)
}

///|
pub fn clamp_move_ms(ms : Int32) -> Int32 {
  clamp_int(ms, min_move_ms, max_move_ms)
}

///|
pub fn clamp_hold_ms(ms : Int32) -> Int32 {
  clamp_int(ms, min_hold_ms, max_hold_ms)
}

///|
pub fn round_decimals(v : Double, decimals : Int32) -> Double {
  let mut factor = 1.0
  for i = 0; i < decimals; i = i + 1 {
    factor = factor * 10.0
  }
  let scaled = @math.round(v * factor)
  let res = scaled / factor
  if res == 0.0 {
    0.0
  } else {
    res
  }
}

///|
#derive(Eq, Debug)
pub(all) struct LookStep {
  index : Int32
  delta_x : Double
  delta_y : Double
  abs_x : Double
  abs_y : Double
  delay_ms : Int32
}

///|
#derive(Eq, Debug)
pub(all) struct LookPlan {
  mode : LookMode
  clamped_steps : Int32
  start_x : Double
  start_y : Double
  total_dx : Double
  total_dy : Double
  steps : Array[LookStep]
}

///|
/// Generate a smooth, residual-preserving multi-step look path.
/// Guarantees `sum(step.delta_x) == dx`, `sum(step.delta_y) == dy`,
/// and terminal `(abs_x, abs_y) == (start_x + dx, start_y + dy)`.
pub fn generate_look_plan(
  dx : Double,
  dy : Double,
  steps : Int32,
  mode : LookMode,
  width~ : Int32 = default_width,
  height~ : Int32 = default_height,
) -> LookPlan {
  let n = clamp_look_steps(steps)
  let start_x = @math.round(width.to_double() * 0.5)
  let start_y = @math.round(height.to_double() * 0.5)
  let delay_ms = match mode {
    Drag => look_drag_frame_ms
    Locked => 0
  }
  let out : Array[LookStep] = []
  let mut prev_x = 0.0
  let mut prev_y = 0.0
  let nf = n.to_double()
  for i = 1; i <= n; i = i + 1 {
    let target_x = if i == n { dx } else { dx * i.to_double() / nf }
    let target_y = if i == n { dy } else { dy * i.to_double() / nf }
    let delta_x = target_x - prev_x
    let delta_y = target_y - prev_y
    out.push({
      index: i,
      delta_x,
      delta_y,
      abs_x: start_x + target_x,
      abs_y: start_y + target_y,
      delay_ms,
    })
    prev_x = target_x
    prev_y = target_y
  }
  {
    mode,
    clamped_steps: n,
    start_x,
    start_y,
    total_dx: dx,
    total_dy: dy,
    steps: out,
  }
}

///|
#derive(Eq, Debug)
pub(all) struct CamPose {
  yaw : Double
  pitch : Double
}

///|
pub fn CamPose::to_json(self : CamPose) -> Json {
  let obj : Map[String, Json] = Map([])
  obj.set("yaw", Json::number(self.yaw))
  obj.set("pitch", Json::number(self.pitch))
  Json::object(obj)
}

///|
#derive(Eq, Debug)
pub(all) struct LookSmoothness {
  delta_yaw : Double
  delta_pitch : Double
  max_step_rad : Double
  avg_step_rad : Double
}

///|
/// Compute yaw/pitch delta and per-sample yaw smoothness statistics matching `agent-player.mjs`.
pub fn compute_look_smoothness(
  before : CamPose,
  after : CamPose,
  samples : Array[CamPose],
) -> LookSmoothness {
  let mut max_step = 0.0
  let mut sum_step = 0.0
  let count = if samples.length() > 1 { samples.length() - 1 } else { 0 }
  for i = 1; i < samples.length(); i = i + 1 {
    let d = (samples[i].yaw - samples[i - 1].yaw).abs()
    if d > max_step {
      max_step = d
    }
    sum_step = sum_step + d
  }
  let avg_step = if count > 0 { sum_step / count.to_double() } else { 0.0 }
  {
    delta_yaw: round_decimals(after.yaw - before.yaw, 4),
    delta_pitch: round_decimals(after.pitch - before.pitch, 4),
    max_step_rad: round_decimals(max_step, 4),
    avg_step_rad: round_decimals(avg_step, 4),
  }
}

///|
#derive(Eq, Debug)
pub(all) enum MoveStepKind {
  KeyDown(String)
  Wait(Int32)
  KeyUp(String)
  Settle(Int32)
}

///|
#derive(Eq, Debug)
pub(all) struct MovePlan {
  keys : Array[String]
  clamped_ms : Int32
  tick_ms : Int32
  steps : Array[MoveStepKind]
}

///|
/// Generate a smooth keyboard hold sequence: KeyDown for all keys, fixed-tick
/// Wait slices summing exactly to `clamped_ms`, KeyUp for all keys, and 80ms Settle.
pub fn generate_move_plan(
  keys : Array[String],
  ms : Int32,
  tick_ms~ : Int32 = 50,
) -> MovePlan {
  let normalized : Array[String] = []
  for k in keys {
    let trimmed = k.trim().to_owned()
    if trimmed.length() > 0 {
      normalized.push(trimmed)
    }
  }
  if normalized.length() == 0 {
    normalized.push("KeyW")
  }
  let clamped_ms = clamp_move_ms(ms)
  let safe_tick = if tick_ms > 0 { tick_ms } else { 50 }
  let steps : Array[MoveStepKind] = []
  for k in normalized {
    steps.push(KeyDown(k))
  }
  let mut rem = clamped_ms
  while rem > 0 {
    let slice = if rem > safe_tick { safe_tick } else { rem }
    steps.push(Wait(slice))
    rem = rem - slice
  }
  for k in normalized {
    steps.push(KeyUp(k))
  }
  steps.push(Settle(move_settle_ms))
  { keys: normalized, clamped_ms, tick_ms: safe_tick, steps, }
}

///|
/// Horizontal Euclidean displacement rounded to 3 decimals (`Number(dist.toFixed(3))`).
pub fn compute_move_distance(
  before_x : Double,
  before_z : Double,
  after_x : Double,
  after_z : Double,
) -> Double {
  round_decimals(@math.hypot(after_x - before_x, after_z - before_z), 3)
}

///|
pub fn audio_sample_count(sample_ms : Int32) -> Int32 {
  let n = @math.ceil(sample_ms.to_double() / 50.0).to_int()
  if n < 4 {
    4
  } else {
    n
  }
}

///|
pub fn rms_to_db(rms : Double) -> Double {
  if rms > 1.0e-6 {
    round_decimals(20.0 * @math.log10(rms), 1)
  } else {
    -120.0
  }
}

///|
#derive(Eq, Debug)
pub(all) struct AudioSampleFrame {
  master_rms : Double
  music_rms : Double
  ambience_rms : Double
  sfx_rms : Double
}

///|
#derive(Eq, Debug)
pub(all) struct AudioPeakMeters {
  master_rms : Double
  master_db : Double
  music_rms : Double
  music_db : Double
  ambience_rms : Double
  ambience_db : Double
  sfx_rms : Double
  sfx_db : Double
  audible : Bool
}

///|
pub fn compute_audio_peaks(frames : Array[AudioSampleFrame]) -> AudioPeakMeters {
  let mut peak_master = 0.0
  let mut peak_music = 0.0
  let mut peak_ambience = 0.0
  let mut peak_sfx = 0.0
  for f in frames {
    if f.master_rms > peak_master {
      peak_master = f.master_rms
    }
    if f.music_rms > peak_music {
      peak_music = f.music_rms
    }
    if f.ambience_rms > peak_ambience {
      peak_ambience = f.ambience_rms
    }
    if f.sfx_rms > peak_sfx {
      peak_sfx = f.sfx_rms
    }
  }
  {
    master_rms: round_decimals(peak_master, 5),
    master_db: rms_to_db(peak_master),
    music_rms: round_decimals(peak_music, 5),
    music_db: rms_to_db(peak_music),
    ambience_rms: round_decimals(peak_ambience, 5),
    ambience_db: rms_to_db(peak_ambience),
    sfx_rms: round_decimals(peak_sfx, 5),
    sfx_db: rms_to_db(peak_sfx),
    audible: peak_master > 0.001,
  }
}

///|
pub fn AudioPeakMeters::to_json(self : AudioPeakMeters) -> Json {
  let obj : Map[String, Json] = Map([])
  obj.set("masterRms", Json::number(self.master_rms))
  obj.set("masterDb", Json::number(self.master_db))
  obj.set("musicRms", Json::number(self.music_rms))
  obj.set("musicDb", Json::number(self.music_db))
  obj.set("ambienceRms", Json::number(self.ambience_rms))
  obj.set("ambienceDb", Json::number(self.ambience_db))
  obj.set("sfxRms", Json::number(self.sfx_rms))
  obj.set("sfxDb", Json::number(self.sfx_db))
  obj.set("audible", Json::boolean(self.audible))
  Json::object(obj)
}

///|
// ---------------------------------------------------------------------------
// CDP (Chrome DevTools Protocol) Command Builder
// ---------------------------------------------------------------------------

///|
#derive(Eq, Debug)
pub(all) struct CdpCommand {
  id : Int32
  method_name : String
  params : Json
}

///|
pub fn CdpCommand::to_json(self : CdpCommand) -> Json {
  let obj : Map[String, Json] = Map([])
  obj.set("id", Json::number(self.id.to_double()))
  obj.set("method", Json::string(self.method_name))
  obj.set("params", self.params)
  Json::object(obj)
}

///|
#derive(Eq, Debug)
pub(all) struct KeyDescriptor {
  code : String
  key : String
  windows_virtual_key_code : Int32
}

///|
/// Map a DOM keyboard `code` (e.g. `KeyW`, `Space`, `Digit1`, `ShiftLeft`) to CDP key fields.
pub fn describe_key(code : String) -> KeyDescriptor {
  match code.strip_prefix("Key") {
    Some(suffix) => {
      let s = suffix.to_owned()
      if s.length() == 1 {
        let ch = s[0].to_int()
        if ch >= 65 && ch <= 90 {
          return {
            code,
            key: (ch + 32).unsafe_to_char().to_string(),
            windows_virtual_key_code: ch,
          }
        }
      }
    }
    None => ()
  }
  match code.strip_prefix("Digit") {
    Some(suffix) => {
      let s = suffix.to_owned()
      if s.length() == 1 {
        let ch = s[0].to_int()
        if ch >= 48 && ch <= 57 {
          return { code, key: s, windows_virtual_key_code: ch, }
        }
      }
    }
    None => ()
  }
  match code {
    "Space" => { code: "Space", key: " ", windows_virtual_key_code: 32, }
    "ShiftLeft" | "ShiftRight" =>
      { code, key: "Shift", windows_virtual_key_code: 16, }
    "ControlLeft" | "ControlRight" =>
      { code, key: "Control", windows_virtual_key_code: 17, }
    "Escape" => { code: "Escape", key: "Escape", windows_virtual_key_code: 27, }
    "Enter" => { code: "Enter", key: "Enter", windows_virtual_key_code: 13, }
    "Tab" => { code: "Tab", key: "Tab", windows_virtual_key_code: 9, }
    "ArrowUp" =>
      { code: "ArrowUp", key: "ArrowUp", windows_virtual_key_code: 38, }
    "ArrowDown" =>
      { code: "ArrowDown", key: "ArrowDown", windows_virtual_key_code: 40, }
    "ArrowLeft" =>
      { code: "ArrowLeft", key: "ArrowLeft", windows_virtual_key_code: 37, }
    "ArrowRight" =>
      { code: "ArrowRight", key: "ArrowRight", windows_virtual_key_code: 39, }
    other => { code: other, key: other, windows_virtual_key_code: 0, }
  }
}

///|
pub fn cdp_navigate(id : Int32, url : String) -> CdpCommand {
  let params : Map[String, Json] = Map([])
  params.set("url", Json::string(url))
  { id, method_name: "Page.navigate", params: Json::object(params), }
}

///|
pub fn cdp_eval(
  id : Int32,
  expr : String,
  await_promise~ : Bool = true,
) -> CdpCommand {
  let params : Map[String, Json] = Map([])
  params.set("expression", Json::string("(" + expr + ")"))
  params.set("awaitPromise", Json::boolean(await_promise))
  params.set("returnByValue", Json::boolean(true))
  { id, method_name: "Runtime.evaluate", params: Json::object(params), }
}

///|
pub fn cdp_screenshot(id : Int32) -> CdpCommand {
  let params : Map[String, Json] = Map([])
  params.set("format", Json::string("png"))
  { id, method_name: "Page.captureScreenshot", params: Json::object(params), }
}

///|
pub fn cdp_mouse_event(
  id : Int32,
  event_type : String,
  x : Double,
  y : Double,
  button~ : MouseButton? = None,
  buttons~ : Int32 = 0,
  click_count~ : Int32 = 0,
) -> CdpCommand {
  let params : Map[String, Json] = Map([])
  params.set("type", Json::string(event_type))
  params.set("x", Json::number(x))
  params.set("y", Json::number(y))
  params.set("buttons", Json::number(buttons.to_double()))
  match button {
    Some(b) => params.set("button", Json::string(b.to_wire()))
    None => ()
  }
  if click_count > 0 {
    params.set("clickCount", Json::number(click_count.to_double()))
  }
  { id, method_name: "Input.dispatchMouseEvent", params: Json::object(params), }
}

///|
pub fn cdp_key_event(
  id : Int32,
  event_type : String,
  code : String,
) -> CdpCommand {
  let desc = describe_key(code)
  let params : Map[String, Json] = Map([])
  params.set("type", Json::string(event_type))
  params.set("code", Json::string(desc.code))
  params.set("key", Json::string(desc.key))
  params.set(
    "windowsVirtualKeyCode",
    Json::number(desc.windows_virtual_key_code.to_double()),
  )
  params.set(
    "nativeVirtualKeyCode",
    Json::number(desc.windows_virtual_key_code.to_double()),
  )
  { id, method_name: "Input.dispatchKeyEvent", params: Json::object(params), }
}

///|
/// Build CDP command sequence for a `LookPlan`:
/// - `Drag`: mouseMoved(start) -> mousePressed(right) -> N mouseMoved steps -> mouseReleased(right)
/// - `Locked`: single `Runtime.evaluate` async rAF pointer-lock sweep over exact step deltas
pub fn build_cdp_look_commands(
  start_id : Int32,
  plan : LookPlan,
) -> Array[CdpCommand] {
  let cmds : Array[CdpCommand] = []
  let mut next_id = start_id
  match plan.mode {
    Drag => {
      cmds.push(
        cdp_mouse_event(next_id, "mouseMoved", plan.start_x, plan.start_y),
      )
      next_id = next_id + 1
      cmds.push(
        cdp_mouse_event(
          next_id,
          "mousePressed",
          plan.start_x,
          plan.start_y,
          button=Some(Right),
          buttons=Right.cdp_buttons_mask(),
          click_count=1,
        ),
      )
      next_id = next_id + 1
      let mut last_x = plan.start_x
      let mut last_y = plan.start_y
      for step in plan.steps {
        cmds.push(
          cdp_mouse_event(
            next_id,
            "mouseMoved",
            step.abs_x,
            step.abs_y,
            button=Some(Right),
            buttons=Right.cdp_buttons_mask(),
          ),
        )
        next_id = next_id + 1
        last_x = step.abs_x
        last_y = step.abs_y
      }
      cmds.push(
        cdp_mouse_event(
          next_id,
          "mouseReleased",
          last_x,
          last_y,
          button=Some(Right),
          buttons=0,
          click_count=1,
        ),
      )
    }
    Locked => {
      let step_json : Array[Json] = []
      for s in plan.steps {
        let pair : Array[Json] = [
          Json::number(s.delta_x),
          Json::number(s.delta_y),
        ]
        step_json.push(Json::array(pair))
      }
      let steps_lit = Json::array(step_json).stringify()
      let expr = "(async () => {" +
        "const canvas = document.getElementById('gl-canvas');" +
        "const prev = Object.getOwnPropertyDescriptor(document, 'pointerLockElement');" +
        "Object.defineProperty(document, 'pointerLockElement', { configurable: true, get: () => canvas });" +
        "const out = [];" +
        "try { for (const [sx, sy] of " +
        steps_lit +
        ") {" +
        "const ev = new MouseEvent('mousemove', { bubbles: true, cancelable: true });" +
        "Object.defineProperty(ev, 'movementX', { value: sx });" +
        "Object.defineProperty(ev, 'movementY', { value: sy });" +
        "window.dispatchEvent(ev);" +
        "await new Promise((r) => requestAnimationFrame(r));" +
        "const cam = window.__SELUNECRAFT__.getCamera ? window.__SELUNECRAFT__.getCamera() : window.__SELUNECRAFT__.getState();" +
        "out.push({ yaw: cam.yaw, pitch: cam.pitch });" +
        "} } finally { if (prev) Object.defineProperty(document, 'pointerLockElement', prev); else delete document.pointerLockElement; }" +
        "return out; })()"
      cmds.push(cdp_eval(next_id, expr, await_promise=true))
    }
  }
  cmds
}

///|
/// Build CDP keyDown + keyUp command list for a `MovePlan`.
pub fn build_cdp_move_commands(
  start_id : Int32,
  plan : MovePlan,
) -> Array[CdpCommand] {
  let cmds : Array[CdpCommand] = []
  let mut next_id = start_id
  for step in plan.steps {
    match step {
      KeyDown(k) => {
        cmds.push(cdp_key_event(next_id, "keyDown", k))
        next_id = next_id + 1
      }
      KeyUp(k) => {
        cmds.push(cdp_key_event(next_id, "keyUp", k))
        next_id = next_id + 1
      }
      Wait(_) | Settle(_) => ()
    }
  }
  cmds
}

///|
/// Build CDP keyDown + keyUp sequence for a single `press` subcommand.
pub fn build_cdp_press_commands(
  start_id : Int32,
  key : String,
) -> Array[CdpCommand] {
  [
    cdp_key_event(start_id, "keyDown", key),
    cdp_key_event(start_id + 1, "keyUp", key),
  ]
}

///|
/// Build CDP mouseMoved -> mousePressed -> mouseReleased sequence for `click`.
pub fn build_cdp_click_commands(
  start_id : Int32,
  button : MouseButton,
  x : Double,
  y : Double,
) -> Array[CdpCommand] {
  [
    cdp_mouse_event(start_id, "mouseMoved", x, y),
    cdp_mouse_event(
      start_id + 1,
      "mousePressed",
      x,
      y,
      button=Some(button),
      buttons=button.cdp_buttons_mask(),
      click_count=1,
    ),
    cdp_mouse_event(
      start_id + 2,
      "mouseReleased",
      x,
      y,
      button=Some(button),
      buttons=0,
      click_count=1,
    ),
  ]
}

///|
// ---------------------------------------------------------------------------
// JSON Telemetry Structs, Decoders & Response Envelopes
// ---------------------------------------------------------------------------

///|
fn json_obj(v : Json) -> Map[String, Json]? {
  match v {
    Object(m) => Some(m)
    _ => None
  }
}

///|
fn json_str(m : Map[String, Json], key : String, fallback : String) -> String {
  match m.get(key) {
    Some(String(s)) => s
    _ => fallback
  }
}

///|
fn json_bool(m : Map[String, Json], key : String, fallback : Bool) -> Bool {
  match m.get(key) {
    Some(True) => true
    Some(False) => false
    _ => fallback
  }
}

///|
fn json_num(m : Map[String, Json], key : String, fallback : Double) -> Double {
  match m.get(key) {
    Some(Number(n, ..)) => n
    _ => fallback
  }
}

///|
fn json_int(m : Map[String, Json], key : String, fallback : Int32) -> Int32 {
  match m.get(key) {
    Some(Number(n, ..)) => n.to_int()
    _ => fallback
  }
}

///|
fn json_num_opt(m : Map[String, Json], key : String) -> Double? {
  match m.get(key) {
    Some(Number(n, ..)) => Some(n)
    _ => None
  }
}

///|
pub fn parse_json_opt(raw : String) -> Json? {
  Some(@json.parse(raw)) catch {
    _ => None
  }
}

///|
pub fn decode_audio_request(body : Json) -> Int32 {
  match json_obj(body) {
    Some(m) => {
      let v = json_int(m, "sampleMs", default_sample_ms)
      if v > 0 {
        v
      } else {
        default_sample_ms
      }
    }
    None => default_sample_ms
  }
}

///|
pub fn decode_look_request(body : Json) -> (Double, Double, Int32, LookMode) {
  match json_obj(body) {
    Some(m) => {
      let dx = json_num(m, "dx", 0.0)
      let dy = json_num(m, "dy", 0.0)
      let raw_steps = json_int(m, "steps", default_look_steps)
      let steps = clamp_look_steps(raw_steps)
      let mode = match LookMode::from_wire(json_str(m, "mode", "drag")) {
        Some(lm) => lm
        None => Drag
      }
      (dx, dy, steps, mode)
    }
    None => (0.0, 0.0, default_look_steps, Drag)
  }
}

///|
pub fn decode_move_request(body : Json) -> (Array[String], Int32) {
  match json_obj(body) {
    Some(m) => {
      let keys : Array[String] = match m.get("keys") {
        Some(Array(arr)) => {
          let out : Array[String] = []
          for item in arr {
            match item {
              String(s) => {
                let t = s.trim().to_owned()
                if t.length() > 0 {
                  out.push(t)
                }
              }
              _ => ()
            }
          }
          if out.length() == 0 {
            ["KeyW"]
          } else {
            out
          }
        }
        Some(String(s)) => parse_keys_csv(s)
        _ => ["KeyW"]
      }
      let ms = clamp_move_ms(json_int(m, "ms", default_move_ms))
      (keys, ms)
    }
    None => (["KeyW"], default_move_ms)
  }
}

///|
pub fn decode_press_request(body : Json) -> String {
  match json_obj(body) {
    Some(m) => {
      let k = json_str(m, "key", "KeyT")
      if k.length() > 0 {
        k
      } else {
        "KeyT"
      }
    }
    None => "KeyT"
  }
}

///|
pub fn decode_click_request(
  body : Json,
  width~ : Int32 = default_width,
  height~ : Int32 = default_height,
) -> (MouseButton, Int32, Double, Double, Bool) {
  let cx = width.to_double() / 2.0
  let cy = height.to_double() / 2.0
  match json_obj(body) {
    Some(m) => {
      let button = match MouseButton::from_wire(json_str(m, "button", "left")) {
        Some(b) => b
        None => Left
      }
      let hold_ms = clamp_hold_ms(json_int(m, "holdMs", default_hold_ms))
      let x = match json_num_opt(m, "x") {
        Some(v) => v
        None => cx
      }
      let y = match json_num_opt(m, "y") {
        Some(v) => v
        None => cy
      }
      let locked = json_bool(m, "locked", false)
      (button, hold_ms, x, y, locked)
    }
    None => (Left, default_hold_ms, cx, cy, false)
  }
}

///|
pub fn decode_screenshot_request(body : Json) -> Result[String, String] {
  match json_obj(body) {
    Some(m) => {
      let out = json_str(m, "out", "")
      if out.length() == 0 {
        Err("Missing out path")
      } else {
        Ok(out)
      }
    }
    None => Err("Missing out path")
  }
}

///|
pub fn decode_eval_request(body : Json) -> String {
  match json_obj(body) {
    Some(m) => {
      let expr = json_str(m, "expr", "null")
      if expr.length() > 0 {
        expr
      } else {
        "null"
      }
    }
    None => "null"
  }
}

///|
#derive(Eq, Debug)
pub(all) struct HealthResponse {
  ok : Bool
  url : String
  gpu_renderer : String
  console_errors : Int32
  page_errors : Int32
  pid : Int32?
  port : Int32?
}

///|
pub fn HealthResponse::to_json(self : HealthResponse) -> Json {
  let obj : Map[String, Json] = Map([])
  obj.set("ok", Json::boolean(self.ok))
  obj.set("url", Json::string(self.url))
  obj.set("gpuRenderer", Json::string(self.gpu_renderer))
  obj.set("consoleErrors", Json::number(self.console_errors.to_double()))
  obj.set("pageErrors", Json::number(self.page_errors.to_double()))
  match self.pid {
    Some(p) => obj.set("pid", Json::number(p.to_double()))
    None => ()
  }
  match self.port {
    Some(p) => obj.set("port", Json::number(p.to_double()))
    None => ()
  }
  Json::object(obj)
}

///|
pub fn HealthResponse::from_json(v : Json) -> HealthResponse? {
  match json_obj(v) {
    Some(m) => {
      let pid = match m.get("pid") {
        Some(Number(n, ..)) => Some(n.to_int())
        _ => None
      }
      let port = match m.get("port") {
        Some(Number(n, ..)) => Some(n.to_int())
        _ => None
      }
      Some({
        ok: json_bool(m, "ok", false),
        url: json_str(m, "url", ""),
        gpu_renderer: json_str(m, "gpuRenderer", ""),
        console_errors: json_int(m, "consoleErrors", 0),
        page_errors: json_int(m, "pageErrors", 0),
        pid,
        port,
      })
    }
    None => None
  }
}

///|
#derive(Eq, Debug)
pub(all) struct PlayerPos {
  x : Double
  y : Double
  z : Double
  yaw : Double
  pitch : Double
}

///|
pub fn PlayerPos::to_json(self : PlayerPos) -> Json {
  let obj : Map[String, Json] = Map([])
  obj.set("x", Json::number(self.x))
  obj.set("y", Json::number(self.y))
  obj.set("z", Json::number(self.z))
  obj.set("yaw", Json::number(self.yaw))
  obj.set("pitch", Json::number(self.pitch))
  Json::object(obj)
}

///|
pub fn PlayerPos::from_json(v : Json) -> PlayerPos? {
  match json_obj(v) {
    Some(m) =>
      Some({
        x: json_num(m, "x", 0.0),
        y: json_num(m, "y", 0.0),
        z: json_num(m, "z", 0.0),
        yaw: json_num(m, "yaw", 0.0),
        pitch: json_num(m, "pitch", 0.0),
      })
    None => None
  }
}

///|
#derive(Eq, Debug)
pub(all) struct PlayerVitals {
  health : Double
  hunger : Double
  oxygen : Double
  dead : Bool
}

///|
pub fn PlayerVitals::to_json(self : PlayerVitals) -> Json {
  let obj : Map[String, Json] = Map([])
  obj.set("health", Json::number(self.health))
  obj.set("hunger", Json::number(self.hunger))
  obj.set("oxygen", Json::number(self.oxygen))
  obj.set("dead", Json::boolean(self.dead))
  Json::object(obj)
}

///|
#derive(Eq, Debug)
pub(all) struct RenderTelemetry {
  loaded_chunks : Int32
  rendered_quads : Int32
  draw_calls : Int32
  rendered_mobs : Int32
  rendered_items : Int32
  pass_count : Int32
}

///|
pub fn RenderTelemetry::to_json(self : RenderTelemetry) -> Json {
  let obj : Map[String, Json] = Map([])
  obj.set("loadedChunks", Json::number(self.loaded_chunks.to_double()))
  obj.set("renderedQuads", Json::number(self.rendered_quads.to_double()))
  obj.set("drawCalls", Json::number(self.draw_calls.to_double()))
  obj.set("renderedMobs", Json::number(self.rendered_mobs.to_double()))
  obj.set("renderedItems", Json::number(self.rendered_items.to_double()))
  obj.set("passCount", Json::number(self.pass_count.to_double()))
  Json::object(obj)
}

///|
#derive(Eq, Debug)
pub(all) struct SkyTelemetry {
  phase : String
  lunar_phase : Double
  is_night : Bool
}

///|
pub fn SkyTelemetry::to_json(self : SkyTelemetry) -> Json {
  let obj : Map[String, Json] = Map([])
  obj.set("phase", Json::string(self.phase))
  obj.set("lunarPhase", Json::number(self.lunar_phase))
  obj.set("isNight", Json::boolean(self.is_night))
  Json::object(obj)
}

///|
#derive(Eq, Debug)
pub(all) struct HudTelemetry {
  playing : Bool
  look_hint_visible : Bool
  mute_label : String
  fps_text : String
  mode_text : String
  target_text : String
  pos : PlayerPos
  vitals : PlayerVitals
  sky : SkyTelemetry
  render : RenderTelemetry
}

///|
pub fn HudTelemetry::to_json(self : HudTelemetry) -> Json {
  let obj : Map[String, Json] = Map([])
  obj.set("playing", Json::boolean(self.playing))
  obj.set("lookHintVisible", Json::boolean(self.look_hint_visible))
  obj.set("muteLabel", Json::string(self.mute_label))
  obj.set("fpsText", Json::string(self.fps_text))
  obj.set("modeText", Json::string(self.mode_text))
  obj.set("targetText", Json::string(self.target_text))
  obj.set("pos", self.pos.to_json())
  obj.set("vitals", self.vitals.to_json())
  obj.set("sky", self.sky.to_json())
  obj.set("render", self.render.to_json())
  Json::object(obj)
}

///|
#derive(Eq, Debug)
pub(all) struct LookResponse {
  ok : Bool
  mode : LookMode
  before : CamPose
  after : CamPose
  smoothness : LookSmoothness
}

///|
pub fn LookResponse::to_json(self : LookResponse) -> Json {
  let obj : Map[String, Json] = Map([])
  obj.set("ok", Json::boolean(self.ok))
  obj.set("mode", Json::string(self.mode.to_wire()))
  obj.set("before", self.before.to_json())
  obj.set("after", self.after.to_json())
  obj.set("deltaYaw", Json::number(self.smoothness.delta_yaw))
  obj.set("deltaPitch", Json::number(self.smoothness.delta_pitch))
  obj.set("maxStepRad", Json::number(self.smoothness.max_step_rad))
  obj.set("avgStepRad", Json::number(self.smoothness.avg_step_rad))
  Json::object(obj)
}

///|
#derive(Eq, Debug)
pub(all) struct MoveResponse {
  ok : Bool
  keys : Array[String]
  ms : Int32
  distance_moved : Double
  before_pos : PlayerPos
  after_pos : PlayerPos
  audio_events_delta : Int32
}

///|
pub fn MoveResponse::to_json(self : MoveResponse) -> Json {
  let obj : Map[String, Json] = Map([])
  obj.set("ok", Json::boolean(self.ok))
  let ks : Array[Json] = []
  for k in self.keys {
    ks.push(Json::string(k))
  }
  obj.set("keys", Json::array(ks))
  obj.set("ms", Json::number(self.ms.to_double()))
  obj.set("distanceMoved", Json::number(self.distance_moved))
  obj.set("beforePos", self.before_pos.to_json())
  obj.set("afterPos", self.after_pos.to_json())
  obj.set("audioEventsDelta", Json::number(self.audio_events_delta.to_double()))
  Json::object(obj)
}

///|
#derive(Eq, Debug)
pub(all) struct ScreenshotResponse {
  ok : Bool
  path : String
  bytes : Int32
}

///|
pub fn ScreenshotResponse::to_json(self : ScreenshotResponse) -> Json {
  let obj : Map[String, Json] = Map([])
  obj.set("ok", Json::boolean(self.ok))
  obj.set("path", Json::string(self.path))
  obj.set("bytes", Json::number(self.bytes.to_double()))
  Json::object(obj)
}

///|
#derive(Eq, Debug)
pub(all) struct StopResponse {
  ok : Bool
  stopped : Bool
  console_errors : Array[String]
  page_errors : Array[String]
}

///|
pub fn StopResponse::to_json(self : StopResponse) -> Json {
  let obj : Map[String, Json] = Map([])
  obj.set("ok", Json::boolean(self.ok))
  obj.set("stopped", Json::boolean(self.stopped))
  let ce : Array[Json] = []
  for s in self.console_errors {
    ce.push(Json::string(s))
  }
  let pe : Array[Json] = []
  for s in self.page_errors {
    pe.push(Json::string(s))
  }
  obj.set("consoleErrors", Json::array(ce))
  obj.set("pageErrors", Json::array(pe))
  Json::object(obj)
}

///|
pub fn error_response_json(msg : String) -> Json {
  let obj : Map[String, Json] = Map([])
  obj.set("ok", Json::boolean(false))
  obj.set("error", Json::string(msg))
  Json::object(obj)
}

///|
/// Merge `pid` and `port` into a `/health` JSON response emitted by `start`.
pub fn enrich_health_with_pid(
  raw_json : String,
  pid : Int32,
  port : Int32,
) -> String? {
  match parse_json_opt(raw_json) {
    Some(doc) =>
      match HealthResponse::from_json(doc) {
        Some(h) =>
          if h.ok {
            let enriched : HealthResponse = {
              ok: h.ok,
              url: h.url,
              gpu_renderer: h.gpu_renderer,
              console_errors: h.console_errors,
              page_errors: h.page_errors,
              pid: Some(pid),
              port: Some(port),
            }
            Some(enriched.to_json().stringify(indent=2))
          } else {
            None
          }
        None => None
      }
    None => None
  }
}

///|
/// Pretty-print an HTTP JSON response body (or wrap non-JSON output as `{"raw": ...}`).
pub fn format_response_body(raw_body : String) -> String {
  let input = if raw_body.length() == 0 { "{}" } else { raw_body }
  match parse_json_opt(input) {
    Some(doc) => doc.stringify(indent=2)
    None => {
      let obj : Map[String, Json] = Map([])
      obj.set("raw", Json::string(raw_body))
      Json::object(obj).stringify(indent=2)
    }
  }
}

///|
/// Return true when HTTP status >= 400 or response JSON explicitly reports `"ok": false`.
pub fn is_response_error(status : Int32, raw_body : String) -> Bool {
  if status >= 400 {
    return true
  }
  match parse_json_opt(raw_body) {
    Some(Object(m)) =>
      match m.get("ok") {
        Some(False) => true
        _ => false
      }
    _ => false
  }
}

///|
// ---------------------------------------------------------------------------
// Pure-MoonBit Daemon Request Router & Chromium CDP Bootstrap
// ---------------------------------------------------------------------------

///|
pub fn chromium_executable_candidates() -> Array[String] {
  ["/usr/bin/chromium", "/usr/bin/chromium-browser", "/usr/bin/google-chrome"]
}

///|
/// Build Chromium launch arguments including CDP `--remote-debugging-port` and window size.
pub fn build_cdp_chromium_launch_args(
  opts : StartOptions,
  debug_port : Int32,
  target_url : String,
) -> Array[String] {
  let args = build_chromium_launch_args(opts)
  if !opts.headed {
    args.push("--headless=new")
  }
  args.push("--remote-debugging-port=" + debug_port.to_string())
  args.push(
    "--window-size=" + opts.width.to_string() + "," + opts.height.to_string(),
  )
  args.push(target_url)
  args
}

///|
/// Pure-MoonBit DOM evaluation script for `/hud` telemetry collection.
pub fn hud_eval_js() -> String {
  "(() => { const api = window.__SELUNECRAFT__; const st = api.getState() || {}; const rs = api.getRenderStats() || {}; const sky = api.getSky() || {}; const ad = api.getAudioDebug ? api.getAudioDebug() : null; const overlayHidden = document.getElementById('title-overlay')?.classList.contains('hidden'); const lookHintHidden = document.getElementById('look-hint')?.classList.contains('hidden'); return { playing: Boolean(overlayHidden), lookHintVisible: !lookHintHidden, muteLabel: document.getElementById('btn-mute-label')?.textContent || '', fpsText: document.getElementById('hud-fps')?.textContent || '', modeText: document.getElementById('hud-mode')?.textContent || '', targetText: document.getElementById('hud-target')?.textContent || '', pos: { x: st.x, y: st.y, z: st.z, yaw: st.yaw, pitch: st.pitch }, vitals: { health: st.health, hunger: st.hunger, oxygen: st.oxygen, dead: st.dead }, flags: { onGround: st.onGround, inWater: st.inWater, eyeInWater: st.eye_in_water ?? st.eyeInWater, flying: st.flying, hit: st.hit, hitBlock: st.hitBlock, broken: st.broken, placed: st.placed, slot: st.slot, tod: st.tod }, sky: { phase: sky.phase_name, lunarPhase: sky.lunar_phase, isNight: st.tod >= 0.5 }, render: { loadedChunks: rs.loadedChunks, renderedQuads: rs.renderedQuads, drawCalls: rs.drawCalls, renderedMobs: rs.renderedMobs, renderedItems: rs.renderedItems, passCount: rs.passCount }, audioSummary: ad }; })()"
}

///|
/// Pure-MoonBit DOM evaluation script for `/enter` (dismiss title overlay & stream chunks).
pub fn enter_eval_js() -> String {
  "(async () => { const ov = document.getElementById('title-overlay'); if (ov && !ov.classList.contains('hidden')) { document.getElementById('btn-play')?.click(); } window.__SELUNECRAFT__?.streamAll?.(); await new Promise((r) => setTimeout(r, 700)); return true; })()"
}

///|
/// Pure-MoonBit DOM evaluation script for `/audio` AnalyserNode peak RMS sampling.
pub fn audio_sample_eval_js(sample_ms : Int32) -> String {
  let samples = audio_sample_count(sample_ms)
  "(async () => { const fn = window.__selunecraftAudioDebug; if (typeof fn !== 'function') return { error: 'no audio debug hook' }; let pm = 0, pmu = 0, pa = 0, ps = 0, last = fn(); for (let i = 0; i < " +
  samples.to_string() +
  "; i++) { await new Promise((r) => setTimeout(r, 50)); last = fn(); const m = last.meters || {}; if ((m.masterRms || 0) > pm) pm = m.masterRms; if ((m.musicRms || 0) > pmu) pmu = m.musicRms; if ((m.ambienceRms || 0) > pa) pa = m.ambienceRms; if ((m.sfxRms || 0) > ps) ps = m.sfxRms; } const toDb = (r) => r > 1e-6 ? Number((20 * Math.log10(r)).toFixed(1)) : -120; return { ...last, peakMeters: { masterRms: Number(pm.toFixed(5)), masterDb: toDb(pm), musicRms: Number(pmu.toFixed(5)), musicDb: toDb(pmu), ambienceRms: Number(pa.toFixed(5)), ambienceDb: toDb(pa), sfxRms: Number(ps.toFixed(5)), sfxDb: toDb(ps), audible: pm > 0.001 } }; })()"
}

///|
/// Pure-MoonBit DOM evaluation script for locked-pointer canvas click & hold.
pub fn locked_click_eval_js(button : MouseButton, hold_ms : Int32) -> String {
  let btn_code = button.dom_code()
  let safe_hold = clamp_hold_ms(hold_ms)
  "(async () => { const canvas = document.getElementById('gl-canvas'); const prev = Object.getOwnPropertyDescriptor(document, 'pointerLockElement'); Object.defineProperty(document, 'pointerLockElement', { configurable: true, get: () => canvas }); try { canvas.dispatchEvent(new MouseEvent('mousedown', { bubbles: true, cancelable: true, button: " +
  btn_code.to_string() +
  " })); if (" +
  safe_hold.to_string() +
  " > 0) await new Promise((r) => setTimeout(r, " +
  safe_hold.to_string() +
  ")); window.dispatchEvent(new MouseEvent('mouseup', { bubbles: true, cancelable: true, button: " +
  btn_code.to_string() +
  " })); } finally { if (prev) Object.defineProperty(document, 'pointerLockElement', prev); else delete document.pointerLockElement; } return true; })()"
}

///|
#derive(Eq, Debug)
pub(all) struct DaemonState {
  target_url : String
  gpu_renderer : String
  width : Int32
  height : Int32
  console_errors : Array[String]
  page_errors : Array[String]
}

///|
#derive(Eq, Debug)
pub(all) enum DaemonAction {
  Immediate(status~ : Int32, payload~ : Json)
  ExecuteCdp(route~ : String, commands~ : Array[CdpCommand], hold_ms~ : Int32)
  CaptureScreenshot(out~ : String, command~ : CdpCommand)
  Shutdown(status~ : Int32, payload~ : Json)
}

///|
/// Pure-MoonBit HTTP control router for all 11 daemon routes.
pub fn route_daemon_request(
  state : DaemonState,
  http_method : String,
  route : String,
  raw_body : String,
) -> DaemonAction {
  let body : Json = if http_method == "POST" {
    let trimmed = raw_body.trim().to_owned()
    let text = if trimmed.length() == 0 { "{}" } else { trimmed }
    match parse_json_opt(text) {
      Some(j) => j
      None =>
        return Immediate(
          status=400,
          payload=error_response_json("Invalid JSON body"),
        )
    }
  } else {
    Json::object(Map([]))
  }

  match route {
    "/health" => {
      let resp : HealthResponse = {
        ok: true,
        url: state.target_url,
        gpu_renderer: state.gpu_renderer,
        console_errors: state.console_errors.length(),
        page_errors: state.page_errors.length(),
        pid: None,
        port: None,
      }
      Immediate(status=200, payload=resp.to_json())
    }
    "/enter" =>
      ExecuteCdp(
        route="/enter",
        commands=[
          cdp_eval(1, enter_eval_js(), await_promise=true),
          cdp_eval(2, hud_eval_js(), await_promise=false),
        ],
        hold_ms=0,
      )
    "/hud" =>
      ExecuteCdp(
        route="/hud",
        commands=[cdp_eval(1, hud_eval_js(), await_promise=false)],
        hold_ms=0,
      )
    "/audio" => {
      let sample_ms = decode_audio_request(body)
      ExecuteCdp(
        route="/audio",
        commands=[
          cdp_eval(1, audio_sample_eval_js(sample_ms), await_promise=true),
        ],
        hold_ms=0,
      )
    }
    "/look" => {
      let (dx, dy, steps, mode) = decode_look_request(body)
      let plan = generate_look_plan(
        dx,
        dy,
        steps,
        mode,
        width=state.width,
        height=state.height,
      )
      ExecuteCdp(
        route="/look",
        commands=build_cdp_look_commands(1, plan),
        hold_ms=0,
      )
    }
    "/move" => {
      let (keys, ms) = decode_move_request(body)
      let plan = generate_move_plan(keys, ms)
      ExecuteCdp(
        route="/move",
        commands=build_cdp_move_commands(1, plan),
        hold_ms=plan.clamped_ms,
      )
    }
    "/press" => {
      let key = decode_press_request(body)
      ExecuteCdp(
        route="/press",
        commands=build_cdp_press_commands(1, key),
        hold_ms=0,
      )
    }
    "/click" => {
      let (button, hold_ms, x, y, locked) = decode_click_request(
        body,
        width=state.width,
        height=state.height,
      )
      if locked {
        ExecuteCdp(
          route="/click",
          commands=[
            cdp_eval(
              1,
              locked_click_eval_js(button, hold_ms),
              await_promise=true,
            ),
          ],
          hold_ms=0,
        )
      } else {
        ExecuteCdp(
          route="/click",
          commands=build_cdp_click_commands(1, button, x, y),
          hold_ms~,
        )
      }
    }
    "/screenshot" =>
      match decode_screenshot_request(body) {
        Err(msg) => Immediate(status=400, payload=error_response_json(msg))
        Ok(out) => CaptureScreenshot(out~, command=cdp_screenshot(1))
      }
    "/eval" => {
      let expr = decode_eval_request(body)
      ExecuteCdp(
        route="/eval",
        commands=[cdp_eval(1, expr, await_promise=true)],
        hold_ms=0,
      )
    }
    "/stop" => {
      let resp : StopResponse = {
        ok: true,
        stopped: true,
        console_errors: state.console_errors,
        page_errors: state.page_errors,
      }
      Shutdown(status=200, payload=resp.to_json())
    }
    other =>
      Immediate(
        status=404,
        payload=error_response_json("Unknown route: " + other),
      )
  }
}
