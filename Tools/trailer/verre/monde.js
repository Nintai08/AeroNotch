// Le même Mac que dans ../monde.js, avec un autre fond (des plis de lumière, pour que le verre ait quelque chose à tordre)
// et un verre plus épais : une goutte qui pend de l'encoche, un panneau, et le nom de l'app.
const swap = (src, name, body) => { const a = src.search(new RegExp(`\\n(vec3|vec4|float) ${name}\\(`)), b = src.indexOf('\n}', a); if (a < 0) throw new Error(name); return src.slice(0, a) + '\n' + body.trim() + src.slice(b + 2); };
// L'image sort en lumière brute, avec sa distance au plan de netteté : l'objectif (optique.js) fait le reste.
let VERRE = FRAG.replace('    // Un grain invisible', '    float zz = tl > 0.0 && tl < 1e5 ? tl : focus * 2.0; if (deckOn > 0.5 && td > 0.0 && qd.y > 0.0) zz = td; o = vec4(min(c, vec3(7.0)), clamp(zz / focus - 1.0, -1.0, 1.0) * lens); return;\n    // Un grain invisible').replace('gl_FragCoord.xy - R * 0.5;', 'gl_FragCoord.xy - R * 0.5 + jit;').replace('uniform float bright,', 'uniform vec2 jit; uniform float focus, lens; uniform vec4 ring, drop, sign; uniform vec3 lamp; uniform float liquid, inkOn, bevel, signOn, shine, night; uniform vec2 power, mute; uniform vec4 wins[5]; uniform float winOn; uniform vec2 signSize; uniform sampler2D signTex;\nuniform float bright,');

VERRE = swap(VERRE, 'wall', `
vec3 wall(vec2 p) {
    // L'onde qui part de l'encoche.
    vec2 r = p - ring.xy; float L = length(r) + 0.001, e = (L - ring.z) / 110.0;
    p += r / L * ring.w * sin(e * 2.6) * exp(-e * e);
    vec2 u = vec2(p.x * wz, (p.y - 478.0) * wz) / 478.0; float t = T * 0.05;
    u = mat2(0.82, -0.57, 0.57, 0.82) * u;
    u.x += 0.30 * sin(u.y * 1.7 + t * 1.9 + 0.6) + 0.10 * sin(u.y * 4.1 - t * 2.3 + 1.0);
    u.y += 0.26 * sin(u.x * 1.9 - t * 1.6) + 0.06 * sin(u.x * 5.3 + t * 2.7);
    float f = u.x * 1.55 + 0.42 * sin(u.y * 1.8 + t) + 0.1, s = 0.5 + 0.5 * sin(f * 6.2832), s2 = 0.5 + 0.5 * sin(f * 6.2832 + 2.1 + 0.9 * sin(u.y * 1.3 - t));
    float env = 0.5 + 0.5 * sin(u.y * 1.6 - u.x * 0.9 + t * 1.4 + 0.8), env2 = 0.5 + 0.5 * sin(u.y * 1.1 + u.x * 1.4 - t + 2.4);
    // Chaque pli a un versant long, dans l'ombre, et un versant court qui prend la lumière.
    float a = fract(f), fold = smoothstep(0.0, 0.80, a) * smoothstep(1.0, 0.88, a), b = fract(f * 0.73 + 0.31 + 0.12 * sin(u.y * 1.3 - t)), fold2 = smoothstep(0.0, 0.86, b) * smoothstep(1.0, 0.90, b);
    vec3 c = mix(P[0], P[1], fold * fold * (0.45 + 0.75 * env));
    c += P[2] * (0.42 * pow(fold, 5.0) + 0.20 * pow(s, 30.0)) * env * (0.4 + 0.6 * env);
    c += P[3] * (0.40 * pow(fold2, 6.0) + 0.16 * pow(s2, 40.0)) * env2 * env2;
    return c;
}`);

