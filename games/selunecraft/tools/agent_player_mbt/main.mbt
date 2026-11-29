///|
/// Pure MoonBit 1.0 RC1 (`--target js`) entrypoint for the SelûneCraft v2
/// GPU Agent-Player CLI.
///
/// Minimal `extern "js"` bindings strictly wrap Node built-ins
/// (`node:http`, `node:child_process`, `node:fs`) and process lifecycle;
/// all CLI parsing, validation, HTTP/CDP command building, daemon routing,
/// smooth look/move planning, and JSON telemetry formatting execute in
/// pure MoonBit (`protocol.mbt`).

///|
extern "js" fn js_argv() -> FixedArray[String] =
  #| () => process.argv.slice(2)

///|
extern "js" fn js_script_path() -> String =
  #| () => process.argv[1] || ""

///|
extern "js" fn js_cwd() -> String =
  #| () => process.cwd()

///|
extern "js" fn js_env(name : String) -> String =
  #| (name) => process.env[name] || ""

///|
extern "js" fn js_exit(code : Int32) -> Unit =
  #| (code) => { process.exit(code); }

///|
extern "js" fn js_eprintln(msg : String) -> Unit =
  #| (msg) => { process.stderr.write(String(msg) + "\n"); }

///|
extern "js" fn js_now_ms() -> Double =
  #| () => Date.now()

///|
extern "js" fn js_set_timeout(ms : Int32, cb : () -> Unit) -> Unit =
  #| (ms, cb) => { setTimeout(() => cb(), ms); }

///|
extern "js" fn js_fs_exists(file_path : String) -> Bool =
  #| (p) => {
  #|   const fs = process.getBuiltinModule("node:fs");
  #|   try { return fs.existsSync(p); } catch { return false; }
  #| }

///|
extern "js" fn js_fs_file_size(file_path : String) -> Int32 =
  #| (p) => {
  #|   const fs = process.getBuiltinModule("node:fs");
  #|   try { return fs.statSync(p).size; } catch { return -1; }
  #| }

///|
extern "js" fn js_fs_mkdir_parent(file_path : String) -> Unit =
  #| (p) => {
  #|   const fs = process.getBuiltinModule("node:fs");
  #|   const i = p.lastIndexOf("/");
  #|   if (i > 0) { try { fs.mkdirSync(p.slice(0, i), { recursive: true }); } catch {} }
  #| }

///|
extern "js" fn js_fs_write_base64(file_path : String, b64 : String) -> Int32 =
  #| (p, b64) => {
  #|   const fs = process.getBuiltinModule("node:fs");
  #|   const buf = Buffer.from(b64, "base64");
  #|   fs.writeFileSync(p, buf);
  #|   return buf.length;
  #| }

///|
extern "js" fn js_spawn_detached(
  exe : String,
  args : FixedArray[String],
) -> Int32 =
  #| (exe, args) => {
  #|   const cp = process.getBuiltinModule("node:child_process");
  #|   const bin = exe || process.execPath;
  #|   const child = cp.spawn(bin, args, { detached: true, stdio: "ignore" });
  #|   child.unref();
  #|   return child.pid || 0;
  #| }

///|
extern "js" fn js_http_request(
  host : String,
  port : Int32,
  http_method : String,
  route : String,
  body : String,
  has_body : Bool,
  timeout_ms : Int32,
  on_done : (Int32, String, String) -> Unit,
) -> Unit =
  #| (host, port, method, route, body, hasBody, timeoutMs, onDone) => {
  #|   const http = process.getBuiltinModule("node:http");
  #|   const headers = hasBody
  #|     ? { "Content-Type": "application/json", "Content-Length": Buffer.byteLength(body) }
  #|     : {};
  #|   let settled = false;
  #|   const finish = (status, data, err) => {
  #|     if (settled) return;
  #|     settled = true;
  #|     onDone(status, data, err);
  #|   };
  #|   const req = http.request(
  #|     { hostname: host, port, path: route, method, headers, timeout: timeoutMs },
  #|     (res) => {
  #|       let chunks = "";
  #|       res.setEncoding("utf8");
  #|       res.on("data", (d) => { chunks += d; });
  #|       res.on("end", () => finish(res.statusCode || 0, chunks, ""));
  #|     }
  #|   );
  #|   req.on("error", (e) => finish(0, "", String(e?.message || e)));
  #|   req.on("timeout", () => req.destroy(new Error("Request timed out")));
  #|   if (hasBody) req.write(body);
  #|   req.end();
  #| }

