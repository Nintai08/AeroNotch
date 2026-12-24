// Le décor du trailer : un MacBook en 3D, son écran, et le verre d'Aero Notch. Tout est calculé pixel par pixel.
// Les longueurs sont celles de l'app, en points d'écran : 1470 × 956, encoche de 179 × 32.
const SCREEN = { w: 1470, h: 956, below: 44, tilt: 0.23 };

const FRAG = `#version 300 es
precision highp float;
out vec4 o;
uniform vec2 R; uniform vec3 C, X, Y, Z; uniform float F, T;
uniform vec2 tilt;
uniform vec3 P[7];
uniform float bright, dusk, wz, aura, sweep;
uniform vec4 box; uniform float glassOn, small, dense; uniform vec3 tint;
uniform vec4 lit; uniform vec4 burst; uniform vec3 burstCol;
uniform sampler2D deckTex; uniform vec4 finger; uniform float keys, deckOn;
uniform vec4 halo; uniform vec4 haloBox; uniform vec3 haloCol, haloDeep;
const float NW = 89.5, BAR = 32.0, LIFT = 40.0;

float sat(float x) { return clamp(x, 0.0, 1.0); }
float gauss(float d, float s) { return exp(-d * d / (2.0 * s * s)); }
float soft(float d, float s) { float x = d / s; return 0.5 - 0.5 * x / sqrt(1.0 + x * x) * 1.0; }
float rbox(vec2 p, vec2 b, float r, float e) { vec2 q = abs(p) - b + r, m = max(q, 0.0); return min(max(q.x, q.y), 0.0) + pow(pow(m.x, e) + pow(m.y, e), 1.0 / e) - r; }
float cover(float d, float aa) { return sat(0.5 - d / aa); }

// Le fond d'écran : celui des images de la documentation, dont les couleurs changent d'une scène à l'autre.
vec3 wall(vec2 p) {
    p = vec2(p.x * wz, p.y * (1.0 + (wz - 1.0) * 1.7));   // De près, tout le dégradé tient dans l'image.
    float t = sat(0.5 + dot(vec2(p.x, p.y - 478.0), vec2(0.469, 0.883)) / 1533.0) * 3.0;
    vec3 c = t < 1.0 ? mix(P[0], P[1], smoothstep(0.0, 1.0, t)) : t < 2.0 ? mix(P[1], P[2], smoothstep(0.0, 1.0, t - 1.0)) : mix(P[2], P[3], smoothstep(0.0, 1.0, t - 2.0));
    vec2 u = vec2(p.x + 735.0, p.y);
    vec2 a = vec2(235.0 + 50.0 * sin(T * 0.31), 660.0 + 40.0 * cos(T * 0.27)), b = vec2(1176.0 + 60.0 * cos(T * 0.23), 172.0 + 40.0 * sin(T * 0.36)), d = vec2(808.0 + 70.0 * sin(T * 0.29 + 1.0), 860.0);
    float k;
    k = sat(1.0 - length(u - a) / 640.0); c = mix(c, P[4], 0.75 * k * k * (3.0 - 2.0 * k));
    k = sat(1.0 - length(u - b) / 580.0); c = mix(c, P[5], 0.65 * k * k * (3.0 - 2.0 * k));
    k = sat(1.0 - length(u - d) / 560.0); c = mix(c, P[6], 0.75 * k * k * (3.0 - 2.0 * k));
    return c;
}

// Le verre : net au centre, il ne tord que les bords. Rend aussi la distance au bord.
vec3 lens(vec2 p, vec2 c, vec2 b, float r, float g, vec2 n) {
    float k = sat(1.0 + g / 15.0), bend = 1.0 - sqrt(max(1.0 - k * k, 0.0));
    vec2 q = p + n * bend * 62.0;
    vec3 s = vec3(wall(q + n * bend * 5.0).r, wall(q).g, wall(q - n * bend * 5.0).b);
    return s * 1.05 + 0.02;
}
vec3 rimLight(vec3 c, float g, vec2 n, float born, float aa) {
    float low = smoothstep(0.2, 1.0, n.y), left = pow(max(dot(n, normalize(vec2(-0.7, 0.7))), 0.0), 5.0), right = pow(max(dot(n, normalize(vec2(0.75, 0.66))), 0.0), 4.0);
    float side = pow(abs(n.x), 8.0);
    float line = exp(-pow((g + 1.0) / max(0.85, aa), 2.0)), wide = exp(-pow((g + 2.0) / 5.0, 2.0));
    c += born * line * (0.04 + 0.08 * low + 0.07 * side + 0.34 * left + 0.70 * right);
    c += born * wide * (0.01 + 0.02 * low + 0.05 * left + 0.13 * right);
    c *= 1.0 - born * 0.22 * exp(-pow((g + 0.2) / 0.8, 2.0)) * (1.0 - right);
    return c;
}

vec3 island(vec2 p, vec3 c, float aa) {
    float w = box.x, h = box.y, r = min(box.z, min(w, h + LIFT) * 0.5);
    vec2 mid = vec2(0.0, (h - LIFT) * 0.5), hs = vec2(w, h + LIFT) * 0.5;
    float g = rbox(p - mid, hs, r, 2.35);
    c *= 1.0 - 0.20 * glassOn * exp(-max(g - 1.0, 0.0) / 26.0) * smoothstep(-10.0, 60.0, p.y);
    if (g < 2.0 && glassOn > 0.001) {
        vec2 e = vec2(0.6, 0.0);
        vec2 n = normalize(vec2(rbox(p - mid + e.xy, hs, r, 2.35) - rbox(p - mid - e.xy, hs, r, 2.35), rbox(p - mid + e.yx, hs, r, 2.35) - rbox(p - mid - e.yx, hs, r, 2.35)) + 1e-6);
        vec3 s = lens(p, mid, hs, r, g, n) * bright;
        // Le noir coule de l'encoche, prend la couleur du contenu, et s'efface avant les bords.
        float y = (p.y + LIFT) / (h + LIFT);
        vec3 t1 = min(tint * 0.22, 1.0), t2 = min(tint * 0.55, 1.0), t3 = min(tint * 0.85, 1.0);
        float s1 = small > 0.5 ? 0.7 : (BAR + LIFT) / (h + LIFT), s2 = max(s1 + 0.01, small > 0.5 ? 0.8 : 0.56), s3 = max(s2 + 0.01, small > 0.5 ? 0.9 : 0.76);
        vec4 k = mix(vec4(0, 0, 0, 0.94), vec4(0, 0, 0, 0.88), sat(y / s1));
        k = mix(k, vec4(t1, mix(0.84, 0.88, dense)), sat((y - s1) / (s2 - s1)));
        k = mix(k, vec4(t2, mix(0.76, 0.85, dense)), sat((y - s2) / (s3 - s2)));
        k = mix(k, vec4(t3, mix(0.62, 0.78, dense)), sat((y - s3) / (1.0 - s3)));
        float px = small > 0.5 ? 7.0 : 14.0, py = small > 0.5 ? 4.0 : 14.0, bl = small > 0.5 ? 4.0 : 9.5;
        float ink = rbox(p - vec2(0.0, (h - LIFT - py) * 0.5), vec2(w * 0.5 - px, (h + LIFT - py) * 0.5), r, 2.2);
        s = mix(s, k.rgb, k.a * smoothstep(bl * 1.75, -bl * 1.75, ink));
        vec2 q = (p - vec2(0.0, BAR * 0.4)) / vec2(NW * 1.5, BAR * 1.3);
        s = mix(s, vec3(0), 0.55 * smoothstep(1.5, 0.45, length(q)));
        q = (p - vec2(0.0, h * 0.80)) / vec2(w * 0.36 + 34.0, h * 0.21 + 34.0);
        s = mix(s, min(tint * 1.5, 1.0), (small > 0.5 ? 0.0 : 0.30) * exp(-dot(q, q) * 1.5));
        // La lumière d'un branchement court le long du bord.
        if (burst.x + burst.y > 0.001) {
            float a = abs(p.x), L1 = max(h - r, 0.0), L2 = 1.5 * r, L3 = max(w * 0.5 - r, 1.0), len = L1 + L2 + L3, sp;
            vec2 cc = vec2(w * 0.5 - r, h - r);
            if (a < cc.x) sp = L1 + L2 + (cc.x - a); else if (p.y < cc.y) sp = max(p.y, 0.0); else sp = L1 + L2 * atan(p.y - cc.y, a - cc.x) / 1.5708;
            sp /= len;
            vec2 th = p.x < 0.0 ? lit.xy : lit.zw;
            float f = 18.0 / len, win = smoothstep(th.x - f, th.x + f, sp) * smoothstep(th.y + f, th.y - f, sp) * step(th.x + 0.001, th.y);
            float dd = abs(g + 1.5);
            s += burst.x * win * (burstCol * (0.36 * gauss(dd, 12.0) + 0.62 * gauss(dd, 4.5)) + 0.45 * gauss(dd, 1.5));
            q = (p - vec2(0.0, h - 6.0)) / vec2(w * burst.z * 0.5 + 26.0, 44.0);
            s += burstCol * 0.55 * burst.y * exp(-dot(q, q) * 1.6);
        }
        s = rimLight(s, g, n, mix(0.25, 1.0, bright) * smoothstep(-4.0, 26.0, p.y) * (small > 0.5 ? 0.45 : 1.0), aa);
        c = mix(c, s, cover(g, aa) * glassOn);
    }
    return c;
}

// L'effet d'un geste : la lumière sort du bord, et le verre avec elle. halo = genre (1 droite, 2 gauche, 3 coin), présence, position, force.
vec3 gesture(vec2 p, vec3 c, float aa) {
    float kind = halo.x, on = halo.y;
    if (kind < 0.5 || on < 0.001) return c;
    vec2 q = p; if (kind > 1.5) q.x = -q.x;       // Tout est écrit pour la droite.
    vec3 lc = haloCol;
    if (kind < 2.5) {
        vec2 at = vec2(735.0, halo.z); float fo = halo.w * sat(on);
        vec2 d = q - at;
        float e = length(d / vec2(190.0, 350.0)); c = mix(c, lc, fo * 0.72 * pow(sat(1.0 - e), 1.7));
        c += lc * fo * 0.75 * gauss(d.x, 15.0) * smoothstep(260.0, 60.0, abs(d.y));
        c += fo * 1.1 * gauss(d.x, 3.0) * smoothstep(270.0, 0.0, abs(d.y));
    } else {
        vec2 d = vec2(735.0 - q.x, p.y); float reach = mix(0.3, 1.0, sat(on));
        float e = length(d) / (360.0 * reach);
        c = mix(c, lc, sat(on) * 0.85 * pow(sat(1.0 - e), 1.8));
        float a = smoothstep(560.0 * reach, 0.0, d.x), b = smoothstep(430.0 * reach, 0.0, d.y);
        c += sat(on) * (lc * 0.7 * (a * gauss(d.y, 15.0) + b * gauss(d.x, 15.0)) + 1.1 * (a * a * gauss(d.y, 2.6) + b * b * gauss(d.x, 2.6)) + 0.9 * gauss(length(d), 22.0));
    }
    // Le verre, sorti du bord.
    vec2 hs = haloBox.zw * 0.5; vec2 m = haloBox.xy; float r = 29.0, g = rbox(q - m, hs, r, 2.35);
    c *= 1.0 - 0.14 * exp(-max(g, 0.0) / 22.0) * sat(on);
    if (g < 2.0) {
        vec2 e = vec2(0.6, 0.0);
        vec2 n = normalize(vec2(rbox(q - m + e.xy, hs, r, 2.35) - rbox(q - m - e.xy, hs, r, 2.35), rbox(q - m + e.yx, hs, r, 2.35) - rbox(q - m - e.yx, hs, r, 2.35)) + 1e-6);
        if (kind > 1.5) n.x = -n.x;
        vec3 s = lens(p, m, hs, r, g, n) * bright;
        vec2 l = (q - m) / hs * 0.5 + 0.5;
        float x = kind < 2.5 ? 1.0 - l.x : (1.0 - l.x + l.y) * 0.5;
        vec4 k = mix(vec4(0, 0, 0, 0.92), vec4(0, 0, 0, 0.80), sat(x / 0.5));
        k = mix(k, vec4(haloDeep, 0.72), sat((x - 0.5) / 0.28)); k = mix(k, vec4(haloDeep, 0.55), sat((x - 0.78) / 0.22));
        s = mix(s, k.rgb, k.a * smoothstep(12.0, -12.0, rbox(q - m, hs - 9.0, r, 2.2)));
        if (kind < 2.5) { float v = smoothstep(0.62, 0.36, x); s = mix(s, mix(lc, vec3(1), 0.5), 0.55 * v * v * gauss(p.y - halo.z, 150.0)); }
        else s = mix(s, lc, 0.8 * pow(sat(1.0 - length(vec2(735.0 - q.x, p.y)) / 74.0), 1.3));
        s = rimLight(s, g, n, 1.0, aa);
        c = mix(c, s, cover(g, aa) * sat(on * 3.0));
    }
    return c;
}

vec4 lid(vec2 q, float aa, float fy) {
    float out_ = rbox(q - vec2(0.0, 513.0), vec2(761.0, 513.0), 48.0, 2.5);
    if (out_ > aa) return vec4(0);
    vec2 p = vec2(q.x, 1000.0 - q.y);
    // Le bord en aluminium, puis le cadre noir.
    float edge = smoothstep(-3.6, -2.2, out_), up = sat(q.y / 1026.0);
    vec3 c = mix(vec3(0.0045), vec3(0.23, 0.24, 0.26) * (0.18 + 0.82 * up * up), edge);
    c += vec3(0.75, 0.82, 1.0) * sweep * edge * gauss(p.x - (sweep > 0.0 ? 0.0 : 0.0), 420.0) * step(500.0, q.y);
    float sd = rbox(p - vec2(0.0, 478.0), vec2(735.0, 478.0), 13.0, 2.4);
    if (sd < aa) {
        vec3 s = wall(p) * bright;
        s = island(p, s, aa);
        s = gesture(p, s, aa);
        // Vers le bas de l'image, le décor s'éteint pour laisser la place au texte.
        s *= mix(1.0, 0.018 + 0.982 * pow(smoothstep(0.86, 0.26, fy), 1.25), dusk);
        float nn = max(rbox(p - vec2(0.0, 0.0), vec2(NW, BAR), 9.0, 2.4), -p.y - 40.0);
        // Un filet de lumière dessine l'encoche dans le noir de l'introduction.
        float edgeN = exp(-pow(nn / 1.1, 2.0)) * smoothstep(-0.5, 2.0, p.y);
        s = mix(s, vec3(0), cover(nn, aa));
        s += sweep * edgeN * vec3(0.80, 0.88, 1.0) * (0.25 + 0.75 * gauss(p.x - (sin(T * 0.9 - 1.5) * 150.0), 70.0));
        s += sweep * 0.10 * vec3(0.35, 0.45, 0.9) * exp(-max(nn, 0.0) / 34.0) * cover(-nn, aa);
        float cam = length(p - vec2(0.0, 15.0));
        s += vec3(0.020, 0.024, 0.040) * smoothstep(4.6, 3.4, cam) + vec3(0.05, 0.07, 0.13) * gauss(length(p - vec2(-1.2, 13.7)), 0.9);
        c = mix(c, s, cover(sd, aa));
    }
    return vec4(c, cover(out_, aa));
}

vec4 deck(vec2 q, float aa) {
    float d = rbox(q - vec2(0.0, 550.0), vec2(763.0, 550.0), 48.0, 2.5);
    if (d > aa) return vec4(0);
    vec4 t = texture(deckTex, vec2(q.x / 1526.0 + 0.5, q.y / 1100.0));   // capot, lettres, reliefs
    vec3 glow = (wall(vec2(q.x * 0.9, 760.0)) * 0.65 + wall(vec2(q.x * 0.5, 430.0)) * 0.35) * bright;
    float fall = exp(-q.y / 430.0);
    vec3 lightIn = glow * (0.05 + 0.80 * fall) + vec3(0.10, 0.105, 0.12) * (0.55 + 0.45 * smoothstep(1100.0, 200.0, q.y));
    vec3 c = mix(vec3(0.035), vec3(0.74, 0.75, 0.78), t.r * t.r) * lightIn;
    c += t.b * lightIn * 0.30;
    c += t.g * (vec3(0.16) + vec3(0.72, 0.86, 1.0) * keys * 1.1);
    c += (1.0 - t.r) * step(q.y, 648.0) * keys * vec3(0.10, 0.15, 0.20) * t.a;
    c += vec3(0.9) * lightIn * exp(-pow((d + 1.8) / 1.4, 2.0)) * 0.5;
    // Le doigt, une lumière posée sur le trackpad.
    float f = length(q - finger.xy);
    c += finger.z * (vec3(1.0) * smoothstep(30.0, 22.0, f) * 0.85 + vec3(0.65, 0.80, 1.0) * (0.55 * exp(-f / 34.0) + 0.16 * exp(-f / 130.0)));
    c += finger.w * vec3(0.65, 0.80, 1.0) * 0.5 * exp(-pow((f - 30.0 - 110.0 * (1.0 - finger.w)) / 6.0, 2.0));
    return vec4(c, cover(d, aa));
}

void main() {
    vec2 px = gl_FragCoord.xy - R * 0.5; float fy = 1.0 - gl_FragCoord.y / R.y;
    vec3 d = normalize(Z * F + X * px.x + Y * px.y);
    vec3 N = vec3(0.0, tilt.x, tilt.y), V = vec3(0.0, tilt.y, -tilt.x);
    float tl = -dot(C, N) / dot(d, N), td = -C.y / d.y, tf = (1100.0 - C.z) / d.z;
    vec3 pl = C + d * tl, pd = C + d * td, pf = C + d * tf;
    vec2 ql = vec2(pl.x, dot(pl, V)), qd = pd.xz;
    vec2 fl = fwidth(ql), fd = fwidth(qd);
    float al = max(fl.x, fl.y), ad = max(fd.x, fd.y);
    vec3 c = vec3(0.0);
    vec3 mean = (P[0] + P[1] + P[4] + P[5]) * 0.25;
    vec2 a = px / R.y; c += aura * mean * (0.16 * exp(-dot(a * vec2(0.9, 1.5), a * vec2(0.9, 1.5)) * 3.2));
    if (deckOn > 0.5) {
        if (tf > 0.0 && pf.y < 0.0 && pf.y > -46.0 && abs(pf.x) < 755.0) { float y = -pf.y / 46.0; c = mix(vec3(0.10, 0.103, 0.115), vec3(0.012), smoothstep(0.0, 1.0, y)) * smoothstep(757.0, 690.0, abs(pf.x)) + vec3(0.12) * gauss(y, 0.05); }
        if (td > 0.0 && qd.y > -10.0) { vec4 k = deck(qd, ad); c = mix(c, k.rgb, k.a); }
    }
    if (tl > 0.0) { vec4 k = lid(ql, al, fy); c = mix(c, k.rgb, k.a); }
    // Un grain invisible, contre les bandes dans les dégradés.
    float gr = fract(52.9829189 * fract(dot(gl_FragCoord.xy + fract(T * 7.13) * 91.0, vec2(0.06711056, 0.00583715))));
    c = c / (1.0 + max(max(c.r, max(c.g, c.b)) - 1.0, 0.0));
    o = vec4(c + (gr - 0.5) * 1.6 / 255.0, 1.0);
}`;

