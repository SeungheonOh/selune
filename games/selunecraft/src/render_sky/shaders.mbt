///|
/// Pure-MoonBit WebGL2 GLSL ES 3.00 shader registry & syntax/version validator
/// for the 9-pass SelûneCraft renderer (ported from `web/webgl.js`).

///|
pub const GLSL_VERSION_HEADER : String = "#version 300 es"

///|
pub const PASS_MODE_SOLID : Double = 0.0

///|
pub const PASS_MODE_WATER : Double = 1.0

///|
pub const PASS_MODE_GLASS : Double = 2.0

///|
pub const PASS_MODE_VIEWMODEL : Double = 3.0

///|
pub const PASS_MODE_CUTOUT : Double = 4.0

///|
pub const PASS_MODE_CRACK_OVERLAY : Double = 5.0

///|
/// Typed identifier for every WebGL2 shader pass in the 9-pass renderer.
#derive(Debug, Eq)
pub(all) enum ShaderId {
  Sky
  Terrain
  Cutout
  EntitiesMob
  EntitiesItem
  CrackOverlay
  Wireframe
  Particles
  Glass
  Water
  Viewmodel
}

///|
/// Shader compilation stage.
#derive(Debug, Eq)
pub(all) enum ShaderStage {
  Vertex
  Fragment
}

///|
/// Full shader program descriptor with GLSL ES 3.00 sources and uniform contract.
#derive(Debug, Eq)
pub(all) struct ShaderProgramSpec {
  id : ShaderId
  name : String
  pass_index : Int32
  pass_mode : Double
  vertex_source : String
  fragment_source : String
  required_uniforms : Array[String]
}

///|
/// Result of validating one shader source, one program, or the full registry.
#derive(Debug, Eq)
pub(all) struct ShaderCheckResult {
  ok : Bool
  errors : Array[String]
}

///|
const SKY_VS : String =
  #|#version 300 es
  #|precision highp float;
  #|const vec2 POS[3] = vec2[3](vec2(-1.0, -1.0), vec2(3.0, -1.0), vec2(-1.0, 3.0));
  #|out vec2 v_ndc;
  #|void main() {
  #|  v_ndc = POS[gl_VertexID];
  #|  gl_Position = vec4(v_ndc, 0.9999, 1.0);
  #|}
  #|