VERRE = swap(VERRE, 'lens', `
float smin(float a, float b, float k) { float h = max(k - abs(a - b), 0.0) / k; return min(a, b) - h * h * k * 0.25; }
// La forme du verre : le panneau, la goutte, et le ménisque entre les deux.
float shape(vec2 p) {
    float w = box.x, h = box.y, r = min(box.z, min(w, h + LIFT) * 0.5);
    p.y += liquid * (sin(p.x * 0.024 + T * 2.1) + 0.5 * sin(p.x * 0.051 - T * 3.1)) * smoothstep(0.0, 60.0, p.y);
    p.x += liquid * 0.8 * sin(p.y * 0.05 + T * 2.6) * sign_(p.x) * smoothstep(0.0, 60.0, p.y);
    float g = rbox(p - vec2(0.0, (h - LIFT) * 0.5), vec2(w, h + LIFT) * 0.5, r, 2.35);
    if (drop.z > 0.1) { vec2 d = p - drop.xy; d.y *= d.y < 0.0 ? 0.86 : 1.0; g = smin(g, length(d) - drop.z, drop.w); }
    return g;
}
// Le verre lui-même. n : la pente vers le bord ; x : 0 au bord, 1 là où la surface redevient plate ; B : la largeur du biseau.
vec3 glass(vec2 p, vec2 n, float g, float B, float aa) {
    float u = 1.0 - sat(-g / B), nz = sqrt(max(1.0 - u * u, 0.0));
    vec2 off = n * (1.0 - nz) * (B * 2.2 + 26.0);
    vec3 s = vec3(wall(p + off * 1.13).r, wall(p + off).g, wall(p + off * 0.87).b) * bright;
    // Le bord reflète ce qui l'entoure.
    float fr = pow(1.0 - nz, 3.0); s = mix(s, wall(p - n * 170.0) * bright * 1.5, fr * 0.5);
    s = s * 1.12 + (0.010 + 0.035 * u * u) * bright * vec3(0.80, 0.88, 1.0);
    // La lampe : un point qui se promène, et son reflet dans le biseau.
    vec3 N = normalize(vec3(n * u, max(nz, 0.02))), Rf = 2.0 * N.z * N - vec3(0.0, 0.0, 1.0), Lp = normalize(vec3(lamp.xy - p, lamp.z));
    float d = max(dot(Rf, Lp), 0.0), near = 1.0 / (1.0 + dot(lamp.xy - p, lamp.xy - p) / 26000.0);
    s += shine * near * vec3(1.0, 0.985, 0.96) * (1.7 * smoothstep(0.90, 0.995, d) + 0.40 * pow(d, 9.0)) * smoothstep(0.04, 0.42, u);
    // Le filet de lumière sur l'arête, plus vif du côté de la lampe.
    float to = dot(n, normalize(lamp.xy - p)), line = exp(-pow((g + max(0.9, aa)) / max(0.8, aa), 2.0));
    s += line * (0.11 * bright + shine * near * 1.1 * pow(max(to, 0.0), 2.0) + shine * near * 0.55 * pow(max(-to, 0.0), 3.0));
    return s;
}`.replaceAll('sign_', 'sideOf')).replace('float smin(', 'float sideOf(float x) { return x < 0.0 ? -1.0 : 1.0; }\nfloat smin(');

