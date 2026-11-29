///|
/// Whitebox unit tests for the Pure MoonBit 1.0 RC1 (`--target js`)
/// SelûneCraft v2 GPU Agent-Player CLI, protocol, CDP/HTTP command builder,
/// JSON telemetry serializer, and smooth look/move step generators.

///|
fn assert_approx(
  actual : Double,
  expected : Double,
  eps : Double,
) -> Unit raise {
  let diff = (actual - expected).abs()
  if diff > eps {
    fail(
      "expected " +
      expected.to_string() +
      " ± " +
      eps.to_string() +
      ", got " +
      actual.to_string(),
    )
  }
}

///|
fn parse_json_or_fail(raw : String) -> Json raise {
  match parse_json_opt(raw) {
    Some(j) => j
    None => fail("invalid JSON: " + raw)
  }
}

///|
test "parse_cli: help, --help, -h, and empty argv" {
  assert_eq(parse_cli([]), Ok(Help))
  assert_eq(parse_cli(["help"]), Ok(Help))
  assert_eq(parse_cli(["--help"]), Ok(Help))
  assert_eq(parse_cli(["-h"]), Ok(Help))
  assert_eq(
    usage_text().contains(
      "start|enter|hud|audio|look|move|press|click|screenshot|eval|stop",
    ),
    true,
  )
}

///|
test "parse_cli: start default flags" {
  assert_eq(parse_cli(["start"]), Ok(Start(StartOptions::default())))
  match parse_cli(["start"]) {
    Ok(Start(opts)) => {
      assert_eq(opts.port, 9101)
      assert_eq(opts.seed, 42)
      assert_eq(opts.mode, Survival)
      assert_eq(opts.difficulty, Moonmeadow)
      assert_eq(opts.tod, "")
      assert_eq(opts.autostart, false)
      assert_eq(opts.width, 1280)
      assert_eq(opts.height, 720)
      assert_eq(opts.url, None)
      assert_eq(opts.headed, false)
      assert_eq(opts.no_gesture_autoplay, false)
    }
    _ => fail("expected Ok(Start)")
  }
}

///|
test "parse_cli: start full options with space and equals syntax" {
  let res = parse_cli([
    "start", "--port", "9205", "--seed=777", "--mode", "creative", "--difficulty=astral",
    "--tod", "midnight", "--autostart", "--width=1920", "--height", "1080", "--headed",
    "--no-gesture-autoplay", "--url=http://127.0.0.1:8080/custom.html",
  ])
  assert_eq(
    res,
    Ok(
      Start({
        port: 9205,
        seed: 777,
        mode: Creative,
        difficulty: Astral,
        tod: "midnight",
        autostart: true,
        width: 1920,
        height: 1080,
        url: Some("http://127.0.0.1:8080/custom.html"),
        headed: true,
        no_gesture_autoplay: true,
      }),
    ),
  )
}

///|
test "parse_cli: _daemon internal subcommand parsing" {
  let res = parse_cli([
    "_daemon", "--port=9109", "--seed=99", "--mode=creative", "--difficulty=astral",
    "--autostart=false",
  ])
  match res {
    Ok(Daemon(opts)) => {
      assert_eq(opts.port, 9109)
      assert_eq(opts.seed, 99)
      assert_eq(opts.mode, Creative)
      assert_eq(opts.difficulty, Astral)
      assert_eq(opts.autostart, false)
    }
    _ => fail("expected Ok(Daemon)")
  }
}

///|
test "parse_cli: enter, hud, and stop defaults and explicit port" {
  assert_eq(parse_cli(["enter"]), Ok(Enter(port=9101)))
  assert_eq(parse_cli(["enter", "--port", "9301"]), Ok(Enter(port=9301)))
  assert_eq(parse_cli(["hud"]), Ok(Hud(port=9101)))
  assert_eq(parse_cli(["hud", "--port=9302"]), Ok(Hud(port=9302)))
  assert_eq(parse_cli(["stop"]), Ok(Stop(port=9101)))
  assert_eq(parse_cli(["stop", "--port", "9303"]), Ok(Stop(port=9303)))
}

///|
test "parse_cli: audio defaults, --sample-ms, and --ms alias" {
  assert_eq(parse_cli(["audio"]), Ok(Audio(port=9101, sample_ms=600)))
  assert_eq(
    parse_cli(["audio", "--port", "9102", "--sample-ms", "1250"]),
    Ok(Audio(port=9102, sample_ms=1250)),
  )
  assert_eq(
    parse_cli(["audio", "--port=9103", "--ms=900"]),
    Ok(Audio(port=9103, sample_ms=900)),
  )
}

///|
test "parse_cli: look defaults, negative deltas, steps, and mode" {
  assert_eq(
    parse_cli(["look"]),
    Ok(Look(port=9101, dx=0.0, dy=0.0, steps=20, mode=Drag)),
  )
  assert_eq(
    parse_cli([
      "look", "--port", "9101", "--dx", "180", "--dy", "-30", "--steps", "24", "--mode",
      "locked",
    ]),
    Ok(Look(port=9101, dx=180.0, dy=-30.0, steps=24, mode=Locked)),
  )
  assert_eq(
    parse_cli(["look", "--dx=-45.5", "--dy=-12.25", "--steps=10", "--mode=drag"]),
    Ok(Look(port=9101, dx=-45.5, dy=-12.25, steps=10, mode=Drag)),
  )
}