///|
extern "js" fn js_start_static_server(
  root_dir : String,
  mime_lookup : (String) -> String,
  safe_path : (String) -> Bool,
  on_listening : (Int32) -> Unit,
) -> Unit =
  #| (rootDir, mimeLookup, safePath, onListening) => {
  #|   const http = process.getBuiltinModule("node:http");
  #|   const fs = process.getBuiltinModule("node:fs");
  #|   const srv = http.createServer((req, res) => {
  #|     const urlPath = decodeURIComponent((req.url || "/").split("?")[0]);
  #|     if (!safePath(urlPath)) { res.writeHead(403); return res.end("Forbidden"); }
  #|     let fp = rootDir + (urlPath === "/" ? "/index.html" : urlPath);
  #|     if (fs.existsSync(fp) && fs.statSync(fp).isDirectory()) fp = fp + "/index.html";
  #|     if (!fs.existsSync(fp)) { res.writeHead(404); return res.end("Not found"); }
  #|     const stat = fs.statSync(fp);
  #|     res.writeHead(200, {
  #|       "Content-Type": mimeLookup(fp),
  #|       "Content-Length": stat.size,
  #|       "Cache-Control": "no-cache",
  #|     });
  #|     if (req.method === "HEAD") return res.end();
  #|     fs.createReadStream(fp).pipe(res);
  #|   });
  #|   srv.listen(0, "127.0.0.1", () => onListening(srv.address().port));
  #| }

///|
extern "js" fn js_start_control_server(
  port : Int32,
  on_request : (String, String, String, (Int32, String) -> Unit) -> Unit,
  on_listening : () -> Unit,
) -> Unit =
  #| (port, onRequest, onListening) => {
  #|   const http = process.getBuiltinModule("node:http");
  #|   const srv = http.createServer(async (req, res) => {
  #|     let body = "";
  #|     if (req.method === "POST") {
  #|       const chunks = [];
  #|       for await (const c of req) chunks.push(c);
  #|       body = Buffer.concat(chunks).toString("utf8");
  #|     }
  #|     onRequest(req.method || "GET", req.url || "/", body, (status, jsonText) => {
  #|       res.writeHead(status, {
  #|         "Content-Type": "application/json",
  #|         "Content-Length": Buffer.byteLength(jsonText),
  #|       });
  #|       res.end(jsonText);
  #|     });
  #|   });
  #|   srv.listen(port, "127.0.0.1", () => onListening());
  #| }

///|
extern "js" fn js_cdp_send_batch(
  debug_port : Int32,
  commands_json : FixedArray[String],
  hold_ms : Int32,
  on_done : (Bool, String) -> Unit,
) -> Unit =
  #| (debugPort, commandsJson, holdMs, onDone) => {
  #|   const http = process.getBuiltinModule("node:http");
  #|   http.get(`http://127.0.0.1:${debugPort}/json/list`, (res) => {
  #|     let raw = "";
  #|     res.setEncoding("utf8");
  #|     res.on("data", (d) => { raw += d; });
  #|     res.on("end", async () => {
  #|       try {
  #|         const targets = JSON.parse(raw);
  #|         const page = targets.find((t) => t.type === "page" && t.webSocketDebuggerUrl);
  #|         if (!page) return onDone(false, "No CDP page target available");
  #|         const ws = new WebSocket(page.webSocketDebuggerUrl);
  #|         await new Promise((ok, bad) => { ws.onopen = ok; ws.onerror = bad; });
  #|         let lastResult = null;
  #|         const sendOne = (cmdStr) => new Promise((ok, bad) => {
  #|           const parsed = JSON.parse(cmdStr);
  #|           const handler = (ev) => {
  #|             const msg = JSON.parse(String(ev.data));
  #|             if (msg.id === parsed.id) {
  #|               ws.removeEventListener("message", handler);
  #|               if (msg.error) bad(new Error(msg.error.message || "CDP error"));
  #|               else ok(msg.result || {});
  #|             }
  #|           };
  #|           ws.addEventListener("message", handler);
  #|           ws.send(cmdStr);
  #|         });
  #|         for (let i = 0; i < commandsJson.length; i++) {
  #|           lastResult = await sendOne(commandsJson[i]);
  #|           if (holdMs > 0 && i === Math.floor(commandsJson.length / 2) - 1) {
  #|             await new Promise((r) => setTimeout(r, holdMs));
  #|           }
  #|         }
  #|         ws.close();
  #|         onDone(true, JSON.stringify(lastResult || {}));
  #|       } catch (e) {
  #|         onDone(false, String(e?.message || e));
  #|       }
  #|     });
  #|   }).on("error", (e) => onDone(false, String(e?.message || e)));
  #| }

