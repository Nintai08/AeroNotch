// L'objectif : ce qui sépare une image calculée d'une image filmée. Profondeur de champ, halo des hautes lumières,
// traînée horizontale d'un anamorphique, vignettage, légère aberration sur les bords, et le grain de la pellicule.
const VERT = '#version 300 es\nin vec2 p; void main() { gl_Position = vec4(p, 0, 1); }', HEAD = '#version 300 es\nprecision highp float;\nout vec4 o; uniform sampler2D A, B1, B2, S; uniform vec2 px, dir; uniform float k, fade, frame, streak, bloom, soft;\n';
const PASS = {
  // Le flou : 48 points sur un disque ; un point net ne bave pas sur ses voisins.
  champ: `void main() { vec2 uv = gl_FragCoord.xy * px; vec4 c = texture(A, uv); float r0 = abs(c.a) * k; vec3 s = c.rgb; float w = 1.0; const float G = 2.39996; float mx = max(r0, 0.0);
    for (int i = 1; i <= 48; i++) { float r = sqrt(float(i) / 48.0) * k; vec2 q = uv + vec2(cos(float(i) * G), sin(float(i) * G)) * r * px; vec4 t = texture(A, q); float rt = abs(t.a) * k; if (t.a > c.a) rt = min(rt, r0 * 1.5); float a = smoothstep(r - 1.5, r + 0.5, rt); s += min(t.rgb, vec3(9.0)) * a; w += a; } o = vec4(s / w, 1.0); }`,
  clair: `void main() { vec2 uv = gl_FragCoord.xy * px; vec3 s = vec3(0); for (int y = 0; y < 4; y++) for (int x = 0; x < 4; x++) { vec3 c = texture(A, uv + (vec2(x, y) - 1.5) * dir).rgb; float l = max(c.r, max(c.g, c.b)); s += min(c, vec3(6.0)) * smoothstep(k, k + 0.7, l); } o = vec4(s / 16.0, 1.0); }`,
  flou: `void main() { vec2 uv = gl_FragCoord.xy * px; vec3 s = vec3(0); float w = 0.0; for (int i = -8; i <= 8; i++) { float g = exp(-float(i * i) / 26.0); s += texture(A, uv + dir * float(i)).rgb * g; w += g; } o = vec4(s / w, 1.0); }`,
  // Une prise de plus dans la même image : l'obturateur reste ouvert, et le décalage lisse les bords.
  pose: `uniform vec2 jit; void main() { vec4 c = texture(A, gl_FragCoord.xy * px - jit); o = c * k; }`,
  fin: `float n21(vec2 p) { vec3 q = fract(vec3(p.xyx) * 0.1031); q += dot(q, q.yzx + 33.33); return fract((q.x + q.y) * q.z); }
  void main() { vec2 uv = gl_FragCoord.xy * px, c = uv - 0.5; float r2 = dot(c * vec2(1.0, 0.75), c * vec2(1.0, 0.75)); vec2 off = c * r2 * 0.010;
    vec3 a = vec3(texture(A, uv + off).r, texture(A, uv).g, texture(A, uv - off).b);
    if (soft > 0.0) { vec3 m = vec3(0); for (int i = 0; i < 6; i++) { float w = float(i) * 1.0472; vec2 q = uv + vec2(cos(w), sin(w)) * soft * px; m += vec3(texture(A, q + off).r, texture(A, q).g, texture(A, q - off).b); } a = a * 0.28 + m * 0.12; } a += texture(B1, uv).rgb * 0.30 * bloom + texture(B2, uv).rgb * 0.55 * bloom + texture(S, uv).rgb * vec3(0.42, 0.62, 1.0) * streak;
    a *= 1.0 - 0.55 * smoothstep(0.06, 0.42, r2); a *= fade; const float K = 0.62; a = mix(a, K + (1.0 - K) * (1.0 - exp(-(a - K) / (1.0 - K))), step(K, a));
    float l = dot(a, vec3(0.3, 0.6, 0.1)); vec2 g = gl_FragCoord.xy + vec2(frame * 37.0, frame * 91.0); float gr = n21(g) + n21(g + 517.3) - 1.0; o = vec4(a + gr * (0.0045 + 0.030 * sqrt(max(l, 0.0)) * (1.0 - l)) * min(1.0, 0.25 + fade), 1.0); }`,
};
class Optique {
  constructor(g, W, H) {
    this.g = g; this.W = W; this.H = H; g.getExtension('EXT_color_buffer_float'); g.getExtension('EXT_color_buffer_half_float'); g.getExtension('OES_texture_float_linear');
    const make = (kind, src) => { const s = g.createShader(kind); g.shaderSource(s, src); g.compileShader(s); if (!g.getShaderParameter(s, g.COMPILE_STATUS)) throw new Error(g.getShaderInfoLog(s)); return s; };
    this.program = src => { const p = g.createProgram(); g.attachShader(p, make(g.VERTEX_SHADER, VERT)); g.attachShader(p, make(g.FRAGMENT_SHADER, src)); g.bindAttribLocation(p, 0, 'p'); g.linkProgram(p); if (!g.getProgramParameter(p, g.LINK_STATUS)) throw new Error(g.getProgramInfoLog(p)); return { p, loc: {} }; };
    this.pass = Object.fromEntries(Object.entries(PASS).map(([k, v]) => [k, this.program(HEAD + v)]));
    const target = (w, h) => { w = Math.max(1, Math.round(w)); h = Math.max(1, Math.round(h)); const t = g.createTexture(); g.activeTexture(g.TEXTURE4); g.bindTexture(g.TEXTURE_2D, t); g.texImage2D(g.TEXTURE_2D, 0, g.RGBA16F, w, h, 0, g.RGBA, g.HALF_FLOAT, null); for (const [a, b] of [[g.TEXTURE_MIN_FILTER, g.LINEAR], [g.TEXTURE_MAG_FILTER, g.LINEAR], [g.TEXTURE_WRAP_S, g.CLAMP_TO_EDGE], [g.TEXTURE_WRAP_T, g.CLAMP_TO_EDGE]]) g.texParameteri(g.TEXTURE_2D, a, b); const f = g.createFramebuffer(); g.bindFramebuffer(g.FRAMEBUFFER, f); g.framebufferTexture2D(g.FRAMEBUFFER, g.COLOR_ATTACHMENT0, g.TEXTURE_2D, t, 0); if (g.checkFramebufferStatus(g.FRAMEBUFFER) !== g.FRAMEBUFFER_COMPLETE) throw new Error('cible ' + w + '×' + h); g.bindFramebuffer(g.FRAMEBUFFER, null); g.activeTexture(g.TEXTURE0); return { t, f, w, h }; };
    this.scene = target(W, H); this.plate = target(W, H); this.front = target(1200, 795); this.sharp = target(W, H); this.b1 = [target(W / 4, H / 4), target(W / 4, H / 4)]; this.b2 = [target(W / 16, H / 16), target(W / 16, H / 16)]; this.st = [target(W / 8, H / 4), target(W / 8, H / 4)];
  }
  uniforms(prog, u) { const g = this.g; g.useProgram(prog.p); for (const k in u) { const l = prog.loc[k] ??= g.getUniformLocation(prog.p, k), v = u[k]; if (!l) continue; if (typeof v === 'number') g.uniform1f(l, v); else if (Array.isArray(v[0])) g['uniform' + v[0].length + 'fv'](l, new Float32Array(v.flat())); else g['uniform' + v.length + 'fv'](l, new Float32Array(v)); } }
  run(prog, to, u, tex = {}) { const g = this.g; this.uniforms(prog, { px: [1 / (to ? to.w : this.W), 1 / (to ? to.h : this.H)], ...u }); let i = 4; for (const k in tex) { g.activeTexture(g.TEXTURE0 + i); g.bindTexture(g.TEXTURE_2D, tex[k].t); g.uniform1i(prog.loc[k] ??= g.getUniformLocation(prog.p, k), i++); } g.activeTexture(g.TEXTURE0); g.bindFramebuffer(g.FRAMEBUFFER, to ? to.f : null); g.viewport(0, 0, to ? to.w : this.W, to ? to.h : this.H); g.drawArrays(g.TRIANGLES, 0, 3); }
  /// n prises réparties sur l'ouverture ; shoot(i, cible, décalage) en dessine une.
  expose(n, to, shoot) {
    const g = this.g, seq = (i, b) => { let f = 1, r = 0; for (i++; i; i = Math.floor(i / b)) r += (f /= b) * (i % b); return r - .5; };
    g.bindFramebuffer(g.FRAMEBUFFER, this.scene.f); g.clearColor(0, 0, 0, 0); g.clear(g.COLOR_BUFFER_BIT);
    for (let i = 0; i < n; i++) { const j = n > 1 ? [seq(i, 2), seq(i, 3)] : [0, 0]; shoot(i, to, j); g.enable(g.BLEND); g.blendFunc(g.ONE, g.ONE); this.run(this.pass.pose, this.scene, { k: 1 / n, jit: [j[0] / to.w, j[1] / to.h] }, { A: to }); g.disable(g.BLEND); }
    return this.scene;
  }
  develop(from, { blur = 0, fade = 1, frame = 0, streak = .5, bloom = 1, threshold = .8, soft = 0 }) {
    const P = this.pass, a = this.sharp, [m, n] = this.b1, [x, y] = this.b2, [u, v] = this.st;
    this.run(P.champ, a, { k: Math.max(.01, blur * this.H / 1080) }, { A: from });
    this.run(P.clair, m, { k: threshold, dir: [1 / a.w, 1 / a.h] }, { A: a }); this.run(P.clair, u, { k: threshold + .55, dir: [2 / a.w, 1 / a.h] }, { A: a });
    this.run(P.flou, n, { dir: [1 / m.w, 0] }, { A: m }); this.run(P.flou, m, { dir: [0, 1 / m.h] }, { A: n }); this.run(P.flou, x, { dir: [1 / x.w, 0] }, { A: m }); this.run(P.flou, y, { dir: [0, 1 / x.h] }, { A: x }); this.run(P.flou, x, { dir: [2 / x.w, 0] }, { A: y }); this.run(P.flou, y, { dir: [0, 2 / x.h] }, { A: x });
    this.run(P.flou, v, { dir: [1 / u.w, 0] }, { A: u }); this.run(P.flou, u, { dir: [4 / u.w, 0] }, { A: v }); this.run(P.flou, v, { dir: [9 / u.w, 0] }, { A: u });
    this.run(P.fin, null, { fade, frame, streak, bloom, soft: soft * this.H / 1072 }, { A: a, B1: m, B2: y, S: v });
  }
}
/// Une caméra de cinéma, sur sa grue : le point visé dans la pièce, la hauteur et l'angle d'où l'on regarde (la verticale reste verticale), le grossissement.
function crane({ at, el, az, s, roll = 0 }, W, H) {
  const F = H * 1.9, from = [Math.sin(az) * Math.cos(el), Math.sin(el), Math.cos(az) * Math.cos(el)], C = add(at, from, F / s), Z = from.map(v => -v); let X = unit(cross(Z, [0, 1, 0])), Y = cross(X, Z);
  const c = Math.cos(roll), n = Math.sin(roll), X2 = add(X.map(v => v * c), Y, n); Y = add(Y.map(v => v * c), X, -n); return seen(C, X2, Y, Z, F, W, H);
}