///|
test "parse_cli: move defaults, multi-key csv trimming, and duration" {
  assert_eq(parse_cli(["move"]), Ok(Move(port=9101, keys=["KeyW"], ms=800)))
  assert_eq(
    parse_cli([
      "move", "--port", "9110", "--keys", "KeyW, ShiftLeft , Space", "--ms", "1500",
    ]),
    Ok(Move(port=9110, keys=["KeyW", "ShiftLeft", "Space"], ms=1500)),
  )
  assert_eq(
    parse_cli(["move", "--keys= , , "]),
    Ok(Move(port=9101, keys=["KeyW"], ms=800)),
  )
}

///|
test "parse_cli: press defaults, --key, and --keys fallback" {
  assert_eq(parse_cli(["press"]), Ok(Press(port=9101, key="KeyT")))
  assert_eq(
    parse_cli(["press", "--port", "9105", "--key", "KeyE"]),
    Ok(Press(port=9105, key="KeyE")),
  )
  assert_eq(
    parse_cli(["press", "--keys", "Digit3,Digit4"]),
    Ok(Press(port=9101, key="Digit3")),
  )
}

///|
test "parse_cli: click defaults, button, hold-ms, optional x/y, and locked" {
  assert_eq(
    parse_cli(["click"]),
    Ok(Click(port=9101, button=Left, hold_ms=0, x=None, y=None, locked=false)),
  )
  assert_eq(
    parse_cli([
      "click", "--port", "9101", "--button", "right", "--hold-ms", "1200", "--x",
      "640", "--y", "360", "--locked",
    ]),
    Ok(
      Click(
        port=9101,
        button=Right,
        hold_ms=1200,
        x=Some(640.0),
        y=Some(360.0),
        locked=true,
      ),
    ),
  )
  assert_eq(
    parse_cli(["click", "--ms=450"]),
    Ok(Click(port=9101, button=Left, hold_ms=450, x=None, y=None, locked=false)),
  )
}

///|
test "parse_cli: screenshot and eval defaults and explicit flags" {
  assert_eq(parse_cli(["screenshot"]), Ok(Screenshot(port=9101, out="")))
  assert_eq(
    parse_cli(["screenshot", "--port", "9101", "--out", "/tmp/selune/shot.png"]),
    Ok(Screenshot(port=9101, out="/tmp/selune/shot.png")),
  )
  assert_eq(parse_cli(["eval"]), Ok(Eval(port=9101, expr="null")))
  assert_eq(
    parse_cli([
      "eval", "--port=9104", "--expr", "window.__SELUNECRAFT__.getState()",
    ]),
    Ok(Eval(port=9104, expr="window.__SELUNECRAFT__.getState()")),
  )
}

///|
test "parse_cli: error diagnostics for invalid commands, ports, numbers, and enums" {
  assert_eq(parse_cli(["teleport"]), Err(UnknownCommand("teleport")))
  assert_eq(
    format_cli_error(UnknownCommand("teleport")),
    "Unknown command: teleport",
  )
  assert_eq(parse_cli(["hud", "--port", "0"]), Err(InvalidPort(0)))
  assert_eq(parse_cli(["hud", "--port", "70000"]), Err(InvalidPort(70000)))
  assert_eq(parse_cli(["hud", "--port", "abc"]), Err(InvalidInt("port", "abc")))
  assert_eq(
    parse_cli(["look", "--dx", "nope"]),
    Err(InvalidNumber("dx", "nope")),
  )
  assert_eq(
    parse_cli(["look", "--mode", "orbit"]),
    Err(InvalidEnum("mode", "orbit", "drag|locked")),
  )
  assert_eq(
    parse_cli(["start", "--mode", "hardcore"]),
    Err(InvalidEnum("mode", "hardcore", "survival|creative")),
  )
  assert_eq(
    parse_cli(["start", "--difficulty", "nightmare"]),
    Err(InvalidEnum("difficulty", "nightmare", "moonmeadow|astral")),
  )
  assert_eq(
    parse_cli(["click", "--button", "middle"]),
    Err(InvalidEnum("button", "middle", "left|right")),
  )
}