///|
const SKY_FS : String =
  #|#version 300 es
  #|precision highp float;
  #|in vec2 v_ndc;
  #|uniform mat4 u_invViewProj;
  #|uniform vec3 u_sunDir;
  #|uniform float u_dayFactor;
  #|uniform float u_lunarPhase;      // 0..7 Selûne lunar phase
  #|uniform float u_nightBrightness; // 0.15 (New Moon) .. 0.45 (Full Selûne)
  #|uniform float u_timeSec;
  #|uniform float u_inWater;
  #|out vec4 fragColor;
  #|
  #|float hash21(vec2 p) {
  #|  p = fract(p * vec2(123.34, 456.21));
  #|  p += dot(p, p + 45.32);
  #|  return fract(p.x * p.y);
  #|}
  #|
  #|vec3 hash33(vec3 p) {
  #|  p = fract(p * vec3(0.1031, 0.1030, 0.0973));
  #|  p += dot(p, p.yxz + 33.33);
  #|  return fract((p.xxy + p.yxx) * p.zyx);
  #|}
  #|
  #|float valueNoise2D(vec2 p) {
  #|  vec2 i = floor(p);
  #|  vec2 f = fract(p);
  #|  vec2 u = f * f * (3.0 - 2.0 * f);
  #|  return mix(
  #|    mix(hash21(i), hash21(i + vec2(1.0, 0.0)), u.x),
  #|    mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), u.x),
  #|    u.y
  #|  );
  #|}
  #|
  #|float cloudFbm(vec2 p) {
  #|  float v = 0.0;
  #|  float amp = 0.55;
  #|  for (int i = 0; i < 3; i++) {
  #|    v += amp * valueNoise2D(p);
  #|    p = p * 2.07 + vec2(17.1, 31.7);
  #|    amp *= 0.48;
  #|  }
  #|  return v;
  #|}
  #|
  #|// Compute illuminated fraction of a sphere disc for Selûne lunar phase 0..7
  #|float lunarPhaseMask(vec2 uv, float phaseIdx) {
  #|  float r = length(uv);
  #|  float disc = smoothstep(1.0, 0.94, r);
  #|  if (disc <= 0.001) return 0.0;
  #|  float z = sqrt(max(0.0, 1.0 - dot(uv, uv)));
  #|  vec3 n = vec3(uv.x, uv.y, z);
  #|  // phase 0 = New Moon (back-lit), 4 = Full Selûne (front-lit)
  #|  float theta = (phaseIdx / 8.0) * 6.2831853;
  #|  vec3 lightDir = normalize(vec3(sin(theta), 0.12, -cos(theta)));
  #|  float lit = smoothstep(-0.08, 0.22, dot(n, lightDir));
  #|  // Subtle lunar maria craters & earthshine rim on New Moon
  #|  float maria = 0.88 + 0.12 * valueNoise2D(uv * 3.8 + vec2(4.2, 1.7));
  #|  float rim = pow(1.0 - z, 3.0) * 0.22;
  #|  return disc * (lit * maria + (1.0 - lit) * (0.06 + rim));
  #|}
  #|
  #|void main() {
  #|  vec4 pNear = u_invViewProj * vec4(v_ndc, -1.0, 1.0);
  #|  vec4 pFar  = u_invViewProj * vec4(v_ndc,  1.0, 1.0);
  #|  vec3 dir = normalize(pFar.xyz / pFar.w - pNear.xyz / pNear.w);
  #|
  #|  float h = clamp(dir.y * 0.5 + 0.5, 0.0, 1.0);
  #|  float horizon = pow(1.0 - abs(dir.y), 4.0);
  #|
  #|  vec3 dayZenith  = vec3(0.14, 0.36, 0.72);
  #|  vec3 dayMid     = vec3(0.39, 0.66, 0.92);
  #|  vec3 dayHorizon = vec3(0.74, 0.87, 0.98);
  #|  vec3 daySky = mix(dayHorizon, mix(dayMid, dayZenith, smoothstep(0.5, 0.95, h)), smoothstep(0.45, 0.72, h));
  #|
  #|  // Night sky luminance subtly lifted by Full Selûne night_brightness
  #|  float moonLift = 0.72 + u_nightBrightness * 0.95;
  #|  vec3 nightZenith  = vec3(0.025, 0.041, 0.082) * moonLift;
  #|  vec3 nightMid     = vec3(0.049, 0.080, 0.154) * moonLift;
  #|  vec3 nightHorizon = vec3(0.076, 0.132, 0.238) * moonLift;
  #|  vec3 nightSky = mix(nightHorizon, mix(nightMid, nightZenith, smoothstep(0.5, 0.95, h)), smoothstep(0.42, 0.75, h));
  #|
  #|  float twilight = clamp(1.0 - abs(u_dayFactor - 0.5) * 2.2, 0.0, 1.0);
  #|  vec3 sky = mix(nightSky, daySky, u_dayFactor);
  #|  sky += twilight * horizon * vec3(0.62, 0.29, 0.36) * 0.78;
  #|
  #|  // Sun disc + golden halo
  #|  vec3 sunN = normalize(u_sunDir);
  #|  float sunDot = dot(dir, sunN);
  #|  float sunVis = smoothstep(0.18, 0.62, u_dayFactor);
  #|  float sunDisc = smoothstep(0.9965, 0.9985, sunDot);
  #|  float sunGlow = pow(max(sunDot, 0.0), 26.0) * 0.48;
  #|  sky += sunVis * (vec3(1.0, 0.96, 0.84) * sunDisc + vec3(1.0, 0.82, 0.52) * sunGlow);
  #|
  #|  // Selûne 8-Phase Moon + Moonglow Halo + Circle of Seven Silver Stars
  #|  vec3 moonDir = normalize(-u_sunDir);
  #|  float nightVis = 1.0 - smoothstep(0.18, 0.70, u_dayFactor);
  #|  if (nightVis > 0.01 && dir.y > -0.15) {
  #|    vec3 refUp = abs(moonDir.y) < 0.95 ? vec3(0.0, 1.0, 0.0) : vec3(1.0, 0.0, 0.0);
  #|    vec3 mRight = normalize(cross(refUp, moonDir));
  #|    vec3 mUp = normalize(cross(moonDir, mRight));
  #|
  #|    float mx = dot(dir, mRight);
  #|    float my = dot(dir, mUp);
  #|    float md = dot(dir, moonDir);
  #|
  #|    if (md > 0.0) {
  #|      vec2 moonUv = vec2(mx, my) / 0.068;
  #|      float rMain = length(vec2(mx, my));
  #|      float moonBody = lunarPhaseMask(moonUv, u_lunarPhase);
  #|      float haloStrength = mix(0.16, 0.48, (u_nightBrightness - 0.15) / 0.30);
  #|      float halo = exp(-rMain * 10.0) * haloStrength;
  #|      sky += nightVis * (vec3(0.90, 0.94, 0.99) * moonBody * 1.24 + vec3(0.22, 0.91, 0.776) * halo);
  #|
  #|      // Circle of Seven Silver Stars orbiting Selûne
  #|      float orbitR = 0.145;
  #|      for (int i = 0; i < 7; i++) {
  #|        float ang = float(i) * (6.2831853 / 7.0) + u_timeSec * 0.02;
  #|        vec2 sp = vec2(cos(ang), sin(ang)) * orbitR;
  #|        vec2 dv = vec2(mx, my) - sp;
  #|        float core = exp(-length(dv) * 145.0);
  #|        float flareH = exp(-abs(dv.y) * 260.0) * exp(-abs(dv.x) * 34.0);
  #|        float flareV = exp(-abs(dv.x) * 260.0) * exp(-abs(dv.y) * 34.0);
  #|        float star = clamp(core + (flareH + flareV) * 0.52, 0.0, 1.2);
  #|        vec3 starCol = (i % 2 == 0) ? vec3(0.863, 0.906, 0.961) : vec3(0.22, 0.74, 0.97);
  #|        sky += nightVis * star * starCol;
  #|      }
  #|    }
  #|
  #|    // Crisp round gamma-correct starfield scaled by night_brightness (dimmer moon = sharper sky stars)
  #|    if (dir.y > 0.01) {
  #|      float horizonFade = smoothstep(0.02, 0.28, dir.y);
  #|      float starScale = mix(1.25, 0.78, clamp((u_nightBrightness - 0.15) / 0.30, 0.0, 1.0));
  #|      vec3 sp = dir * 130.0;
  #|      vec3 cell = floor(sp);
  #|      vec3 frac = fract(sp) - 0.5;
  #|      vec3 rnd3 = hash33(cell);
  #|      if (rnd3.x > 0.88) {
  #|        vec3 starOffset = (rnd3 - 0.5) * 0.58;
  #|        float dist = length(frac - starOffset);
  #|        float mag = pow(clamp((rnd3.x - 0.88) / 0.12, 0.0, 1.0), 1.8);
  #|        float radius = mix(0.075, 0.165, mag);
  #|        float disc = pow(smoothstep(radius, 0.0, dist), 2.2);
  #|        float twinkle = 0.76 + 0.24 * sin(u_timeSec * (1.4 + rnd3.y * 3.2) + rnd3.z * 62.8);
  #|        vec3 tint = mix(vec3(0.88, 0.93, 1.0), vec3(0.68, 0.82, 1.0), rnd3.y);
  #|        sky += nightVis * starScale * horizonFade * disc * twinkle * tint * mix(0.45, 1.15, mag);
  #|      }
  #|    }
  #|  }
  #|
  #|  // Drifting 2D clouds
  #|  if (dir.y > 0.03) {
  #|    vec2 cloudUv = (dir.xz / (dir.y + 0.16)) * 1.9 + vec2(u_timeSec * 0.016, u_timeSec * 0.007);
  #|    float c = cloudFbm(cloudUv);
  #|    float cloudMask = smoothstep(0.56, 0.82, c) * smoothstep(0.03, 0.26, dir.y);
  #|    vec3 dayCloud = mix(vec3(0.96, 0.97, 1.0), vec3(1.0, 0.84, 0.72), twilight * 0.75);
  #|    vec3 nightCloud = vec3(0.14, 0.20, 0.34) * moonLift;
  #|    vec3 cloudCol = mix(nightCloud, dayCloud, u_dayFactor);
  #|    sky = mix(sky, cloudCol, cloudMask * mix(0.32, 0.58, u_dayFactor));
  #|  }
  #|
  #|  if (u_inWater > 0.5) {
  #|    sky = mix(sky, vec3(0.04, 0.24, 0.36), 0.74);
  #|  }
  #|
  #|  fragColor = vec4(sky, 1.0);
  #|}
  #|