///|
pub fn fs_exists(file_path : String) -> Bool {
  js_fs_exists(file_path)
}

///|
pub fn fs_file_size(file_path : String) -> Int32 {
  js_fs_file_size(file_path)
}

///|
pub fn fs_mkdir_parent(file_path : String) -> Unit {
  js_fs_mkdir_parent(file_path)
}

///|
pub fn find_game_dir() -> String {
  let cwd = js_cwd()
  if js_fs_exists(cwd + "/web/index.html") {
    return cwd
  }
  if js_fs_exists(cwd + "/games/selunecraft/web/index.html") {
    return cwd + "/games/selunecraft"
  }
  cwd
}

///|
pub fn resolve_chromium_exe() -> String {
  let env1 = js_env("CHROMIUM_PATH")
  if env1.length() > 0 && js_fs_exists(env1) {
    return env1
  }
  let env2 = js_env("AGENT_BROWSER_EXECUTABLE_PATH")
  if env2.length() > 0 && js_fs_exists(env2) {
    return env2
  }
  for cand in chromium_executable_candidates() {
    if js_fs_exists(cand) {
      return cand
    }
  }
  ""
}

///|
/// Execute an `HttpRequestSpec` over Node `node:http`, calling `on_done(status, body, err)`.
pub fn send_http_spec(
  spec : HttpRequestSpec,
  on_done : (Int32, String, String) -> Unit,
) -> Unit {
  match serialize_http_body(spec) {
    Some(payload) =>
      js_http_request(
        spec.host,
        spec.port,
        spec.http_method.to_wire(),
        spec.route,
        payload,
        true,
        spec.timeout_ms,
        on_done,
      )
    None =>
      js_http_request(
        spec.host,
        spec.port,
        spec.http_method.to_wire(),
        spec.route,
        "",
        false,
        spec.timeout_ms,
        on_done,
      )
  }
}

///|
fn poll_health_until_ready(
  port : Int32,
  pid : Int32,
  deadline_ms : Double,
) -> Unit {
  let req = build_health_request(port)
  send_http_spec(req, fn(status, body, _err) {
    if status == 200 {
      match enrich_health_with_pid(body, pid, port) {
        Some(formatted) => {
          println(formatted)
          return
        }
        None => ()
      }
    }
    if js_now_ms() >= deadline_ms {
      js_eprintln(
        error_response_json("Timed out waiting for agent-player daemon").stringify(),
      )
      js_exit(1)
    } else {
      js_set_timeout(health_poll_interval_ms, fn() {
        poll_health_until_ready(port, pid, deadline_ms)
      })
    }
  })
}