///|
test "build_http_request: routes, methods, and JSON payloads for all RPC subcommands" {
  // Local commands produce None
  assert_eq(build_http_request(Help), None)
  assert_eq(build_http_request(Start(StartOptions::default())), None)
  assert_eq(build_http_request(Daemon(StartOptions::default())), None)

  // Health request
  let health = build_health_request(9101)
  assert_eq(health.http_method, Get)
  assert_eq(health.route, "/health")
  assert_eq(health.body, None)
  assert_eq(health.timeout_ms, 2000)

  // enter -> POST /enter {}
  match build_http_request(Enter(port=9101)) {
    Some(r) => {
      assert_eq(r.http_method, Post)
      assert_eq(r.route, "/enter")
      assert_eq(serialize_http_body(r), Some("{}"))
    }
    None => fail("missing enter request")
  }

  // hud -> GET /hud (no body)
  match build_http_request(Hud(port=9101)) {
    Some(r) => {
      assert_eq(r.http_method, Get)
      assert_eq(r.route, "/hud")
      assert_eq(serialize_http_body(r), None)
    }
    None => fail("missing hud request")
  }

  // audio -> POST /audio {"sampleMs":600}
  match build_http_request(Audio(port=9101, sample_ms=750)) {
    Some(r) => {
      assert_eq(r.route, "/audio")
      let j = parse_json_or_fail(serialize_http_body(r).unwrap())
      assert_eq(decode_audio_request(j), 750)
    }
    None => fail("missing audio request")
  }

  // look -> POST /look {"dx":180,"dy":-30,"steps":20,"mode":"locked"}
  match
    build_http_request(
      Look(port=9101, dx=180.0, dy=-30.0, steps=20, mode=Locked),
    ) {
    Some(r) => {
      assert_eq(r.route, "/look")
      let j = parse_json_or_fail(serialize_http_body(r).unwrap())
      assert_eq(decode_look_request(j), (180.0, -30.0, 20, Locked))
    }
    None => fail("missing look request")
  }

  // move -> POST /move {"keys":["KeyW","Space"],"ms":1000}
  match build_http_request(Move(port=9101, keys=["KeyW", "Space"], ms=1000)) {
    Some(r) => {
      assert_eq(r.route, "/move")
      let j = parse_json_or_fail(serialize_http_body(r).unwrap())
      assert_eq(decode_move_request(j), (["KeyW", "Space"], 1000))
    }
    None => fail("missing move request")
  }

  // press -> POST /press {"key":"KeyF"}
  match build_http_request(Press(port=9101, key="KeyF")) {
    Some(r) => {
      assert_eq(r.route, "/press")
      let j = parse_json_or_fail(serialize_http_body(r).unwrap())
      assert_eq(decode_press_request(j), "KeyF")
    }
    None => fail("missing press request")
  }

  // stop -> POST /stop {}
  match build_http_request(Stop(port=9101)) {
    Some(r) => {
      assert_eq(r.http_method, Post)
      assert_eq(r.route, "/stop")
      assert_eq(serialize_http_body(r), Some("{}"))
    }
    None => fail("missing stop request")
  }
}

///|
test "build_http_request: click omits optional x/y when absent and includes them when set" {
  match
    build_http_request(
      Click(port=9101, button=Left, hold_ms=0, x=None, y=None, locked=false),
    ) {
    Some(r) => {
      let body = serialize_http_body(r).unwrap()
      match parse_json_or_fail(body) {
        Object(m) => {
          assert_eq(m.contains("x"), false)
          assert_eq(m.contains("y"), false)
          assert_eq(m.get("button"), Some(Json::string("left")))
          assert_eq(m.get("holdMs"), Some(Json::number(0.0)))
          assert_eq(m.get("locked"), Some(Json::boolean(false)))
        }
        _ => fail("expected JSON object")
      }
      // Decoder fills viewport center when x/y omitted
      let decoded = decode_click_request(parse_json_or_fail(body))
      assert_eq(decoded, (Left, 0, 640.0, 360.0, false))
    }
    None => fail("missing click request")
  }

  match
    build_http_request(
      Click(
        port=9101,
        button=Right,
        hold_ms=1200,
        x=Some(320.5),
        y=Some(240.25),
        locked=true,
      ),
    ) {
    Some(r) => {
      let body = serialize_http_body(r).unwrap()
      let j = parse_json_or_fail(body)
      assert_eq(decode_click_request(j), (Right, 1200, 320.5, 240.25, true))
    }
    None => fail("missing click request")
  }
}

///|
test "build_http_request: JSON escaping for eval expressions and screenshot paths" {
  let expr = "window.__SELUNECRAFT__.say(\"hello \\\"moon\\\"\")"
  match build_http_request(Eval(port=9101, expr~)) {
    Some(r) => {
      let j = parse_json_or_fail(serialize_http_body(r).unwrap())
      assert_eq(decode_eval_request(j), expr)
    }
    None => fail("missing eval request")
  }

  let shot_path = "/tmp/selune craft/shot \"01\".png"
  match build_http_request(Screenshot(port=9101, out=shot_path)) {
    Some(r) => {
      let j = parse_json_or_fail(serialize_http_body(r).unwrap())
      assert_eq(decode_screenshot_request(j), Ok(shot_path))
    }
    None => fail("missing screenshot request")
  }

  // Empty screenshot out path yields explicit daemon validation error
  let empty_req = build_http_request(Screenshot(port=9101, out="")).unwrap()
  let ej = parse_json_or_fail(serialize_http_body(empty_req).unwrap())
  assert_eq(decode_screenshot_request(ej), Err("Missing out path"))
}

