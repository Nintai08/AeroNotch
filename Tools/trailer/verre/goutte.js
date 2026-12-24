// La goutte, en trois dimensions : un rayon par pixel, qui traverse le verre, s'y courbe et en ressort.
// Trois plans : elle pend sous l'encoche, elle tombe vers la surface, elle la frappe.
const GOUTTE = `#version 300 es
precision highp float;
out vec4 o;
uniform vec2 R, jit; uniform vec3 C, X, Y, Z; uniform float F, T, mode, s, focus, lens, glow, turn, drift, ior;
uniform vec4 hang, ball;
float sat(float x) { return clamp(x, 0.0, 1.0); }
float hash(float n) { return fract(sin(n * 12.9898) * 43758.5453); }
float smin(float a, float b, float k) { float h = max(k - abs(a - b), 0.0) / k; return min(a, b) - h * h * k * 0.25; }

// ───── Les formes ─────
float slab(vec3 p) { vec3 q = abs(p - vec3(0.0, 4.75, 0.0)) - vec3(5.0, 1.75, 1.75) + 0.5; return length(max(q, 0.0)) + min(max(q.x, max(q.y, q.z)), 0.0) - 0.5; }
float egg(vec3 p, float r, float e) { vec3 a = vec3(r / sqrt(e), r * e, r / sqrt(e)); float k = length(p / a); return (k - 1.0) * min(a.x, a.y) * (0.6 + 0.4 * min(k, 1.0)); }
float crownRadius(float t) { return 0.62 + 1.62 * pow(max(t, 0.0), 0.52); }
float crownHeight(float t) { return 4.9 * t * exp(-t * 1.02); }
float sea(vec3 p) {
    float r = length(p.xz), h = 0.012 * sin(p.x * 1.7 + T * 1.3) * sin(p.z * 1.3 - T);
    if (s < 0.0) return p.y - h;
    float Rk = crownRadius(s), Hk = crownHeight(s);
    h -= 0.85 * sat(s * 7.0) * exp(-s * 0.8) * smoothstep(Rk, Rk * 0.25, r);
    float out_ = max(r - Rk, 0.0); h += 0.13 * sat(s * 5.0) * exp(-s * 0.35) * sin(out_ * 5.2 - s * 5.5) * exp(-out_ * 0.42) * smoothstep(0.0, 0.5, out_);
    float d = p.y - h;
    if (r > Rk + 3.2 || p.y > Hk * 1.9 + 1.2) return d * 0.8;
    // La couronne : une nappe évasée, un bourrelet, des pointes, et les gouttelettes qui s'en détachent.
    float a = atan(p.z, p.x), n = 13.0, w = a * n + 1.1 * sin(a * 2.0 + 1.0) + 0.7 * sin(a * 5.0), base = 0.5 + 0.5 * cos(w), tip = pow(base, 2.2);
    float H = Hk * (0.60 + 0.44 * tip) * (1.0 + 0.10 * sin(a * 3.0 + 0.5)), y = clamp(p.y, -0.3, H), up = max(y, 0.0) / max(Hk, 0.05), at = Rk + 0.46 * Hk * pow(up, 1.7), th = mix(0.17, 0.045, sat(up * 1.3)) * exp(-s * 0.25);
    // Entre deux pointes le bord est en pente : la distance verticale se corrige d'autant.
    float inc = Hk * 0.48 * pow(base, 1.2) * sin(w) * n / max(r, 0.4), fix = inversesqrt(1.0 + inc * inc);
    float c = length(vec2(r - at, (p.y - y) * fix)) - th;
    c = smin(c, length(vec2(r - at, (p.y - H) * fix)) - (0.055 + 0.085 * tip) * sat(s * 6.0), 0.16);
    float sec = 6.2832 / n, id = floor(a / sec + 0.5);
    for (float j = -1.0; j < 1.5; j++) { float k = mod(id + j, n), ds = s - 0.16 - 0.34 * hash(k + 3.0); if (ds <= 0.0) continue; float an = (id + j) * sec + 0.34 * (hash(k) - 0.5), rr = crownRadius(s) + 0.50 * Hk + (0.35 + 0.55 * hash(k + 7.0)) * ds, yy = crownHeight(0.16 + 0.34 * hash(k + 3.0)) * 1.0 + (2.3 + 1.1 * hash(k + 5.0)) * ds - 1.25 * ds * ds, rad = 0.055 + 0.085 * hash(k + 9.0); c = smin(c, length(p - vec3(cos(an) * rr, yy, sin(an) * rr)) - rad, 0.14); }
    return smin(d, c, 0.42) * 0.55;
}
float glassAt(vec3 p) {
    float d = 1e3;
    if (hang.y > 0.01) { vec3 q = p - vec3(0.0, hang.x, 0.0); d = smin(egg(q, hang.y, hang.w), egg(p - vec3(0.0, 3.02, 0.0), 1.0, 0.24) - 0.02, hang.z); }
    if (ball.y > 0.01) d = min(d, egg(p - vec3(0.0, ball.x, 0.0), ball.y, ball.z));
    return d;
}
vec3 glassN(vec3 p) { vec2 e = vec2(0.0015, -0.0015); return normalize(e.xyy * glassAt(p + e.xyy) + e.yyx * glassAt(p + e.yyx) + e.yxy * glassAt(p + e.yxy) + e.xxx * glassAt(p + e.xxx)); }
vec3 seaN(vec3 p) { vec2 e = vec2(1.0, -1.0) * mix(0.005, 0.020, smoothstep(0.1, 0.5, p.y)); return normalize(e.xyy * sea(p + e.xyy) + e.yyx * sea(p + e.yyx) + e.yxy * sea(p + e.yxy) + e.xxx * sea(p + e.xxx)); }
vec3 slabN(vec3 p) { vec2 e = vec2(0.002, -0.002); return normalize(e.xyy * slab(p + e.xyy) + e.yyx * slab(p + e.yyx) + e.yxy * slab(p + e.yxy) + e.xxx * slab(p + e.xxx)); }

// ───── La lumière ───── Un studio noir, trois boîtes à lumière, et loin derrière, les plis du fond d'écran.
float window(vec3 d, vec3 n, vec3 up, vec2 size, float soft_) { float k = dot(d, n); if (k < 0.02) return 0.0; vec3 u = normalize(cross(up, n)), v = cross(n, u); vec2 q = abs(vec2(dot(d, u), dot(d, v)) / k) - size; float e = length(max(q, 0.0)) + min(max(q.x, q.y), 0.0); return smoothstep(soft_, -soft_, e); }
vec3 folds(vec2 p) {
    float t = T * 0.10; vec2 u = mat2(0.82, -0.57, 0.57, 0.82) * p * 0.19;
    u.x += 0.30 * sin(u.y * 1.7 + t * 1.9 + 0.6) + 0.10 * sin(u.y * 4.1 - t * 2.3 + 1.0); u.y += 0.26 * sin(u.x * 1.9 - t * 1.6);
    float f = u.x * 1.55 + 0.42 * sin(u.y * 1.8 + t) + 0.1, a = fract(f), k = smoothstep(0.0, 0.80, a) * smoothstep(1.0, 0.86, a), b = fract(f * 0.73 + 0.31), k2 = smoothstep(0.0, 0.86, b) * smoothstep(1.0, 0.88, b);
    return vec3(0.006, 0.011, 0.026) + vec3(0.060, 0.120, 0.300) * k * k + vec3(0.16, 0.30, 0.62) * pow(k, 5.0) + vec3(0.42, 0.20, 0.52) * 0.55 * pow(k2, 6.0);
}
vec3 back(vec3 d) { vec2 q = d.xy / max(0.35, abs(d.z)) + vec2(drift, 0.0); float g = exp(-dot(d.xy * vec2(1.5, 2.2), d.xy * vec2(1.5, 2.2)) * 1.5); return folds(q * 4.1 + vec2(1.2, 0.4)) * (0.05 + 0.85 * g) * glow * step(d.z, 0.4) + vec3(0.003, 0.005, 0.011); }
vec3 env(vec3 d) {
    float c = cos(turn), t = sin(turn); d.xz = mat2(c, t, -t, c) * d.xz;
    vec3 l = back(d);
    l += vec3(0.95, 1.0, 1.10) * 7.0 * window(d, normalize(vec3(-0.86, 0.34, 0.22)), vec3(0, 1, 0), vec2(0.16, 0.95), 0.05);
    l += vec3(0.38, 0.62, 1.25) * 4.2 * window(d, normalize(vec3(0.80, 0.18, -0.42)), vec3(0, 1, 0), vec2(0.10, 1.25), 0.06);
    l += vec3(1.25, 0.62, 0.48) * 2.4 * window(d, normalize(vec3(0.62, -0.10, 0.60)), vec3(0, 1, 0), vec2(0.05, 0.60), 0.05);
    l += vec3(0.75, 0.85, 1.0) * 1.7 * window(d, normalize(vec3(0.05, 1.0, -0.35)), vec3(0, 0, 1), vec2(0.85, 0.22), 0.12);
    return l;
}
float fres(float c, float f0) { return f0 + (1.0 - f0) * pow(1.0 - sat(c), 5.0); }
// Ce que voit un rayon sorti du verre : la dalle noire si elle le coupe, sinon le studio ou la surface.
vec3 beyond(vec3 p, vec3 d) {
    if (mode < 0.5 && d.y > 0.02) { vec3 h = p + d * ((3.0 - p.y) / d.y); if (abs(h.x) < 5.0 && abs(h.z) < 1.75 && h.y >= p.y) return env(reflect(d, vec3(0, -1, 0))) * 0.04; }
    if (mode > 0.5 && d.y < -0.02) { vec3 h = p + d * (-p.y / d.y); vec3 n = vec3(0, 1, 0); return mix(folds(h.xz * 0.72) * glow * exp(-dot(h.xz, h.xz) * 0.022), env(reflect(d, n)), fres(-d.y, 0.03)); }
    return env(d);
}
vec3 throughGlass(vec3 p, vec3 d, vec3 n, bool full) {
    float f = fres(dot(-d, n), 0.04); vec3 c = beyond(p + n * 0.01, reflect(d, n)) * f, di = refract(d, n, 1.0 / 1.45), q = p - n * 0.02; float t = 0.02;
    for (int i = 0; i < (full ? 44 : 20); i++) { float e = -glassAt(q + di * t); if (e < 0.002 || t > 6.0) break; t += max(e, 0.006); }
    q += di * t; vec3 m = -glassN(q), r = refract(di, m, 1.46 + ior), body = exp(-t * vec3(0.16, 0.07, 0.025));
    if (dot(r, r) < 0.01) return c + (1.0 - f) * body * env(reflect(di, m)) * 0.85;
    vec3 a = refract(di, m, 1.434 + ior), b = refract(di, m, 1.486 + ior); if (dot(b, b) < 0.01) b = r;
    vec3 g = full ? vec3(beyond(q, a).r, beyond(q, r).g, beyond(q, b).b) : beyond(q, r);
    return c + (1.0 - f) * body * g;
}

void main() {
    vec2 px = gl_FragCoord.xy - R * 0.5 + jit; vec3 d = normalize(Z * F + X * px.x + Y * px.y), c = back(d); float t = 0.0, far = 40.0; int hit = 0;
    float top = mode < 0.5 ? 1e3 : max(ball.y > 0.01 ? ball.x + ball.y * 1.4 : 0.1, s > 0.0 ? crownHeight(min(s, 1.0)) * 1.25 + 1.5 : 0.1);
    if (mode > 0.5) { if (C.y > top) { if (d.y > -0.001) far = 0.0; else t = (C.y - top) / -d.y; } else if (d.y > 0.001) far = min(far, (top - C.y) / d.y); }
    else if (d.y < 0.0 && C.y < hang.x - hang.y * 1.4 && C.y < ball.x - ball.y * 1.4) far = 0.0;
    for (int i = 0; i < 170; i++) {
        if (t > far) break;
        vec3 p = C + d * t; float g = glassAt(p) * 0.9, b = mode < 0.5 ? slab(p) : 1e3, w = mode > 0.5 ? sea(p) : 1e3, m = min(g, min(b, w));
        if (m < 0.0008 * (1.0 + t * 0.4)) { hit = m == g ? 1 : m == b ? 2 : 3; break; }
        t += m;
    }
    vec3 p = C + d * t;
    if (hit == 1) c = throughGlass(p, d, glassN(p), true);
    else if (hit == 2) { vec3 n = slabN(p), r = reflect(d, n); c = env(r) * fres(dot(-d, n), 0.035) * 0.8 + vec3(0.002);
        // La lumière que la goutte concentre sur la dalle.
        if (hang.y > 0.01) c += vec3(0.30, 0.45, 0.80) * 0.05 * exp(-dot(p.xz, p.xz) * 0.35) * hang.y * glow; }
    else if (hit == 3) {
        vec3 n = seaN(p), r = reflect(d, n); float f = fres(dot(-d, n), 0.035); vec3 mir = env(r);
        if (ball.y > 0.01) { float u = 0.05; for (int i = 0; i < 48; i++) { float e = glassAt(p + r * u); if (e < 0.004) { vec3 q = p + r * u; mir = throughGlass(q, r, glassN(q), false); break; } u += e; if (u > 14.0) break; } }
        // Sous la surface, l'écran : ses plis, déformés par les vagues.
        vec3 w = refract(d, n, 1.0 / 1.34); vec2 at = p.xz + w.xz / max(0.25, -w.y) * (1.1 + p.y);
        vec3 deep = folds(at * 0.72 + vec2(0.4, 0.9)) * glow * (0.10 + 0.95 * exp(-dot(at, at) * 0.030)); float thin = sat(p.y * 0.9);
        deep = mix(deep, env(refract(d, n, 1.0 / 1.25)) * 0.55 + deep * 0.3, thin);       // La couronne, elle, est translucide.
        if (ball.y > 0.01) deep *= 1.0 - 0.55 * exp(-dot(p.xz, p.xz) * 1.1) * exp(-ball.x * 0.35);
        c = mix(deep, mir, f) + vec3(0.8, 0.9, 1.0) * 0.10 * thin * f;
        c = mix(c, back(d) * 0.8, smoothstep(12.0, 34.0, t));
    }
    o = vec4(min(c, vec3(7.0)), clamp((hit == 0 ? 40.0 : t) / focus - 1.0, -1.0, 1.0) * lens);
}`;