// Le clavier (AZERTY, comme sur un MacBook français) et le trackpad, dessinés une fois pour toutes.
function deckTexture() {
  const k = 2, W = 1526, H = 1100, layer = () => { const c = document.createElement('canvas'); c.width = W * k; c.height = H * k; const g = c.getContext('2d', { willReadFrequently: true }); g.scale(k, k); g.fillStyle = '#000'; g.fillRect(0, 0, W, H); return g; };
  const body = layer(), ink = layer(), edge = layer(), halo = layer();
  body.fillStyle = '#b4b4b4'; body.fillRect(0, 0, W, H);
  const rr = (g, x, y, w, h, r) => { g.beginPath(); g.roundRect(x, y, w, h, r); };
  const U = 97, left = (W - 14.5 * U) / 2, top = 62;
  // Le creux du clavier.
  body.fillStyle = '#6a6a6a'; rr(body, left - 8, top - 8, 14.5 * U + 16, 6 * U + 4, 16); body.fill();
  halo.filter = 'blur(7px)';
  const key = (x, y, w, h, text, size = 25) => {
    body.fillStyle = '#000'; rr(body, x, y, w, h, 11); body.fill();
    halo.fillStyle = '#fff'; rr(halo, x - 7, y - 7, w + 14, h + 14, 14); halo.fill();
    edge.strokeStyle = 'rgba(255,255,255,.55)'; edge.lineWidth = 1.6; rr(edge, x + 1, y + 1, w - 2, h - 2, 10); edge.stroke();
    if (!text) return;
    ink.fillStyle = '#fff'; ink.textAlign = 'center'; ink.textBaseline = 'middle'; const rows = text.split('\n');
    rows.forEach((s, i) => { ink.font = `500 ${rows.length > 1 ? 21 : size}px Inter`; ink.fillText(s, x + w / 2, y + h / 2 + (rows.length > 1 ? (i ? 17 : -17) : 1)); });
  };
  const rows = [
    [['esc', 1.5, 17], ...Array.from({ length: 12 }, (_, i) => ['F' + (i + 1), 1, 16]), ['', 1]],
    [['@', 1], ...['1\n&', '2\né', '3\n"', "4\n'", '5\n(', '6\n§', '7\nè', '8\n!', '9\nç', '0\nà', '°\n)', '_\n-'].map(s => [s, 1]), ['⌫', 1.5]],
    [['⇥', 1.5], ...'AZERTYUIOP'.split('').map(s => [s, 1]), ['¨\n^', 1], ['*\n$', 1], ['↩', 1]],
    [['⇪', 1.75], ...'QSDFGHJKLM'.split('').map(s => [s, 1]), ['%\nù', 1], ['£\n`', 1.75]],
    [['⇧', 1.25], ['>\n<', 1], ...'WXCVBN'.split('').map(s => [s, 1]), ['?\n,', 1], ['.\n;', 1], ['/\n:', 1], ['+\n=', 1], ['⇧', 2.25]],
    [['fn', 1, 18], ['⌃', 1], ['⌥', 1], ['⌘', 1.25], ['', 5], ['⌘', 1.25], ['⌥', 1]]];
  rows.forEach((row, j) => { let x = left; for (const [t, w, size] of row) { key(x + 7, top + j * U + 7, w * U - 14, U - 14, t, size); x += w * U; }
    if (j === 5) { const h = (U - 18) / 2; key(x + 7, top + 5 * U + 7 + h + 4, U - 14, h, '◀', 13); key(x + U + 7, top + 5 * U + 7, U - 14, h, '▲', 13); key(x + U + 7, top + 5 * U + 7 + h + 4, U - 14, h, '▼', 13); key(x + 2 * U + 7, top + 5 * U + 7 + h + 4, U - 14, h, '▶', 13); } });
  // Le trackpad.
  body.fillStyle = '#ffffff'; rr(body, W / 2 - 316, 680, 632, 388, 18); body.fill();
  edge.strokeStyle = '#fff'; edge.lineWidth = 2; rr(edge, W / 2 - 316, 680, 632, 388, 18); edge.stroke();
  // L'encoche pour ouvrir l'écran.
  const px = g => g.getImageData(0, 0, W * k, H * k).data, a = px(body), b = px(ink), c = px(edge), h = px(halo), all = new Uint8Array(a.length);
  for (let i = 0; i < all.length; i += 4) { all[i] = a[i]; all[i + 1] = b[i]; all[i + 2] = c[i]; all[i + 3] = h[i]; }
  return { data: all, w: W * k, h: H * k };
}