///|
test "daemon builders: child args, target url, url encoding, launch args, and daemon config" {
  let opts : StartOptions = {
    port: 9120,
    seed: 1337,
    mode: Creative,
    difficulty: Astral,
    tod: "dawn twilight",
    autostart: true,
    width: 1600,
    height: 900,
    url: None,
    headed: true,
    no_gesture_autoplay: true,
  }

  let child = build_daemon_child_args("/app/agent-player.js", opts)
  assert_eq(child[0], "/app/agent-player.js")
  assert_eq(child[1], "_daemon")
  assert_eq(child[2], "--port=9120")
  assert_eq(child.contains("--seed=1337"), true)
  assert_eq(child.contains("--mode=creative"), true)
  assert_eq(child.contains("--difficulty=astral"), true)
  assert_eq(child.contains("--tod=dawn twilight"), true)
  assert_eq(child.contains("--autostart"), true)
  assert_eq(child.contains("--headed"), true)
  assert_eq(child.contains("--no-gesture-autoplay"), true)

  assert_eq(
    build_target_url(45123, opts),
    "http://127.0.0.1:45123/web/index.html?seed=1337&mode=creative&difficulty=astral&tod=dawn%20twilight&autostart=1",
  )

  let custom_opts : StartOptions = {
    ..StartOptions::default(),
    url: Some("http://localhost:5173/play"),
  }
  assert_eq(build_target_url(45123, custom_opts), "http://localhost:5173/play")

  let flags_default = build_chromium_launch_args(StartOptions::default())
  assert_eq(flags_default.length(), 5)
  assert_eq(flags_default.contains("--enable-webgl"), true)
  assert_eq(
    flags_default.contains("--autoplay-policy=no-user-gesture-required"),
    false,
  )

  let flags_autoplay = build_chromium_launch_args(opts)
  assert_eq(flags_autoplay.length(), 6)
  assert_eq(
    flags_autoplay.contains("--autoplay-policy=no-user-gesture-required"),
    true,
  )

  // Daemon config JSON round-trip sanity
  let cfg_json = parse_json_or_fail(serialize_daemon_config(opts))
  match cfg_json {
    Object(m) => {
      assert_eq(m.get("port"), Some(Json::number(9120.0)))
      assert_eq(m.get("mode"), Some(Json::string("creative")))
      assert_eq(m.get("autostart"), Some(Json::boolean(true)))
    }
    _ => fail("expected daemon config object")
  }
}

///|
test "static server helpers: MIME types and path-traversal guard" {
  assert_eq(mime_type_for_path("/web/index.html"), "text/html; charset=utf-8")
  assert_eq(
    mime_type_for_path("/web/main.js"),
    "text/javascript; charset=utf-8",
  )
  assert_eq(
    mime_type_for_path("/web/selunecraft_mbt.mjs"),
    "text/javascript; charset=utf-8",
  )
  assert_eq(mime_type_for_path("/launcher.css"), "text/css; charset=utf-8")
  assert_eq(
    mime_type_for_path("/web/audio/manifest.json"),
    "application/json; charset=utf-8",
  )
  assert_eq(
    mime_type_for_path("/web/selunecraft_wasm_gc.wasm"),
    "application/wasm",
  )
  assert_eq(mime_type_for_path("/shot.PNG"), "image/png")
  assert_eq(mime_type_for_path("/icon.svg"), "image/svg+xml")
  assert_eq(mime_type_for_path("/track.mp3"), "audio/mpeg")
  assert_eq(mime_type_for_path("/favicon.ico"), "image/x-icon")
  assert_eq(mime_type_for_path("/data.bin"), "application/octet-stream")

  assert_eq(is_safe_relative_url_path("/web/index.html"), true)
  assert_eq(is_safe_relative_url_path("/web/audio/step_grass.mp3"), true)
  assert_eq(is_safe_relative_url_path("/../../etc/passwd"), false)
  assert_eq(is_safe_relative_url_path("/web/../secret"), false)
  assert_eq(is_safe_relative_url_path("/web\\index.html"), false)
  assert_eq(is_safe_relative_url_path("/web/index.html\u{0000}.png"), false)
}

///|
test "generate_look_plan: exact multi-step look-delta distribution for even, repeating, negative, and zero deltas" {
  // Even division: 180 / 20 = 9.0, -30 / 20 = -1.5
  let plan = generate_look_plan(180.0, -30.0, 20, Drag)
  assert_eq(plan.clamped_steps, 20)
  assert_eq(plan.start_x, 640.0)
  assert_eq(plan.start_y, 360.0)
  assert_eq(plan.steps.length(), 20)
  let mut sum_x = 0.0
  let mut sum_y = 0.0
  for s in plan.steps {
    assert_approx(s.delta_x, 9.0, 1.0e-12)
    assert_approx(s.delta_y, -1.5, 1.0e-12)
    assert_eq(s.delay_ms, 16)
    sum_x = sum_x + s.delta_x
    sum_y = sum_y + s.delta_y
  }
  assert_approx(sum_x, 180.0, 1.0e-12)
  assert_approx(sum_y, -30.0, 1.0e-12)
  assert_approx(plan.steps[19].abs_x, 820.0, 1.0e-12)
  assert_approx(plan.steps[19].abs_y, 330.0, 1.0e-12)

  // Non-terminating fractions: 100 / 7 and -50 / 7 must sum EXACTLY to (100, -50) with uniform step size
  let odd = generate_look_plan(100.0, -50.0, 7, Locked)
  assert_eq(odd.clamped_steps, 7)
  let mut odd_sx = 0.0
  let mut odd_sy = 0.0
  for s in odd.steps {
    assert_approx(s.delta_x, 100.0 / 7.0, 1.0e-12)
    assert_approx(s.delta_y, -50.0 / 7.0, 1.0e-12)
    assert_eq(s.delay_ms, 0)
    odd_sx = odd_sx + s.delta_x
    odd_sy = odd_sy + s.delta_y
  }
  assert_approx(odd_sx, 100.0, 1.0e-12)
  assert_approx(odd_sy, -50.0, 1.0e-12)
  assert_approx(odd.steps[6].abs_x, 740.0, 1.0e-12)
  assert_approx(odd.steps[6].abs_y, 310.0, 1.0e-12)

  // Zero movement still produces valid steps without NaN
  let zero = generate_look_plan(0.0, 0.0, 5, Drag)
  assert_eq(zero.steps.length(), 5)
  assert_eq(zero.steps[4].abs_x, 640.0)
  assert_eq(zero.steps[4].abs_y, 360.0)
}