///|
const CHUNK_VS : String =
  #|#version 300 es
  #|precision highp float;
  #|layout(location = 0) in vec3 a_pos;
  #|layout(location = 1) in vec2 a_uv;
  #|layout(location = 2) in float a_tile;
  #|layout(location = 3) in float a_shade;
  #|layout(location = 4) in float a_ao;
  #|layout(location = 5) in float a_emissive;
  #|layout(location = 6) in float a_blockLight;
  #|layout(location = 7) in float a_skyLight;
  #|
  #|uniform mat4 u_viewProj;
  #|uniform vec3 u_camPos;
  #|
  #|out vec2 v_uv;
  #|out float v_tile;
  #|out float v_shade;
  #|out float v_ao;
  #|out float v_emissive;
  #|out float v_blockLight;
  #|out float v_skyLight;
  #|out float v_dist;
  #|out vec3 v_worldPos;
  #|
  #|void main() {
  #|  v_uv = a_uv;
  #|  v_tile = a_tile;
  #|  v_shade = a_shade;
  #|  v_ao = a_ao;
  #|  v_emissive = a_emissive;
  #|  v_blockLight = a_blockLight;
  #|  v_skyLight = a_skyLight;
  #|  v_worldPos = a_pos;
  #|  v_dist = length(a_pos - u_camPos);
  #|  gl_Position = u_viewProj * vec4(a_pos, 1.0);
  #|}
  #|