class World {
  constructor(canvas, frag = FRAG) {
    const g = this.g = canvas.getContext('webgl2', { preserveDrawingBuffer: true, antialias: false, alpha: false });
    const make = (kind, src) => { const s = g.createShader(kind); g.shaderSource(s, src); g.compileShader(s); if (!g.getShaderParameter(s, g.COMPILE_STATUS)) throw new Error(g.getShaderInfoLog(s)); return s; };
    const p = this.p = g.createProgram();
    g.attachShader(p, make(g.VERTEX_SHADER, '#version 300 es\nin vec2 p; void main() { gl_Position = vec4(p, 0, 1); }')); g.attachShader(p, make(g.FRAGMENT_SHADER, frag)); g.linkProgram(p); g.useProgram(p);
    if (!g.getProgramParameter(p, g.LINK_STATUS)) throw new Error(g.getProgramInfoLog(p));
    g.bindBuffer(g.ARRAY_BUFFER, g.createBuffer()); g.bufferData(g.ARRAY_BUFFER, new Float32Array([-1, -1, 3, -1, -1, 3]), g.STATIC_DRAW);
    const at = g.getAttribLocation(p, 'p'); g.enableVertexAttribArray(at); g.vertexAttribPointer(at, 2, g.FLOAT, false, 0, 0);
    const t = deckTexture(); g.bindTexture(g.TEXTURE_2D, g.createTexture());
    g.texImage2D(g.TEXTURE_2D, 0, g.RGBA, t.w, t.h, 0, g.RGBA, g.UNSIGNED_BYTE, t.data); g.generateMipmap(g.TEXTURE_2D);
    g.texParameteri(g.TEXTURE_2D, g.TEXTURE_MIN_FILTER, g.LINEAR_MIPMAP_LINEAR); g.texParameteri(g.TEXTURE_2D, g.TEXTURE_WRAP_S, g.CLAMP_TO_EDGE); g.texParameteri(g.TEXTURE_2D, g.TEXTURE_WRAP_T, g.CLAMP_TO_EDGE);
    const ext = g.getExtension('EXT_texture_filter_anisotropic'); if (ext) g.texParameterf(g.TEXTURE_2D, ext.TEXTURE_MAX_ANISOTROPY_EXT, 8);
    this.loc = {};
  }
  set(name, v) {
    const g = this.g, l = this.loc[name] ??= g.getUniformLocation(this.p, name);
    if (typeof v === 'number') g.uniform1f(l, v);
    else if (Array.isArray(v[0])) g['uniform' + v[0].length + 'fv'](l, new Float32Array(v.flat()));
    else g['uniform' + v.length + 'fv'](l, new Float32Array(v));
  }
  draw(u) { for (const k in u) this.set(k, u[k]); this.g.viewport(0, 0, this.g.canvas.width, this.g.canvas.height); this.g.drawArrays(this.g.TRIANGLES, 0, 3); }
}