///|
test "generate_look_plan: step clamping [1, 120] and custom viewport center" {
  let lo = generate_look_plan(40.0, 20.0, 0, Drag, width=1001, height=701)
  assert_eq(lo.clamped_steps, 1)
  assert_eq(lo.steps.length(), 1)
  assert_eq(lo.start_x, 501.0)
  assert_eq(lo.start_y, 351.0)
  assert_eq(lo.steps[0].delta_x, 40.0)
  assert_eq(lo.steps[0].abs_x, 541.0)

  let neg = generate_look_plan(12.0, -6.0, -10, Locked)
  assert_eq(neg.clamped_steps, 1)
  assert_eq(neg.steps[0].delta_x, 12.0)

  let hi = generate_look_plan(240.0, -120.0, 999, Drag)
  assert_eq(hi.clamped_steps, 120)
  assert_eq(hi.steps.length(), 120)
  assert_approx(hi.steps[0].delta_x, 2.0, 1.0e-12)
  assert_approx(hi.steps[119].abs_x, 880.0, 1.0e-12)
  assert_approx(hi.steps[119].abs_y, 240.0, 1.0e-12)
}

///|
test "compute_look_smoothness: delta yaw/pitch and max/avg step radians" {
  let before : CamPose = { yaw: 0.1, pitch: 0.0, }
  let after : CamPose = { yaw: 0.4, pitch: -0.15, }
  let samples : Array[CamPose] = [
    { yaw: 0.10, pitch: 0.0, },
    { yaw: 0.18, pitch: -0.05, },
    { yaw: 0.30, pitch: -0.10, },
    { yaw: 0.40, pitch: -0.15, },
  ]
  let stats = compute_look_smoothness(before, after, samples)
  assert_eq(stats.delta_yaw, 0.3)
  assert_eq(stats.delta_pitch, -0.15)
  assert_eq(stats.max_step_rad, 0.12)
  assert_eq(stats.avg_step_rad, 0.1)

  // Empty or single sample produces 0 step stats
  let single = compute_look_smoothness(before, after, [before])
  assert_eq(single.max_step_rad, 0.0)
  assert_eq(single.avg_step_rad, 0.0)
}

///|
test "generate_move_plan: duration clamping, tick slicing, step ordering, and move distance" {
  let plan = generate_move_plan(["KeyW", "ShiftLeft"], 130, tick_ms=50)
  assert_eq(plan.keys, ["KeyW", "ShiftLeft"])
  assert_eq(plan.clamped_ms, 130)
  // Expect: KeyDown W, KeyDown ShiftLeft, Wait 50, Wait 50, Wait 30, KeyUp W, KeyUp ShiftLeft, Settle 80
  assert_eq(plan.steps, [
    KeyDown("KeyW"),
    KeyDown("ShiftLeft"),
    Wait(50),
    Wait(50),
    Wait(30),
    KeyUp("KeyW"),
    KeyUp("ShiftLeft"),
    Settle(80),
  ])

  // Low clamp -> 50ms, empty keys fallback -> ["KeyW"]
  let low = generate_move_plan([], 10)
  assert_eq(low.keys, ["KeyW"])
  assert_eq(low.clamped_ms, 50)

  // High clamp -> 10000ms; total wait sum must equal 10000
  let high = generate_move_plan(["KeyD"], 99999, tick_ms=250)
  assert_eq(high.clamped_ms, 10000)
  let mut wait_sum = 0
  for step in high.steps {
    match step {
      Wait(ms) => wait_sum = wait_sum + ms
      _ => ()
    }
  }
  assert_eq(wait_sum, 10000)

  // 3-4-5 right triangle horizontal displacement
  assert_eq(compute_move_distance(1.0, 2.0, 4.0, 6.0), 5.0)
  assert_eq(compute_move_distance(0.0, 0.0, 1.0, 1.0), 1.414)
}

///|
test "audio telemetry: sample count, rms_to_db, peak meters, and JSON serialization" {
  assert_eq(audio_sample_count(100), 4)
  assert_eq(audio_sample_count(600), 12)
  assert_eq(audio_sample_count(625), 13)
  assert_eq(rms_to_db(0.0), -120.0)
  assert_eq(rms_to_db(1.0e-7), -120.0)
  assert_eq(rms_to_db(0.1), -20.0)
  assert_eq(rms_to_db(1.0), 0.0)

  let peaks = compute_audio_peaks([
    { master_rms: 0.01, music_rms: 0.005, ambience_rms: 0.002, sfx_rms: 0.0, },
    { master_rms: 0.1, music_rms: 0.05, ambience_rms: 0.004, sfx_rms: 0.02, },
  ])
  assert_eq(peaks.master_rms, 0.1)
  assert_eq(peaks.master_db, -20.0)
  assert_eq(peaks.music_rms, 0.05)
  assert_eq(peaks.ambience_rms, 0.004)
  assert_eq(peaks.sfx_rms, 0.02)
  assert_eq(peaks.audible, true)

  let silent = compute_audio_peaks([
    { master_rms: 0.0005, music_rms: 0.0, ambience_rms: 0.0, sfx_rms: 0.0, },
  ])
  assert_eq(silent.audible, false)

  match peaks.to_json() {
    Object(m) => {
      assert_eq(m.get("audible"), Some(Json::boolean(true)))
      assert_eq(m.get("masterDb"), Some(Json::number(-20.0)))
    }
    _ => fail("expected peak meters object")
  }
}