///|
const CHUNK_FS : String =
  #|#version 300 es
  #|precision highp float;
  #|in vec2 v_uv;
  #|in float v_tile;
  #|in float v_shade;
  #|in float v_ao;
  #|in float v_emissive;
  #|in float v_blockLight;
  #|in float v_skyLight;
  #|in float v_dist;
  #|in vec3 v_worldPos;
  #|
  #|uniform sampler2D u_atlas;
  #|uniform vec3 u_camPos;
  #|uniform float u_dayFactor;
  #|uniform float u_daylight;       // max(night_brightness, smooth day curve)
  #|uniform vec3 u_sunDir;
  #|uniform vec3 u_fogColor;
  #|uniform vec2 u_fogRange;        // (fogStart, fogEnd) scaled by render distance
  #|uniform float u_inWater;
  #|uniform float u_timeSec;
  #|uniform float u_passMode;       // 0 = solid, 1 = water, 2 = glass, 3 = viewmodel, 4 = cutout, 5 = crack decal
  #|uniform vec4 u_atlasParams;     // (cellSpan, padSpan, tileSpan, tilesPerRow)
  #|
  #|out vec4 fragColor;
  #|
  #|void main() {
  #|  float tileIdx = floor(v_tile + 0.5);
  #|  float cols = u_atlasParams.w;
  #|  float tx = mod(tileIdx, cols);
  #|  float ty = floor(tileIdx / cols);
  #|
  #|  vec2 localUv = clamp(v_uv, 0.002, 0.998);
  #|  vec2 gradDx = dFdx(v_uv) * u_atlasParams.z;
  #|  vec2 gradDy = dFdy(v_uv) * u_atlasParams.z;
  #|
  #|  if (u_passMode > 0.5 && u_passMode < 1.5) {
  #|    localUv.x = fract(localUv.x + u_timeSec * 0.055);
  #|    localUv = clamp(localUv, 0.004, 0.996);
  #|  }
  #|
  #|  vec2 cellOrigin = vec2(tx, ty) * u_atlasParams.x + vec2(u_atlasParams.y);
  #|  vec2 atlasUv = cellOrigin + localUv * u_atlasParams.z;
  #|  vec4 tex = textureGrad(u_atlas, atlasUv, gradDx, gradDy);
  #|
  #|  // Crack decal pass (u_passMode == 5): straight blended dark fracture overlay
  #|  if (u_passMode > 4.5) {
  #|    if (tex.a < 0.05) discard;
  #|    fragColor = vec4(tex.rgb, tex.a * 0.88);
  #|    return;
  #|  }
  #|
  #|  // Cutout pass (u_passMode == 4) or legacy v1 leaf tile 8 in solid pass
  #|  if ((u_passMode > 3.5 && u_passMode < 4.5) || (tileIdx > 7.5 && tileIdx < 8.5)) {
  #|    if (tex.a < 0.42) discard;
  #|  }
  #|
  #|  vec3 dpx = dFdx(v_worldPos);
  #|  vec3 dpy = dFdy(v_worldPos);
  #|  vec3 nrm = normalize(cross(dpx, dpy) + vec3(0.0, 1e-6, 0.0));
  #|  if (!gl_FrontFacing) {
  #|    nrm = -nrm;
  #|  }
  #|
  #|  float twilight = clamp(1.0 - abs(u_dayFactor - 0.5) * 2.2, 0.0, 1.0);
  #|  vec3 sunDirN = normalize(u_sunDir);
  #|  vec3 moonDirN = -sunDirN;
  #|  float sunNdotL = max(dot(nrm, sunDirN), 0.0);
  #|  float moonNdotL = max(dot(nrm, moonDirN), 0.0);
  #|
  #|  // Design §5 lighting: max(block_light / 15, (sky_light / 15) * daylight)
  #|  float bLight = clamp(v_blockLight / 15.0, 0.0, 1.0);
  #|  float sLight = clamp(v_skyLight / 15.0, 0.0, 1.0);
  #|  float skyTerm = sLight * u_daylight;
  #|  float lightFloor = max(bLight, skyTerm);
  #|  float shade = v_shade * v_ao;
  #|
  #|  vec3 dayTint = mix(vec3(0.96, 0.98, 1.0), vec3(0.96, 0.78, 0.74), twilight * 0.55);
  #|  vec3 nightTint = vec3(0.56, 0.72, 0.96);
  #|  vec3 skyColor = mix(nightTint, dayTint, u_dayFactor);
  #|  vec3 blockColor = vec3(0.74, 0.93, 1.0); // Silverfire / warm torch glow tint
  #|
  #|  float blockShare = bLight / max(0.001, bLight + skyTerm);
  #|  vec3 combinedTint = mix(skyColor, blockColor, blockShare * 0.72);
  #|
  #|  vec3 dirBoost = (
  #|    vec3(0.28, 0.26, 0.21) * sunNdotL * u_dayFactor +
  #|    vec3(0.12, 0.18, 0.28) * moonNdotL * (1.0 - u_dayFactor)
  #|  ) * sLight;
  #|
  #|  // Keep deep unlit caves dark yet legible (minimum 0.055 floor)
  #|  float baseIllum = max(0.055, lightFloor);
  #|  vec3 litColor = tex.rgb * (combinedTint * baseIllum * shade + dirBoost * mix(0.65, 1.0, v_ao));
  #|
  #|  if (v_emissive > 0.25) {
  #|    float pulse = 0.94 + 0.08 * sin(u_timeSec * 2.4);
  #|    vec3 glowBoost = tex.rgb * (1.28 * pulse) * mix(0.88, 1.0, v_ao);
  #|    litColor = mix(litColor, glowBoost, clamp(v_emissive, 0.0, 0.92));
  #|  }
  #|
  #|  // Translucent glass Fresnel reflection
  #|  if (u_passMode > 1.5 && u_passMode < 2.5) {
  #|    vec3 viewDir = normalize(v_worldPos - u_camPos);
  #|    float fresnel = pow(1.0 - abs(dot(nrm, viewDir)), 2.4);
  #|    vec3 glassTint = mix(vec3(0.38, 0.72, 0.96), vec3(0.86, 0.94, 1.0), u_dayFactor);
  #|    litColor += glassTint * fresnel * 0.28;
  #|  }
  #|
  #|  // Skip world fog on held-block viewmodel pass (u_passMode == 3)
  #|  if (u_passMode < 2.5 || (u_passMode > 3.5 && u_passMode < 4.5)) {
  #|    float fogStart = u_inWater > 0.5 ? 6.0 : u_fogRange.x;
  #|    float fogEnd   = u_inWater > 0.5 ? 28.0 : u_fogRange.y;
  #|    float fogAmt   = smoothstep(fogStart, fogEnd, v_dist);
  #|
  #|    // 8-block world-edge fog fade (SC2-004)
  #|    float edgeDist = min(
  #|      min(v_worldPos.x - 1.0, 111.0 - v_worldPos.x),
  #|      min(v_worldPos.z - 1.0, 111.0 - v_worldPos.z)
  #|    );
  #|    float edgeFog = (1.0 - smoothstep(0.0, 8.0, edgeDist)) * 0.92;
  #|    fogAmt = clamp(max(fogAmt, edgeFog), 0.0, 1.0);
  #|
  #|    vec3 fogCol = u_inWater > 0.5 ? vec3(0.04, 0.24, 0.36) : u_fogColor;
  #|    litColor = mix(litColor, fogCol, fogAmt);
  #|  }
  #|
  #|  float alpha = tex.a;
  #|  if (u_passMode > 0.5 && u_passMode < 1.5) {
  #|    alpha = min(tex.a, 0.76);
  #|  } else if (u_passMode > 1.5 && u_passMode < 2.5) {
  #|    alpha = clamp(tex.a, 0.22, 0.94);
  #|  }
  #|  fragColor = vec4(litColor, alpha);
  #|}
  #|