///|
fn run_daemon_mode(opts : StartOptions) -> Unit {
  let game_dir = find_game_dir()
  let debug_port = opts.port + 100
  js_start_static_server(
    game_dir,
    fn(p) { mime_type_for_path(p) },
    fn(p) { is_safe_relative_url_path(p) },
    fn(static_port) {
      let target_url = build_target_url(static_port, opts)
      let exe = resolve_chromium_exe()
      if exe.length() > 0 {
        let launch_args = build_cdp_chromium_launch_args(
          opts, debug_port, target_url,
        )
        let _ = js_spawn_detached(exe, FixedArray::from_array(launch_args))
      }
      let state : DaemonState = {
        target_url,
        gpu_renderer: "CDP WebGL2",
        width: opts.width,
        height: opts.height,
        console_errors: [],
        page_errors: [],
      }
      js_start_control_server(
        opts.port,
        fn(http_method, route, raw_body, respond) {
          match route_daemon_request(state, http_method, route, raw_body) {
            Immediate(status~, payload~) =>
              respond(status, payload.stringify(indent=2))
            Shutdown(status~, payload~) => {
              respond(status, payload.stringify(indent=2))
              js_set_timeout(50, fn() { js_exit(0) })
            }
            CaptureScreenshot(out~, command~) => {
              let batch = FixedArray::from_array([command.to_json().stringify()])
              js_cdp_send_batch(debug_port, batch, 0, fn(ok, res_json) {
                if !ok {
                  respond(
                    500,
                    error_response_json(res_json).stringify(indent=2),
                  )
                  return
                }
                match parse_json_opt(res_json) {
                  Some(Object(m)) =>
                    match m.get("data") {
                      Some(String(b64)) => {
                        js_fs_mkdir_parent(out)
                        let bytes = js_fs_write_base64(out, b64)
                        let resp : ScreenshotResponse = {
                          ok: true,
                          path: out,
                          bytes,
                        }
                        respond(200, resp.to_json().stringify(indent=2))
                      }
                      _ =>
                        respond(
                          500,
                          error_response_json("Missing CDP screenshot data").stringify(
                            indent=2,
                          ),
                        )
                    }
                  _ =>
                    respond(
                      500,
                      error_response_json("Invalid CDP screenshot response").stringify(
                        indent=2,
                      ),
                    )
                }
              })
            }
            ExecuteCdp(route~, commands~, hold_ms~) => {
              let encoded : Array[String] = []
              for c in commands {
                encoded.push(c.to_json().stringify())
              }
              js_cdp_send_batch(
                debug_port,
                FixedArray::from_array(encoded),
                hold_ms,
                fn(ok, res_json) {
                  if !ok {
                    respond(
                      500,
                      error_response_json(res_json).stringify(indent=2),
                    )
                  } else {
                    let out_obj : Map[String, Json] = Map([])
                    out_obj.set("ok", Json::boolean(true))
                    out_obj.set("route", Json::string(route))
                    match parse_json_opt(res_json) {
                      Some(j) => out_obj.set("result", j)
                      None => out_obj.set("result", Json::string(res_json))
                    }
                    respond(200, Json::object(out_obj).stringify(indent=2))
                  }
                },
              )
            }
          }
        },
        fn() {
          let banner : Map[String, Json] = Map([])
          banner.set("ok", Json::boolean(true))
          banner.set("daemon", Json::boolean(true))
          banner.set("port", Json::number(opts.port.to_double()))
          banner.set("url", Json::string(target_url))
          println(Json::object(banner).stringify())
        },
      )
    },
  )
}

///|
/// Dispatch a parsed CLI argv array.
pub fn dispatch_cli(argv : Array[String]) -> Unit {
  match parse_cli(argv) {
    Err(err) => {
      js_eprintln(format_cli_error(err))
      js_exit(2)
    }
    Ok(Help) => println(usage_text())
    Ok(Start(opts)) => {
      let child_args = build_daemon_child_args(js_script_path(), opts)
      let fixed_args = FixedArray::from_array(child_args)
      let pid = js_spawn_detached("", fixed_args)
      let deadline = js_now_ms() + health_poll_timeout_ms.to_double()
      poll_health_until_ready(opts.port, pid, deadline)
    }
    Ok(Daemon(opts)) => run_daemon_mode(opts)
    Ok(cmd) =>
      match build_http_request(cmd) {
        None => ()
        Some(spec) =>
          send_http_spec(spec, fn(status, body, err) {
            if err.length() > 0 {
              js_eprintln(error_response_json(err).stringify())
              js_exit(1)
            } else {
              println(format_response_body(body))
              if is_response_error(status, body) {
                js_exit(1)
              }
            }
          })
      }
  }
}

///|
fn main {
  let raw = js_argv()
  let args : Array[String] = []
  for i = 0; i < raw.length(); i = i + 1 {
    args.push(raw[i])
  }
  dispatch_cli(args)
}