///|
test "CDP command builder: navigate, eval, screenshot, keys, look, move, press, and click" {
  // Key descriptors
  assert_eq(describe_key("KeyW"), {
    code: "KeyW",
    key: "w",
    windows_virtual_key_code: 87,
  })
  assert_eq(describe_key("Digit5"), {
    code: "Digit5",
    key: "5",
    windows_virtual_key_code: 53,
  })
  assert_eq(describe_key("Space"), {
    code: "Space",
    key: " ",
    windows_virtual_key_code: 32,
  })
  assert_eq(describe_key("ShiftLeft"), {
    code: "ShiftLeft",
    key: "Shift",
    windows_virtual_key_code: 16,
  })
  assert_eq(describe_key("Escape"), {
    code: "Escape",
    key: "Escape",
    windows_virtual_key_code: 27,
  })

  // Page.navigate, Runtime.evaluate, Page.captureScreenshot
  let nav = cdp_navigate(1, "http://127.0.0.1:8000/web/index.html")
  assert_eq(nav.method_name, "Page.navigate")
  let ev = cdp_eval(2, "1 + 2")
  assert_eq(ev.method_name, "Runtime.evaluate")
  assert_eq(ev.to_json().stringify().contains("\"(1 + 2)\""), true)
  let shot = cdp_screenshot(3)
  assert_eq(shot.method_name, "Page.captureScreenshot")
  assert_eq(shot.to_json().stringify().contains("\"png\""), true)

  // Drag look plan -> 1 move + 1 press + N moves + 1 release = N + 3 commands
  let drag_plan = generate_look_plan(60.0, -20.0, 4, Drag)
  let drag_cmds = build_cdp_look_commands(10, drag_plan)
  assert_eq(drag_cmds.length(), 7)
  assert_eq(drag_cmds[0].id, 10)
  assert_eq(drag_cmds[6].id, 16)
  assert_eq(
    drag_cmds[1].to_json().stringify().contains("\"mousePressed\""),
    true,
  )
  assert_eq(
    drag_cmds[6].to_json().stringify().contains("\"mouseReleased\""),
    true,
  )

  // Locked look plan -> 1 Runtime.evaluate pointer-lock command
  let locked_plan = generate_look_plan(60.0, -20.0, 3, Locked)
  let locked_cmds = build_cdp_look_commands(20, locked_plan)
  assert_eq(locked_cmds.length(), 1)
  assert_eq(locked_cmds[0].method_name, "Runtime.evaluate")
  assert_eq(
    locked_cmds[0].to_json().stringify().contains("pointerLockElement"),
    true,
  )

  // Move, press, click CDP sequences
  let move_cmds = build_cdp_move_commands(
    30,
    generate_move_plan(["KeyW", "KeyD"], 200),
  )
  assert_eq(move_cmds.length(), 4)
  assert_eq(move_cmds[0].to_json().stringify().contains("\"keyDown\""), true)
  assert_eq(move_cmds[3].to_json().stringify().contains("\"keyUp\""), true)

  let press_cmds = build_cdp_press_commands(40, "KeyT")
  assert_eq(press_cmds.length(), 2)
  assert_eq(press_cmds[0].method_name, "Input.dispatchKeyEvent")

  let click_cmds = build_cdp_click_commands(50, Right, 640.0, 360.0)
  assert_eq(click_cmds.length(), 3)
  assert_eq(click_cmds[1].to_json().stringify().contains("\"right\""), true)
}