///|
const MOB_INST_VS : String =
  #|#version 300 es
  #|precision highp float;
  #|layout(location = 0) in vec3 a_pos;
  #|layout(location = 1) in vec3 a_normal;
  #|// Per-instance attributes (divisor = 1)
  #|layout(location = 2) in vec3 i_pos;
  #|layout(location = 3) in vec3 i_scale;
  #|layout(location = 4) in float i_yaw;
  #|layout(location = 5) in vec4 i_color; // rgb + hurt/burn flag
  #|
  #|uniform mat4 u_viewProj;
  #|uniform vec3 u_camPos;
  #|
  #|out vec3 v_color;
  #|out float v_shade;
  #|out float v_dist;
  #|out vec3 v_worldPos;
  #|
  #|void main() {
  #|  float cy = cos(i_yaw);
  #|  float sy = sin(i_yaw);
  #|  vec3 scaled = a_pos * i_scale;
  #|  vec3 rotated = vec3(
  #|    scaled.x * cy + scaled.z * sy,
  #|    scaled.y,
  #|    -scaled.x * sy + scaled.z * cy
  #|  );
  #|  vec3 rn = vec3(
  #|    a_normal.x * cy + a_normal.z * sy,
  #|    a_normal.y,
  #|    -a_normal.x * sy + a_normal.z * cy
  #|  );
  #|  vec3 wp = rotated + i_pos;
  #|  v_worldPos = wp;
  #|  v_dist = length(wp - u_camPos);
  #|  v_shade = 0.62 + 0.32 * max(rn.y, 0.0) + 0.14 * abs(rn.x);
  #|  v_color = i_color.rgb;
  #|  gl_Position = u_viewProj * vec4(wp, 1.0);
  #|}
  #|

///|
const MOB_INST_FS : String =
  #|#version 300 es
  #|precision highp float;
  #|in vec3 v_color;
  #|in float v_shade;
  #|in float v_dist;
  #|in vec3 v_worldPos;
  #|
  #|uniform float u_daylight;
  #|uniform vec3 u_fogColor;
  #|uniform vec2 u_fogRange;
  #|uniform float u_inWater;
  #|
  #|out vec4 fragColor;
  #|
  #|void main() {
  #|  vec3 col = v_color * v_shade * max(0.32, u_daylight);
  #|  float fogStart = u_inWater > 0.5 ? 6.0 : u_fogRange.x;
  #|  float fogEnd   = u_inWater > 0.5 ? 28.0 : u_fogRange.y;
  #|  float fogAmt = smoothstep(fogStart, fogEnd, v_dist);
  #|  float edgeDist = min(
  #|    min(v_worldPos.x - 1.0, 111.0 - v_worldPos.x),
  #|    min(v_worldPos.z - 1.0, 111.0 - v_worldPos.z)
  #|  );
  #|  fogAmt = clamp(max(fogAmt, (1.0 - smoothstep(0.0, 8.0, edgeDist)) * 0.92), 0.0, 1.0);
  #|  vec3 fogCol = u_inWater > 0.5 ? vec3(0.04, 0.24, 0.36) : u_fogColor;
  #|  fragColor = vec4(mix(col, fogCol, fogAmt), 1.0);
  #|}
  #|

///|
const ITEM_INST_VS : String =
  #|#version 300 es
  #|precision highp float;
  #|layout(location = 0) in vec3 a_pos;
  #|layout(location = 1) in vec2 a_uv;
  #|layout(location = 2) in float a_shade;
  #|// Per-instance attributes (divisor = 1)
  #|layout(location = 3) in vec3 i_pos;
  #|layout(location = 4) in float i_scale;
  #|layout(location = 5) in float i_yaw;
  #|layout(location = 6) in float i_tile;
  #|
  #|uniform mat4 u_viewProj;
  #|uniform vec3 u_camPos;
  #|
  #|out vec2 v_uv;
  #|out float v_tile;
  #|out float v_shade;
  #|out float v_dist;
  #|
  #|void main() {
  #|  float cy = cos(i_yaw);
  #|  float sy = sin(i_yaw);
  #|  vec3 p = a_pos * i_scale;
  #|  vec3 rp = vec3(p.x * cy + p.z * sy, p.y, -p.x * sy + p.z * cy) + i_pos;
  #|  v_uv = a_uv;
  #|  v_tile = i_tile;
  #|  v_shade = a_shade;
  #|  v_dist = length(rp - u_camPos);
  #|  gl_Position = u_viewProj * vec4(rp, 1.0);
  #|}
  #|

///|
const ITEM_INST_FS : String =
  #|#version 300 es
  #|precision highp float;
  #|in vec2 v_uv;
  #|in float v_tile;
  #|in float v_shade;
  #|in float v_dist;
  #|
  #|uniform sampler2D u_atlas;
  #|uniform vec4 u_atlasParams;
  #|uniform float u_daylight;
  #|uniform vec3 u_fogColor;
  #|uniform vec2 u_fogRange;
  #|uniform float u_inWater;
  #|
  #|out vec4 fragColor;
  #|
  #|void main() {
  #|  float tileIdx = floor(v_tile + 0.5);
  #|  float cols = u_atlasParams.w;
  #|  float tx = mod(tileIdx, cols);
  #|  float ty = floor(tileIdx / cols);
  #|  vec2 cellOrigin = vec2(tx, ty) * u_atlasParams.x + vec2(u_atlasParams.y);
  #|  vec2 atlasUv = cellOrigin + clamp(v_uv, 0.01, 0.99) * u_atlasParams.z;
  #|  vec4 tex = texture(u_atlas, atlasUv);
  #|  if (tex.a < 0.25) discard;
  #|
  #|  vec3 col = tex.rgb * v_shade * max(0.38, u_daylight);
  #|  float fogStart = u_inWater > 0.5 ? 6.0 : u_fogRange.x;
  #|  float fogEnd   = u_inWater > 0.5 ? 28.0 : u_fogRange.y;
  #|  float fogAmt = smoothstep(fogStart, fogEnd, v_dist);
  #|  vec3 fogCol = u_inWater > 0.5 ? vec3(0.04, 0.24, 0.36) : u_fogColor;
  #|  fragColor = vec4(mix(col, fogCol, fogAmt), 1.0);
  #|}
  #|