const add = (a, b, k = 1) => a.map((v, i) => v + b[i] * k), dot = (a, b) => a.reduce((s, v, i) => s + v * b[i], 0);
const cross = (a, b) => [a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0]], unit = a => { const l = Math.hypot(...a); return a.map(v => v / l); };

/// Une caméra se décrit depuis l'écran : le point visé (x, y en points ; z pour viser le clavier), le grossissement s, et l'angle d'où on regarde.
function camera({ x, y, z = 0, s, yaw = 0, pitch = 0, roll = 0 }, W, H) {
  const sa = Math.sin(SCREEN.tilt), ca = Math.cos(SCREEN.tilt), N = [0, sa, ca], V = [0, ca, -sa], X0 = [1, 0, 0];
  const F = H * 1.9, D = F / s, at = add([x, 0, z], V, SCREEN.h + SCREEN.below - y);
  const from = add(add(add([0, 0, 0], N, Math.cos(pitch) * Math.cos(yaw)), V, Math.sin(pitch)), X0, Math.sin(yaw) * Math.cos(pitch));
  const C = add(at, from, D), Z = from.map(v => -v); let X = unit(cross(Z, V)), Y = cross(X, Z);
  const cr = Math.cos(roll), sr = Math.sin(roll), X2 = add(X.map(v => v * cr), Y, sr), Y2 = add(Y.map(v => v * cr), X, -sr); X = X2; Y = Y2;
  return seen(C, X, Y, Z, F, W, H);
}
/// Ce que voit une caméra : le plan de l'écran vers l'image, c'est-à-dire ce que le CSS doit appliquer à l'interface.
function seen(C, X, Y, Z, F, W, H) {
  const sa = Math.sin(SCREEN.tilt), ca = Math.cos(SCREEN.tilt), V = [0, ca, -sa], X0 = [1, 0, 0];
  const O = add([0, 0, 0], V, SCREEN.h + SCREEN.below), rel = add(O, C, -1), down = V.map(v => -v);
  const row = A => [dot(A, X0), dot(A, down), dot(A, rel)], a = row(X), b = row(Y), c = row(Z), h = i => c[i];
  const m = [0, 1, 2].map(i => [F * a[i] + W / 2 * h(i), -F * b[i] + H / 2 * h(i), h(i)]);
  const css = z => { const k = 1 / m[2][2], e = i => m[i].map(v => v * k / (i < 2 ? z : 1)), [p, q, r] = [e(0), e(1), e(2)]; return `matrix3d(${[p[0], p[1], 0, p[2], q[0], q[1], 0, q[2], 0, 0, 1, 0, r[0], r[1], 0, r[2]].map(v => v.toFixed(10)).join(',')})`; };
  return { C, X, Y, Z, F, tilt: [sa, ca], css, at: (px, py) => { const w = m[0][2] * px + m[1][2] * py + m[2][2]; return [(m[0][0] * px + m[1][0] * py + m[2][0]) / w, (m[0][1] * px + m[1][1] * py + m[2][1]) / w]; } };
}