///|
test "JSON response telemetry envelopes, health enrichment, and error classification" {
  let health_raw = HealthResponse::{
      ok: true,
      url: "http://127.0.0.1:41000/web/index.html?seed=42",
      gpu_renderer: "ANGLE (NVIDIA)",
      console_errors: 0,
      page_errors: 0,
      pid: None,
      port: None,
    }
    .to_json()
    .stringify()

  let enriched = enrich_health_with_pid(health_raw, 4242, 9101).unwrap()
  let parsed_health = HealthResponse::from_json(parse_json_or_fail(enriched)).unwrap()
  assert_eq(parsed_health.pid, Some(4242))
  assert_eq(parsed_health.port, Some(9101))
  assert_eq(parsed_health.gpu_renderer, "ANGLE (NVIDIA)")

  let pos : PlayerPos = { x: 10.5, y: 24.0, z: -8.25, yaw: 1.5, pitch: -0.2, }
  assert_eq(PlayerPos::from_json(pos.to_json()), Some(pos))

  let hud : HudTelemetry = {
    playing: true,
    look_hint_visible: false,
    mute_label: "Mute",
    fps_text: "60 FPS",
    mode_text: "SURVIVAL",
    target_text: "STONE",
    pos,
    vitals: { health: 20.0, hunger: 18.0, oxygen: 20.0, dead: false, },
    sky: { phase: "NOON", lunar_phase: 0.25, is_night: false, },
    render: {
      loaded_chunks: 49,
      rendered_quads: 12400,
      draw_calls: 19,
      rendered_mobs: 4,
      rendered_items: 2,
      pass_count: 9,
    },
  }
  assert_eq(hud.to_json().stringify().contains("\"loadedChunks\":49"), true)

  let look_resp : LookResponse = {
    ok: true,
    mode: Drag,
    before: { yaw: 0.0, pitch: 0.0, },
    after: { yaw: 0.5, pitch: -0.1, },
    smoothness: {
      delta_yaw: 0.5,
      delta_pitch: -0.1,
      max_step_rad: 0.05,
      avg_step_rad: 0.025,
    },
  }
  assert_eq(look_resp.to_json().stringify().contains("\"deltaYaw\":0.5"), true)

  let move_resp : MoveResponse = {
    ok: true,
    keys: ["KeyW"],
    ms: 800,
    distance_moved: 3.456,
    before_pos: pos,
    after_pos: { ..pos, x: 13.956, },
    audio_events_delta: 4,
  }
  assert_eq(
    move_resp.to_json().stringify().contains("\"distanceMoved\":3.456"),
    true,
  )

  let shot_resp : ScreenshotResponse = {
    ok: true,
    path: "/tmp/a.png",
    bytes: 48120,
  }
  assert_eq(shot_resp.to_json().stringify().contains("\"bytes\":48120"), true)

  let stop_resp : StopResponse = {
    ok: true,
    stopped: true,
    console_errors: [],
    page_errors: [],
  }
  assert_eq(stop_resp.to_json().stringify().contains("\"stopped\":true"), true)

  // Error detection & fallback formatting
  assert_eq(is_response_error(200, "{\"ok\":true}"), false)
  assert_eq(is_response_error(200, "{\"ok\":false,\"error\":\"boom\"}"), true)
  assert_eq(is_response_error(404, "{\"ok\":true}"), true)
  assert_eq(is_response_error(500, "internal error"), true)
  assert_eq(
    format_response_body("plain text").contains("\"raw\": \"plain text\""),
    true,
  )
  assert_eq(MouseButton::Left.dom_code(), 0)
  assert_eq(MouseButton::Right.dom_code(), 2)
}