///|
const SOLID_COLOR_VS : String =
  #|#version 300 es
  #|precision highp float;
  #|layout(location = 0) in vec3 a_pos;
  #|uniform mat4 u_mvp;
  #|void main() {
  #|  gl_Position = u_mvp * vec4(a_pos, 1.0);
  #|}
  #|

///|
const SOLID_COLOR_FS : String =
  #|#version 300 es
  #|precision highp float;
  #|uniform vec4 u_color;
  #|out vec4 fragColor;
  #|void main() {
  #|  fragColor = u_color;
  #|}
  #|

///|
const PARTICLE_VS : String =
  #|#version 300 es
  #|precision highp float;
  #|layout(location = 0) in vec3 a_pos;
  #|layout(location = 1) in vec3 a_normal;
  #|uniform mat4 u_viewProj;
  #|uniform vec3 u_offset;
  #|uniform float u_scale;
  #|uniform vec3 u_rot;
  #|out float v_shade;
  #|void main() {
  #|  float cx = cos(u_rot.x), sx = sin(u_rot.x);
  #|  float cy = cos(u_rot.y), sy = sin(u_rot.y);
  #|  vec3 p = a_pos * u_scale;
  #|  vec3 p1 = vec3(p.x, p.y * cx - p.z * sx, p.y * sx + p.z * cx);
  #|  vec3 p2 = vec3(p1.x * cy + p1.z * sy, p1.y, -p1.x * sy + p1.z * cy);
  #|  v_shade = 0.65 + 0.35 * max(a_normal.y, 0.0) + 0.15 * abs(a_normal.x);
  #|  gl_Position = u_viewProj * vec4(p2 + u_offset, 1.0);
  #|}
  #|

///|
const PARTICLE_FS : String =
  #|#version 300 es
  #|precision highp float;
  #|in float v_shade;
  #|uniform vec4 u_color;
  #|out vec4 fragColor;
  #|void main() {
  #|  fragColor = vec4(u_color.rgb * v_shade, u_color.a);
  #|}
  #|

///|
pub fn sky_vertex_shader() -> String {
  SKY_VS
}

///|
pub fn sky_fragment_shader() -> String {
  SKY_FS
}

///|
pub fn terrain_vertex_shader() -> String {
  CHUNK_VS
}

///|
pub fn terrain_fragment_shader() -> String {
  CHUNK_FS
}

///|
pub fn cutout_vertex_shader() -> String {
  CHUNK_VS
}

///|
pub fn cutout_fragment_shader() -> String {
  CHUNK_FS
}

///|
pub fn water_vertex_shader() -> String {
  CHUNK_VS
}

///|
pub fn water_fragment_shader() -> String {
  CHUNK_FS
}

///|
pub fn glass_vertex_shader() -> String {
  CHUNK_VS
}

///|
pub fn glass_fragment_shader() -> String {
  CHUNK_FS
}

///|
pub fn crack_overlay_vertex_shader() -> String {
  CHUNK_VS
}

///|
pub fn crack_overlay_fragment_shader() -> String {
  CHUNK_FS
}

///|
pub fn viewmodel_vertex_shader() -> String {
  CHUNK_VS
}

///|
pub fn viewmodel_fragment_shader() -> String {
  CHUNK_FS
}

///|
pub fn entities_mob_vertex_shader() -> String {
  MOB_INST_VS
}

///|
pub fn entities_mob_fragment_shader() -> String {
  MOB_INST_FS
}

///|
pub fn entities_item_vertex_shader() -> String {
  ITEM_INST_VS
}

///|
pub fn entities_item_fragment_shader() -> String {
  ITEM_INST_FS
}

///|
pub fn wireframe_vertex_shader() -> String {
  SOLID_COLOR_VS
}

///|
pub fn wireframe_fragment_shader() -> String {
  SOLID_COLOR_FS
}

///|
pub fn particle_vertex_shader() -> String {
  PARTICLE_VS
}

///|
pub fn particle_fragment_shader() -> String {
  PARTICLE_FS
}

///|
fn chunk_uniforms() -> Array[String] {
  [
    "u_viewProj", "u_camPos", "u_atlas", "u_dayFactor", "u_daylight", "u_sunDir",
    "u_fogColor", "u_fogRange", "u_inWater", "u_timeSec", "u_passMode", "u_atlasParams",
  ]
}