VERRE = swap(VERRE, 'island', `
vec3 island(vec2 p, vec3 c, float aa) {
    float w = box.x, h = box.y, r = min(box.z, min(w, h + LIFT) * 0.5), g = shape(p);
    if (glassOn < 0.001 || g > 130.0) return c;
    vec2 e = vec2(4.0, 0.0), n = vec2(shape(p + e.xy) - shape(p - e.xy), shape(p + e.yx) - shape(p - e.yx)) / 8.0 + 1e-6;   // Une pente prise large : les arêtes intérieures s'adoucissent.
    // Dehors : l'ombre du verre, et la lumière qu'il concentre à l'opposé de la lampe.
    float on = glassOn * smoothstep(-6.0, 46.0, p.y), away = max(dot(n, normalize(p - lamp.xy)), 0.0);
    c *= 1.0 - 0.34 * on * exp(-max(g, 0.0) / 24.0);
    c += on * shine * 0.16 * away * away * exp(-max(g - 2.0, 0.0) / 16.0) * (0.35 + wall(p + n * 30.0)) * bright / (1.0 + dot(p - lamp.xy, p - lamp.xy) / 60000.0);
    if (g < 2.0) {
        vec3 s = glass(p, n, g, bevel, aa);
        // Le noir coule de l'encoche et s'efface avant les bords.
        float y = sat((p.y + 6.0) / (h + 6.0));
        float k = mix(0.93, 0.50, smoothstep(0.0, 0.95, y)) * smoothstep(3.0, -20.0, g + 5.0) * inkOn;
        s = mix(s, min(tint * 0.30 * smoothstep(0.15, 1.0, y), 1.0), k);
        vec2 q = (p - vec2(0.0, h * 0.92)) / vec2(w * 0.40, h * 0.30);
        s += tint * 0.30 * inkOn * exp(-dot(q, q) * 1.4) * smoothstep(0.0, -10.0, g);
        q = (p - vec2(0.0, BAR * 0.35)) / vec2(NW * 1.35, BAR * 1.15);
        s = mix(s, vec3(0), 0.72 * smoothstep(1.35, 0.55, length(q)) * step(0.5, inkOn + 0.5));
        c = mix(c, s, cover(g, aa) * glassOn);
    }
    return c;
}`);
// Ce que fait un geste du trackpad : une lumière sort du bord de l'écran, un verre avec elle. halo = genre (1 à droite, 2 à gauche, 3 le coin), présence, position, force.
// Et Mission Control : les fenêtres, en verre dépoli, s'écartent.
VERRE = swap(VERRE, 'gesture', `
vec3 panes(vec2 p, vec3 c, float aa) {
    if (winOn < 0.001) return c;
    for (int i = 0; i < 5; i++) {
        vec2 q = p - wins[i].xy, b = wins[i].zw; float g = rbox(q, b, 20.0, 2.4);
        c *= 1.0 - 0.42 * winOn * exp(-max(g, 0.0) / 34.0);
        if (g > 2.0) continue;
        vec2 e = vec2(2.0, 0.0), n = vec2(rbox(q + e.xy, b, 20.0, 2.4) - rbox(q - e.xy, b, 20.0, 2.4), rbox(q + e.yx, b, 20.0, 2.4) - rbox(q - e.yx, b, 20.0, 2.4)) / 4.0 + 1e-6;
        vec3 tone = i == 0 ? P[2] : i == 1 ? P[3] : i == 2 ? P[1] * 3.0 : i == 3 ? P[2].bgr : P[3].grb, s = glass(p, n, g, 15.0, aa), milk = (0.20 + 0.26 * sat(0.5 - q.y / b.y * 0.5)) * mix(vec3(0.62, 0.68, 0.86), tone, 0.60);
        s = mix(s, milk * bright, 0.80 * smoothstep(-1.0, -13.0, g));
        // Trois boutons, un titre, quelques lignes : juste assez pour qu'on lise une fenêtre.
        vec2 k = q + b; for (int j = 0; j < 3; j++) s += (j == 0 ? vec3(0.9, 0.25, 0.22) : j == 1 ? vec3(0.9, 0.62, 0.16) : vec3(0.22, 0.72, 0.30)) * 0.8 * cover(length(k - vec2(24.0 + 17.0 * float(j), 22.0)) - 5.0, aa);
        for (int j = 0; j < 4; j++) { float w = b.x * (j == 0 ? 0.42 : 0.80 - 0.13 * float((j * 3 + i) % 4)), h = j == 0 ? 7.0 : 4.0, y = j == 0 ? 62.0 : 72.0 + 27.0 * float(j); if (y < b.y * 2.0 - 22.0) s += (j == 0 ? 0.62 : 0.24) * cover(rbox(k - vec2(26.0 + w, y), vec2(w, h), h, 2.0), aa); }
        c = mix(c, s, cover(g, aa) * winOn);
    }
    return c;
}
vec3 border(vec2 p, vec3 c, float aa) {
    float kind = halo.x, on = halo.y;
    if (kind < 0.5 || on < 0.001) return c;
    vec2 q = p; if (kind > 1.5) q.x = -q.x;   // Tout est écrit pour la droite.
    if (kind < 2.5) {
        vec2 d = q - vec2(735.0, halo.z); float f = halo.w * sat(on), e = length(d / vec2(250.0, 380.0));
        c = mix(c, haloCol, f * 0.62 * pow(sat(1.0 - e), 1.7));
        c += haloCol * f * (0.95 * gauss(d.x, 17.0) + 2.6 * gauss(d.x, 3.2)) * smoothstep(300.0, 20.0, abs(d.y));
    } else {
        vec2 d = vec2(735.0 - q.x, kind > 3.5 ? 956.0 - p.y : p.y); float reach = mix(0.3, 1.0, sat(on)), a = smoothstep(620.0 * reach, 0.0, d.x), b = smoothstep(480.0 * reach, 0.0, d.y);
        c = mix(c, haloCol, sat(on) * halo.w * 0.80 * pow(sat(1.0 - length(d) / (420.0 * reach)), 1.8));
        c += sat(on) * halo.w * (haloCol * 0.9 * (a * gauss(d.y, 16.0) + b * gauss(d.x, 16.0)) + 2.2 * (a * a * gauss(d.y, 3.0) + b * b * gauss(d.x, 3.0)));
    }
    vec2 b = haloBox.zw * 0.5, m = haloBox.xy, e = vec2(2.0, 0.0); float r = 31.0, g = rbox(q - m, b, r, 2.35);
    c *= 1.0 - 0.30 * sat(on) * exp(-max(g, 0.0) / 24.0);
    if (g < 2.0) {
        vec2 n = vec2(rbox(q - m + e.xy, b, r, 2.35) - rbox(q - m - e.xy, b, r, 2.35), rbox(q - m + e.yx, b, r, 2.35) - rbox(q - m - e.yx, b, r, 2.35)) / 4.0 + 1e-6; if (kind > 1.5) n.x = -n.x;
        vec3 s = glass(p, n, g, 17.0, aa);
        s = mix(s, haloDeep, 0.66 * smoothstep(0.0, -20.0, g));
        vec2 from = vec2(735.0, kind < 2.5 ? halo.z : kind > 3.5 ? 956.0 : 0.0); s += haloCol * 0.26 * halo.w * exp(-dot((q - from) / vec2(70.0, 130.0), (q - from) / vec2(70.0, 130.0)));
        c = mix(c, s, cover(g, aa) * sat(on * 3.0));
    }
    return c;
}
// Micro coupé : une lueur rouge posée sur le bas de l'écran. mute : sa force, et sa hauteur (1 au repos).
vec3 glow(vec2 p, vec3 c) {
    float h = (956.0 - p.y) / max(mute.y, 0.05), side = mix(0.30, 1.0, smoothstep(735.0, 300.0, abs(p.x)));
    if (mute.x < 0.001 || h > 54.0) return c;
    float veil = 0.34 * pow(sat(1.0 - h / 54.0), 2.6) * side * mute.x, line = 0.80 * pow(sat(1.0 - h / 9.0), 2.2) * side * mute.x;
    c = mix(c, vec3(1.5, 0.16, 0.20), veil); return mix(c, vec3(3.2, 0.62, 0.64), line);
}
vec3 gesture(vec2 p, vec3 c, float aa) {   // Le nom, en verre lui aussi. Chaque trait gonfle depuis son milieu ; il naît au centre, là où la goutte est tombée, et ondule avant de se figer.
    c = glow(p, c); c = border(p, c, aa);
    if (signOn < 0.001) return c;
    vec2 q = (p - sign.xy) / sign.z, uv = q / signSize + 0.5;
    if (uv.x < 0.0 || uv.x > 1.0 || uv.y < 0.0 || uv.y > 1.0) return c;
    float k = smoothstep(0.0, 1.0, (signOn * 1.75 - abs(uv.x - 0.5) * 2.0) / 0.75), half_ = sign.w * 0.5;
    if (k < 0.004) return c;
    uv += (1.0 - k) * vec2(sin(q.y * 0.045 + T * 5.0), 1.3 * sin(q.x * 0.022 - T * 6.0)) * 13.0 / signSize;
    vec2 e = vec2(1.6, 0.0) / signSize;
    float g = (texture(signTex, uv).r + (1.0 - k) * half_) * sign.z;
    vec2 n = vec2(texture(signTex, uv + e.xy).r - texture(signTex, uv - e.xy).r, texture(signTex, uv + e.yx).r - texture(signTex, uv - e.yx).r) / 3.2; n /= max(length(n), 0.35);
    c *= 1.0 - 0.42 * k * exp(-max(g, 0.0) / 9.0);
    if (g < 2.0) { vec3 s = glass(p, n, g, half_ * sign.z * max(k, 0.2), aa); s = s * 1.18 + 0.17 * bright * k; c = mix(c, s, cover(g, aa) * sat(k * 3.0)); }
    return c;
}`);
VERRE = VERRE.replace('* sweep * edge *', '* sweep * 0.10 * edge *').replace('(0.25 + 0.75 * gauss(p.x - (sin(T * 0.9 - 1.5) * 150.0), 70.0))', '(0.03 + 1.25 * gauss(p.x - lamp.x, 34.0))');