///|
test "route_daemon_request: dispatches all 11 daemon routes, 400 invalid JSON, and 404 unknown route" {
  let state : DaemonState = {
    target_url: "http://127.0.0.1:41234/web/index.html?seed=42",
    gpu_renderer: "ANGLE (NVIDIA)",
    width: 1280,
    height: 720,
    console_errors: [],
    page_errors: [],
  }

  // /health -> 200 immediate
  match route_daemon_request(state, "GET", "/health", "") {
    Immediate(status~, payload~) => {
      assert_eq(status, 200)
      assert_eq(
        payload.stringify().contains("\"gpuRenderer\":\"ANGLE (NVIDIA)\""),
        true,
      )
    }
    _ => fail("expected Immediate for /health")
  }

  // /enter -> 2 Runtime.evaluate CDP commands
  match route_daemon_request(state, "POST", "/enter", "{}") {
    ExecuteCdp(route~, commands~, hold_ms~) => {
      assert_eq(route, "/enter")
      assert_eq(commands.length(), 2)
      assert_eq(hold_ms, 0)
    }
    _ => fail("expected ExecuteCdp for /enter")
  }

  // /hud -> 1 Runtime.evaluate CDP command
  match route_daemon_request(state, "GET", "/hud", "") {
    ExecuteCdp(route~, commands~, ..) => {
      assert_eq(route, "/hud")
      assert_eq(commands.length(), 1)
      assert_eq(
        commands[0].to_json().stringify().contains("__SELUNECRAFT__"),
        true,
      )
    }
    _ => fail("expected ExecuteCdp for /hud")
  }

  // /audio -> 1 Runtime.evaluate CDP command with audio sample loop
  match route_daemon_request(state, "POST", "/audio", "{\"sampleMs\":800}") {
    ExecuteCdp(route~, commands~, ..) => {
      assert_eq(route, "/audio")
      assert_eq(commands.length(), 1)
      assert_eq(commands[0].to_json().stringify().contains("i < 16"), true)
    }
    _ => fail("expected ExecuteCdp for /audio")
  }

  // /look drag -> steps + 3 CDP mouse commands
  match
    route_daemon_request(
      state, "POST", "/look", "{\"dx\":120,\"dy\":-24,\"steps\":6,\"mode\":\"drag\"}",
    ) {
    ExecuteCdp(route~, commands~, ..) => {
      assert_eq(route, "/look")
      assert_eq(commands.length(), 9)
    }
    _ => fail("expected ExecuteCdp for /look drag")
  }

  // /look locked -> 1 pointer-lock Runtime.evaluate command
  match
    route_daemon_request(
      state, "POST", "/look", "{\"dx\":90,\"dy\":15,\"steps\":5,\"mode\":\"locked\"}",
    ) {
    ExecuteCdp(route~, commands~, ..) => {
      assert_eq(route, "/look")
      assert_eq(commands.length(), 1)
      assert_eq(commands[0].method_name, "Runtime.evaluate")
    }
    _ => fail("expected ExecuteCdp for /look locked")
  }

  // /move -> 2*keys CDP key events + clamped hold_ms
  match
    route_daemon_request(
      state, "POST", "/move", "{\"keys\":[\"KeyW\",\"ShiftLeft\"],\"ms\":1200}",
    ) {
    ExecuteCdp(route~, commands~, hold_ms~) => {
      assert_eq(route, "/move")
      assert_eq(commands.length(), 4)
      assert_eq(hold_ms, 1200)
    }
    _ => fail("expected ExecuteCdp for /move")
  }

  // /press -> 2 CDP key events
  match route_daemon_request(state, "POST", "/press", "{\"key\":\"KeyE\"}") {
    ExecuteCdp(route~, commands~, ..) => {
      assert_eq(route, "/press")
      assert_eq(commands.length(), 2)
    }
    _ => fail("expected ExecuteCdp for /press")
  }

  // /click normal & locked
  match
    route_daemon_request(
      state, "POST", "/click", "{\"button\":\"right\",\"holdMs\":500,\"locked\":false}",
    ) {
    ExecuteCdp(route~, commands~, hold_ms~) => {
      assert_eq(route, "/click")
      assert_eq(commands.length(), 3)
      assert_eq(hold_ms, 500)
    }
    _ => fail("expected ExecuteCdp for /click")
  }
  match
    route_daemon_request(
      state, "POST", "/click", "{\"button\":\"left\",\"holdMs\":900,\"locked\":true}",
    ) {
    ExecuteCdp(route~, commands~, ..) => {
      assert_eq(route, "/click")
      assert_eq(commands.length(), 1)
      assert_eq(
        commands[0].to_json().stringify().contains("pointerLockElement"),
        true,
      )
    }
    _ => fail("expected ExecuteCdp for /click locked")
  }

  // /screenshot valid & missing out
  match
    route_daemon_request(
      state, "POST", "/screenshot", "{\"out\":\"/tmp/frame.png\"}",
    ) {
    CaptureScreenshot(out~, command~) => {
      assert_eq(out, "/tmp/frame.png")
      assert_eq(command.method_name, "Page.captureScreenshot")
    }
    _ => fail("expected CaptureScreenshot")
  }
  match route_daemon_request(state, "POST", "/screenshot", "{}") {
    Immediate(status~, payload~) => {
      assert_eq(status, 400)
      assert_eq(payload.stringify().contains("Missing out path"), true)
    }
    _ => fail("expected 400 for empty screenshot out")
  }

  // /eval
  match route_daemon_request(state, "POST", "/eval", "{\"expr\":\"2 + 2\"}") {
    ExecuteCdp(route~, commands~, ..) => {
      assert_eq(route, "/eval")
      assert_eq(commands.length(), 1)
      assert_eq(commands[0].to_json().stringify().contains("(2 + 2)"), true)
    }
    _ => fail("expected ExecuteCdp for /eval")
  }

  // /stop -> Shutdown 200
  match route_daemon_request(state, "POST", "/stop", "{}") {
    Shutdown(status~, payload~) => {
      assert_eq(status, 200)
      assert_eq(payload.stringify().contains("\"stopped\":true"), true)
    }
    _ => fail("expected Shutdown for /stop")
  }

  // Invalid JSON -> 400, unknown route -> 404
  match route_daemon_request(state, "POST", "/look", "{not valid json") {
    Immediate(status~, payload~) => {
      assert_eq(status, 400)
      assert_eq(payload.stringify().contains("Invalid JSON body"), true)
    }
    _ => fail("expected 400 for invalid JSON")
  }
  match route_daemon_request(state, "GET", "/nonexistent", "") {
    Immediate(status~, payload~) => {
      assert_eq(status, 404)
      assert_eq(
        payload.stringify().contains("Unknown route: /nonexistent"),
        true,
      )
    }
    _ => fail("expected 404 for unknown route")
  }
}

///|
test "CDP Chromium launch args and all CliError formatters" {
  let headless_args = build_cdp_chromium_launch_args(
    StartOptions::default(),
    9222,
    "http://127.0.0.1:40000/web/index.html?seed=42",
  )
  assert_eq(headless_args.contains("--headless=new"), true)
  assert_eq(headless_args.contains("--remote-debugging-port=9222"), true)
  assert_eq(headless_args.contains("--window-size=1280,720"), true)
  assert_eq(
    headless_args[headless_args.length() - 1],
    "http://127.0.0.1:40000/web/index.html?seed=42",
  )

  let headed_args = build_cdp_chromium_launch_args(
    { ..StartOptions::default(), headed: true, no_gesture_autoplay: true, },
    9223,
    "http://127.0.0.1:40001/web/index.html",
  )
  assert_eq(headed_args.contains("--headless=new"), false)
  assert_eq(
    headed_args.contains("--autoplay-policy=no-user-gesture-required"),
    true,
  )
  assert_eq(chromium_executable_candidates().length(), 3)

  assert_eq(
    format_cli_error(InvalidInt("seed", "x")),
    "Invalid integer for --seed: x",
  )
  assert_eq(
    format_cli_error(InvalidNumber("dx", "y")),
    "Invalid number for --dx: y",
  )
  assert_eq(
    format_cli_error(InvalidEnum("mode", "z", "drag|locked")),
    "Invalid value for --mode: 'z' (expected drag|locked)",
  )
  assert_eq(
    format_cli_error(InvalidPort(0)),
    "Invalid port: 0 (expected 1..65535)",
  )
}