///|
/// Returns the typed WebGL2 shader program specification for `id`.
pub fn shader_program(id : ShaderId) -> ShaderProgramSpec {
  match id {
    Sky =>
      {
        id: Sky,
        name: "sky",
        pass_index: 1,
        pass_mode: 0.0,
        vertex_source: SKY_VS,
        fragment_source: SKY_FS,
        required_uniforms: [
          "u_invViewProj", "u_sunDir", "u_dayFactor", "u_lunarPhase", "u_nightBrightness",
          "u_timeSec", "u_inWater",
        ],
      }
    Terrain =>
      {
        id: Terrain,
        name: "terrain",
        pass_index: 2,
        pass_mode: PASS_MODE_SOLID,
        vertex_source: CHUNK_VS,
        fragment_source: CHUNK_FS,
        required_uniforms: chunk_uniforms(),
      }
    Cutout =>
      {
        id: Cutout,
        name: "cutout",
        pass_index: 3,
        pass_mode: PASS_MODE_CUTOUT,
        vertex_source: CHUNK_VS,
        fragment_source: CHUNK_FS,
        required_uniforms: chunk_uniforms(),
      }
    EntitiesMob =>
      {
        id: EntitiesMob,
        name: "entities_mob",
        pass_index: 4,
        pass_mode: 0.0,
        vertex_source: MOB_INST_VS,
        fragment_source: MOB_INST_FS,
        required_uniforms: [
          "u_viewProj", "u_camPos", "u_daylight", "u_fogColor", "u_fogRange", "u_inWater",
        ],
      }
    EntitiesItem =>
      {
        id: EntitiesItem,
        name: "entities_item",
        pass_index: 5,
        pass_mode: 0.0,
        vertex_source: ITEM_INST_VS,
        fragment_source: ITEM_INST_FS,
        required_uniforms: [
          "u_viewProj", "u_camPos", "u_atlas", "u_atlasParams", "u_daylight", "u_fogColor",
          "u_fogRange", "u_inWater",
        ],
      }
    CrackOverlay =>
      {
        id: CrackOverlay,
        name: "crack_overlay",
        pass_index: 6,
        pass_mode: PASS_MODE_CRACK_OVERLAY,
        vertex_source: CHUNK_VS,
        fragment_source: CHUNK_FS,
        required_uniforms: chunk_uniforms(),
      }
    Wireframe =>
      {
        id: Wireframe,
        name: "wireframe",
        pass_index: 6,
        pass_mode: 0.0,
        vertex_source: SOLID_COLOR_VS,
        fragment_source: SOLID_COLOR_FS,
        required_uniforms: ["u_mvp", "u_color"],
      }
    Particles =>
      {
        id: Particles,
        name: "particles",
        pass_index: 6,
        pass_mode: 0.0,
        vertex_source: PARTICLE_VS,
        fragment_source: PARTICLE_FS,
        required_uniforms: [
          "u_viewProj", "u_offset", "u_scale", "u_rot", "u_color",
        ],
      }
    Glass =>
      {
        id: Glass,
        name: "glass",
        pass_index: 7,
        pass_mode: PASS_MODE_GLASS,
        vertex_source: CHUNK_VS,
        fragment_source: CHUNK_FS,
        required_uniforms: chunk_uniforms(),
      }
    Water =>
      {
        id: Water,
        name: "water",
        pass_index: 8,
        pass_mode: PASS_MODE_WATER,
        vertex_source: CHUNK_VS,
        fragment_source: CHUNK_FS,
        required_uniforms: chunk_uniforms(),
      }
    Viewmodel =>
      {
        id: Viewmodel,
        name: "viewmodel",
        pass_index: 8,
        pass_mode: PASS_MODE_VIEWMODEL,
        vertex_source: CHUNK_VS,
        fragment_source: CHUNK_FS,
        required_uniforms: chunk_uniforms(),
      }
  }
}

///|
/// All 11 logical pass shader specs ordered across WebGL2 Passes 1..8.
pub fn all_shader_programs() -> Array[ShaderProgramSpec] {
  [
    shader_program(Sky),
    shader_program(Terrain),
    shader_program(Cutout),
    shader_program(EntitiesMob),
    shader_program(EntitiesItem),
    shader_program(CrackOverlay),
    shader_program(Wireframe),
    shader_program(Particles),
    shader_program(Glass),
    shader_program(Water),
    shader_program(Viewmodel),
  ]
}

///|
/// The 6 distinct GPU shader programs linked once at WebGL2 context init.
pub fn unique_shader_programs() -> Array[ShaderProgramSpec] {
  [
    shader_program(Sky),
    shader_program(Terrain),
    shader_program(EntitiesMob),
    shader_program(EntitiesItem),
    shader_program(Wireframe),
    shader_program(Particles),
  ]
}

///|
fn strip_glsl_comments(source : String) -> (String, Bool) {
  let chars = source.to_array()
  let n = chars.length()
  let buf = StringBuilder(capacity=n)
  let mut i = 0
  let mut ok = true
  while i < n {
    let c = chars[i]
    if c == '/' && i + 1 < n && chars[i + 1] == '/' {
      i = i + 2
      while i < n && chars[i] != '\n' {
        i = i + 1
      }
    } else if c == '/' && i + 1 < n && chars[i + 1] == '*' {
      i = i + 2
      let mut closed = false
      while i < n {
        if chars[i] == '\n' {
          buf.write_char('\n')
          i = i + 1
        } else if chars[i] == '*' && i + 1 < n && chars[i + 1] == '/' {
          i = i + 2
          closed = true
          break
        } else {
          i = i + 1
        }
      }
      if !closed {
        ok = false
      }
    } else {
      buf.write_char(c)
      i = i + 1
    }
  }
  (buf.to_string(), ok)
}

///|
fn is_ident_char(c : Char) -> Bool {
  (c >= 'a' && c <= 'z') ||
  (c >= 'A' && c <= 'Z') ||
  (c >= '0' && c <= '9') ||
  c == '_'
}

///|
fn split_ws_tokens(line : String) -> Array[String] {
  let chars = line.to_array()
  let n = chars.length()
  let tokens : Array[String] = []
  let mut i = 0
  while i < n {
    while i < n && (chars[i] == ' ' || chars[i] == '\t' || chars[i] == '\r') {
      i = i + 1
    }
    if i >= n {
      break
    }
    let start = i
    while i < n && chars[i] != ' ' && chars[i] != '\t' && chars[i] != '\r' {
      i = i + 1
    }
    let buf = StringBuilder(capacity=i - start)
    for k = start; k < i; k = k + 1 {
      buf.write_char(chars[k])
    }
    tokens.push(buf.to_string())
  }
  tokens
}

///|
fn extract_decl_ident(raw : String) -> String {
  let chars = raw.to_array()
  let buf = StringBuilder(capacity=chars.length())
  for ch in chars {
    if is_ident_char(ch) {
      buf.write_char(ch)
    } else {
      break
    }
  }
  buf.to_string()
}