// L'écran s'éteint (power.x), et se rallume en onde autour de l'impact (power.y : le rayon déjà éclairé). night : tout ce qui n'est pas l'écran.
const lit = (src, a, b) => { if (src.split(a).length !== 2) throw new Error(a); return src.replace(a, b); };
VERRE = lit(VERRE, '        s = island(p, s, aa);', '        s = panes(p, s, aa);\n        s = island(p, s, aa);');
VERRE = lit(VERRE, '        s = gesture(p, s, aa);', '        s = gesture(p, s, aa);\n        if (power.x < 1.0) { float far = power.y - length(p - ring.xy); s *= power.x + (1.0 - power.x) * smoothstep(0.0, 300.0, far) * (1.0 + 1.3 * step(1.0, power.y) * gauss(far - 170.0, 110.0)); }');
VERRE = lit(VERRE, '    float sd = rbox(p - vec2(0.0, 478.0)', '    c *= night;\n    float sd = rbox(p - vec2(0.0, 478.0)');
VERRE = lit(VERRE, '* 0.35) * bright;', '* 0.35) * bright * max(power.x, smoothstep(100.0, 1300.0, power.y));');
VERRE = lit(VERRE, '    // Le doigt, une lumière posée sur le trackpad.', '    c *= night;\n    // Le doigt, une lumière posée sur le trackpad.');
VERRE = lit(VERRE, '* smoothstep(757.0, 690.0, abs(pf.x)) + vec3(0.12) * gauss(y, 0.05);', '* smoothstep(757.0, 690.0, abs(pf.x)) + vec3(0.12) * gauss(y, 0.05); c *= night;');