///|
fn collect_declared_names(
  stripped : String,
  qualifier : String,
) -> Array[String] {
  let names : Array[String] = []
  let lines = stripped.split("\n")
  for line_view in lines {
    let tokens = split_ws_tokens(line_view.to_owned())
    if tokens.length() >= 3 {
      let idx = if tokens[0] == qualifier {
        0
      } else if tokens.length() >= 4 &&
        (tokens[0] == "flat" || tokens[0] == "smooth") &&
        tokens[1] == qualifier {
        1
      } else {
        -1
      }
      if idx >= 0 && tokens.length() > idx + 2 {
        let name = extract_decl_ident(tokens[idx + 2])
        if name.length() > 0 {
          names.push(name)
        }
      }
    }
  }
  names
}

///|
fn array_contains_str(arr : Array[String], needle : String) -> Bool {
  for item in arr {
    if item == needle {
      return true
    }
  }
  false
}

///|
/// Validates a single GLSL ES 3.00 shader source for WebGL2 version header,
/// precision qualifier, entry point, comment-aware balanced delimiters,
/// absence of deprecated ES 1.00 tokens, and stage-specific outputs.
pub fn validate_shader_source(
  source : String,
  stage : ShaderStage,
) -> ShaderCheckResult {
  let errors : Array[String] = []

  if !source.has_prefix("#version 300 es\n") &&
    !source.has_prefix("#version 300 es\r\n") {
    errors.push("missing '#version 300 es' header on line 1")
  }

  let (stripped, comments_closed) = strip_glsl_comments(source)
  if !comments_closed {
    errors.push("unterminated block comment '/*'")
  }

  let has_precision = stripped.contains("precision highp float;") ||
    stripped.contains("precision mediump float;") ||
    stripped.contains("precision lowp float;")
  if !has_precision {
    errors.push("missing float precision qualifier")
  }

  if !stripped.contains("void main()") {
    errors.push("missing 'void main()' entry point")
  }

  // Comment-aware delimiter balance check
  let mut braces = 0
  let mut parens = 0
  let mut brackets = 0
  let mut underflow = false
  for ch in stripped {
    match ch {
      '{' => braces = braces + 1
      '}' => {
        braces = braces - 1
        if braces < 0 {
          underflow = true
        }
      }
      '(' => parens = parens + 1
      ')' => {
        parens = parens - 1
        if parens < 0 {
          underflow = true
        }
      }
      '[' => brackets = brackets + 1
      ']' => {
        brackets = brackets - 1
        if brackets < 0 {
          underflow = true
        }
      }
      _ => ()
    }
  }
  if underflow || braces != 0 || parens != 0 || brackets != 0 {
    errors.push("unbalanced delimiters ({}/()/[])")
  }

  // Reject deprecated GLSL ES 1.00 qualifiers and outputs
  if stripped.contains("gl_FragColor") {
    errors.push("deprecated GLSL ES 1.00 'gl_FragColor' output")
  }
  for line_view in stripped.split("\n") {
    let tokens = split_ws_tokens(line_view.to_owned())
    if tokens.length() > 0 {
      if tokens[0] == "attribute" {
        errors.push("deprecated GLSL ES 1.00 'attribute' qualifier")
      } else if tokens[0] == "varying" {
        errors.push("deprecated GLSL ES 1.00 'varying' qualifier")
      }
    }
  }

  match stage {
    Vertex =>
      if !stripped.contains("gl_Position") {
        errors.push("vertex shader does not assign 'gl_Position'")
      }
    Fragment => {
      let has_out_vec4 = stripped.contains("out vec4 ") ||
        stripped.contains("out highp vec4 ") ||
        stripped.contains("out mediump vec4 ")
      if !has_out_vec4 {
        errors.push("fragment shader missing 'out vec4' color output")
      }
    }
  }

  { ok: errors.length() == 0, errors, }
}

///|
/// Validates a complete vertex+fragment shader program: both stage sources,
/// all declared `required_uniforms`, and vertex `out` -> fragment `in` linkage.
pub fn validate_shader_program(spec : ShaderProgramSpec) -> ShaderCheckResult {
  let errors : Array[String] = []
  let vs_res = validate_shader_source(spec.vertex_source, Vertex)
  for err in vs_res.errors {
    errors.push(spec.name + " vertex: " + err)
  }
  let fs_res = validate_shader_source(spec.fragment_source, Fragment)
  for err in fs_res.errors {
    errors.push(spec.name + " fragment: " + err)
  }

  let (vs_stripped, _) = strip_glsl_comments(spec.vertex_source)
  let (fs_stripped, _) = strip_glsl_comments(spec.fragment_source)

  let vs_uniforms = collect_declared_names(vs_stripped, "uniform")
  let fs_uniforms = collect_declared_names(fs_stripped, "uniform")
  for uname in spec.required_uniforms {
    if !array_contains_str(vs_uniforms, uname) &&
      !array_contains_str(fs_uniforms, uname) {
      errors.push(spec.name + ": missing required uniform '" + uname + "'")
    }
  }

  let vs_outs = collect_declared_names(vs_stripped, "out")
  let fs_ins = collect_declared_names(fs_stripped, "in")
  for vname in fs_ins {
    if !array_contains_str(vs_outs, vname) {
      errors.push(
        spec.name +
        ": fragment input '" +
        vname +
        "' not exported by vertex shader",
      )
    }
  }

  { ok: errors.length() == 0, errors, }
}

///|
/// Validates every shader program registered in `all_shader_programs()`.
pub fn validate_all_shaders() -> ShaderCheckResult {
  let errors : Array[String] = []
  for spec in all_shader_programs() {
    let res = validate_shader_program(spec)
    for err in res.errors {
      errors.push(err)
    }
  }
  { ok: errors.length() == 0, errors, }
}