// La lueur rouge se couche aussi sur l'aluminium, au pied de l'écran.
VERRE = lit(VERRE, '{ vec4 k = deck(qd, ad); c = mix(c, k.rgb, k.a); }', '{ vec4 k = deck(qd, ad); k.rgb += vec3(1.0, 0.13, 0.15) * mute.x * mute.y * power.x * (0.02 + k.rgb) * (0.95 * exp(-max(qd.y, 0.0) / 120.0) + 0.14 * exp(-max(qd.y, 0.0) / 420.0)) * smoothstep(900.0, 200.0, abs(qd.x)); c = mix(c, k.rgb, k.a); }');

/// Le nom, en champ de distances : à chaque point, la distance au bord du trait le plus proche. C'est ce qui donne son relief au verre.
/// Les bouts sont ronds, comme ceux d'un liquide, et deux traits qui se touchent se fondent.
function signField(opt, k = 1.5, pad = 46) {
  const foot = String(+(100 + opt.weight / 2).toFixed(2)), svg = logotype(100, { opt }), [, y0, w, h] = svg.match(/viewBox="([^"]+)"/)[1].split(' ').map(Number), W = Math.round((w + 2 * pad) * k), H = Math.round((h + 2 * pad) * k);
  const all = new Float32Array(W * H).fill(60), reach = 60, seen = new Set(), pen = document.createElementNS('http://www.w3.org/2000/svg', 'path');
  for (const [, letter, raw] of svg.matchAll(/data-i="(\d+)"[^>]*? d="([^"]+)"/g)) {
    const melt = letter === '8' ? .01 : 9;   // L'arche du h longe sa hampe : les fondre l'épaissirait.
    if (seen.has(raw)) continue; seen.add(raw); pen.setAttribute('d', raw.replaceAll(new RegExp(` ${foot.replace('.', '\\.')}0*(?![\\d.])`, 'g'), ' 100'));
    const L = pen.getTotalLength(), n = Math.ceil(L / 1.5), pts = Array.from({ length: n + 1 }, (_, i) => { const p = pen.getPointAtLength(L * i / n); return [p.x + pad, p.y - y0 + pad]; }), one = new Float32Array(W * H).fill(reach);
    for (let i = 0; i < n; i++) { const [ax, ay] = pts[i], [bx, by] = pts[i + 1], dx = bx - ax, dy = by - ay, q = dx * dx + dy * dy || 1;
      for (let y = Math.max(0, Math.floor((Math.min(ay, by) - reach) * k)), y1 = Math.min(H - 1, Math.ceil((Math.max(ay, by) + reach) * k)); y <= y1; y++) for (let x = Math.max(0, Math.floor((Math.min(ax, bx) - reach) * k)), x1 = Math.min(W - 1, Math.ceil((Math.max(ax, bx) + reach) * k)); x <= x1; x++) {
        const px = (x + .5) / k - ax, py = (y + .5) / k - ay, u = clamp((px * dx + py * dy) / q), d = Math.hypot(px - u * dx, py - u * dy), at = y * W + x; if (d < one[at]) one[at] = d; } }
    for (let i = 0; i < all.length; i++) { const a = all[i], b = one[i]; if (b >= reach) continue; const m = Math.max(melt - Math.abs(a - b), 0) / melt; all[i] = Math.min(a, b) - m * m * melt * .25; }
  }
  let d = all.map(v => v - opt.weight / 2);
  for (let pass = 0; pass < 4; pass++) { const s = new Float32Array(d); for (let y = 1; y < H - 1; y++) for (let x = 1; x < W - 1; x++) { const i = y * W + x; s[i] = (4 * d[i] + 2 * (d[i - 1] + d[i + 1] + d[i - W] + d[i + W]) + d[i - W - 1] + d[i - W + 1] + d[i + W - 1] + d[i + W + 1]) / 16; } d = s; }
  return { data: d, W, H, size: [W / k, H / k] };
}
class Verre extends World {
  constructor(canvas, opt) {
    super(canvas, VERRE); const g = this.g, f = signField(opt); this.sign = f;
    g.activeTexture(g.TEXTURE1); g.bindTexture(g.TEXTURE_2D, g.createTexture()); g.pixelStorei(g.UNPACK_ALIGNMENT, 1); g.texImage2D(g.TEXTURE_2D, 0, g.R16F, f.W, f.H, 0, g.RED, g.FLOAT, f.data);
    for (const [k, v] of [[g.TEXTURE_MIN_FILTER, g.LINEAR], [g.TEXTURE_MAG_FILTER, g.LINEAR], [g.TEXTURE_WRAP_S, g.CLAMP_TO_EDGE], [g.TEXTURE_WRAP_T, g.CLAMP_TO_EDGE]]) g.texParameteri(g.TEXTURE_2D, k, v);
    g.uniform1i(g.getUniformLocation(this.p, 'signTex'), 1); g.activeTexture(g.TEXTURE0);
  }
  /// Une prise dans une cible, plutôt qu'à l'écran.
  into(target, u) { const g = this.g; g.useProgram(this.p); g.bindFramebuffer(g.FRAMEBUFFER, target.f); for (const k in u) this.set(k, u[k]); g.viewport(0, 0, target.w, target.h); g.drawArrays(g.TRIANGLES, 0, 3); }
}
