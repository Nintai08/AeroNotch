// La goutte, posée dans la scène du Mac : un rayon par pixel, qui traverse le verre, s'y courbe, et retombe sur l'écran.
// Elle pend au-dessus de l'encoche, tombe à la verticale, frappe l'écran ; sa couronne se couche sur le contour de la barre.
// Repère de l'écran : x à droite, y qui en sort, z vers le bas ; l'origine est le point d'impact, l'unité vaut U points.
const GOUTTE = `#version 300 es
precision highp float;
out vec4 o;
uniform sampler2D A, M;   // Le Mac tel que la caméra le voit ; son écran, vu de face.
uniform vec2 R, jit, tilt; uniform vec3 C, X, Y, Z, O, lo, hi; uniform float F, T, U, spot, s, high, focus, lens, turn, ior;
uniform vec4 foot, ball, hang, drops[13]; uniform float calm, haze, lumen; uniform vec3 glow;
float sat(float x) { return clamp(x, 0.0, 1.0); }
float smin(float a, float b, float k) { float h = max(k - abs(a - b), 0.0) / k; return min(a, b) - h * h * k * 0.25; }
float rbox(vec2 p, vec2 b, float r) { vec2 q = abs(p) - b + r; return min(max(q.x, q.y), 0.0) + length(max(q, 0.0)) - r; }
vec3 toWorld(vec3 p) { return vec3(p.x, p.y * tilt.x - p.z * tilt.y, p.y * tilt.y + p.z * tilt.x); }
vec3 toLocal(vec3 w) { return vec3(w.x, w.y * tilt.x + w.z * tilt.y, w.z * tilt.x - w.y * tilt.y); }

// ───── Les formes ─────
float egg(vec3 p, float r, float e) { vec3 a = vec3(r / sqrt(e), r * e, r / sqrt(e)); float k = length(p / a); return (k - 1.0) * min(a.x, a.y) * (0.6 + 0.4 * min(k, 1.0)); }
float edge() { return -(spot + 22.0) / U; }   // Le haut du capot : au-delà, il n'y a plus d'écran.
// La pellicule de liquide sur l'écran, et la couronne qui s'élève du contour foot (demi-largeur, demi-hauteur, arrondi, présence).
float sheet(vec3 p) {
    float sd = rbox(p.xz, foot.xy, foot.z), out_ = max(sd, 0.0), in_ = max(-sd, 0.0), front = s * 7.0;
    float h = calm * 0.12 * sin(out_ * 5.0 - s * 9.0) * exp(-out_ * 0.55) * smoothstep(0.0, 0.5, out_) * smoothstep(front, front - 1.4, out_) * (1.0 - smoothstep(2.6, 4.0, out_));
    h += calm * 0.035 * sin(p.x * 3.1 + s * 9.0) * sin(p.z * 3.7 - s * 7.0) * smoothstep(0.1, 0.7, in_);
    float d = max(p.y - h, edge() - p.z), v = foot.w;
    if (v < 0.01 || sd > 3.4 || p.y > high * 1.9 + 3.0) return d * 0.8;
    // a : le chemin parcouru le long du contour, ramené à un tour. Les pointes restent régulières quand le cercle devient barre.
    vec2 b = p.xz / foot.xy; float m = max(max(abs(b.x), abs(b.y)), 0.02); b = abs(b) / m; float a = 1.5708 * (b.x > b.y ? foot.y * b.y : foot.y + foot.x * (1.0 - b.x)) / (foot.x + foot.y); if (p.x < 0.0) a = 3.14159 - a; if (p.z < 0.0) a = -a;
    float n = 13.0, w = a * n + 1.1 * sin(a * 2.0 + 1.0) + 0.7 * sin(a * 5.0), base = 0.5 + 0.5 * cos(w), tip = pow(base, 2.2);
    // La goutte tombe à la verticale sur un écran penché : la couronne monte plus haut vers le bas de l'écran.
    float H = high * (0.60 + 0.44 * tip) * (1.0 + 0.10 * sin(a * 3.0 + 0.5) + 0.16 * sin(a)), y = clamp(p.y, -0.3, H), up = max(y, 0.0) / max(high, 0.05), at = 0.46 * high * pow(up, 1.7), th = mix(0.16, 0.045, sat(up * 1.3)) * v;
    float inc = high * 0.48 * pow(base, 1.2) * sin(w) * n * 1.9 / ((foot.x + foot.y) * max(m, 0.35)), fix = inversesqrt(1.0 + inc * inc);
    float c = length(vec2(sd - at, (p.y - y) * fix)) - th;
    c = smin(c, length(vec2(sd - at, (p.y - H) * fix)) - (0.05 + 0.085 * tip) * sat(s * 6.0) * v, 0.16);
    for (int i = 0; i < 13; i++) if (drops[i].w > 0.004) c = smin(c, length(p - drops[i].xyz) - drops[i].w, 0.12);
    return smin(d, c, 0.40 * v + 0.002) * mix(0.55, 0.8, smoothstep(2.2, 3.4, sd));   // Le même pas de part et d'autre de la limite : sans quoi un fil s'y dessine.
}
float liquid(vec3 p) {
    float d = 1e3; vec3 w = toWorld(p);
    if (ball.w > 0.5) d = egg(w - vec3(0.0, ball.x, 0.0), ball.y, ball.z);
    if (hang.z > 0.01) d = smin(d, egg(w - vec3(0.0, hang.x, 0.0), 1.0, 0.24) - 0.02, hang.y);
    d *= 0.9;
    if (foot.w > 0.001) d = min(d, sheet(p));
    return d;
}
vec3 slope(vec3 p) { vec2 e = vec2(1.0, -1.0) * (foot.w > 0.001 ? mix(0.006, 0.018, smoothstep(0.1, 0.5, p.y)) : 0.0015); return normalize(e.xyy * liquid(p + e.xyy) + e.yyx * liquid(p + e.yyx) + e.yxy * liquid(p + e.yxy) + e.xxx * liquid(p + e.xxx)); }

// ───── La lumière ───── Le noir, quatre boîtes à lumière, et l'écran du Mac.
float window(vec3 d, vec3 n, vec3 up, vec2 size, float soft_) { float k = dot(d, n); if (k < 0.02) return 0.0; vec3 u = normalize(cross(up, n)), v = cross(n, u); vec2 q = abs(vec2(dot(d, u), dot(d, v)) / k) - size; float e = length(max(q, 0.0)) + min(max(q.x, q.y), 0.0); return smoothstep(soft_, -soft_, e); }
vec3 env(vec3 l) {
    vec3 d = toWorld(l); float c = cos(turn), t = sin(turn); d.xz = mat2(c, t, -t, c) * d.xz;
    vec3 e = vec3(0.004, 0.007, 0.016) + vec3(0.040, 0.085, 0.215) * haze * exp(-dot(d.xy * vec2(0.9, 1.5), d.xy * vec2(0.9, 1.5)) * 1.1) * smoothstep(0.3, -0.3, d.z);
    e += glow * smoothstep(0.05, -0.75, d.y) * haze;   // L'écran, en bas, éclaire tout ce qui le survole.
    e += vec3(0.95, 1.0, 1.10) * 7.0 * window(d, normalize(vec3(-0.86, 0.34, 0.22)), vec3(0, 1, 0), vec2(0.16, 0.95), 0.05);
    e += vec3(0.38, 0.62, 1.25) * 4.2 * window(d, normalize(vec3(0.80, 0.18, -0.42)), vec3(0, 1, 0), vec2(0.10, 1.25), 0.06);
    e += vec3(1.25, 0.62, 0.48) * 2.4 * window(d, normalize(vec3(0.62, -0.10, 0.60)), vec3(0, 1, 0), vec2(0.05, 0.60), 0.05);
    e += vec3(0.75, 0.85, 1.0) * 1.7 * window(d, normalize(vec3(0.05, 1.0, -0.35)), vec3(0, 0, 1), vec2(0.85, 0.22), 0.12);
    return e * lumen;   // lumen : la lumière qui trouve la goutte, dans le noir.
}
float fres(float c, float f0) { return f0 + (1.0 - f0) * pow(1.0 - sat(c), 5.0); }
bool onLid(vec2 q) { return abs(q.x) * U < 757.0 && q.y > edge() && q.y * U + spot < 996.0; }
vec3 screenAt(vec2 q) { return texture(M, vec2(q.x * U / 1600.0 + 0.5, 1.0 - (q.y * U + spot + 60.0) / 1060.0)).rgb; }
vec3 beyond(vec3 p, vec3 d) { if (d.y < -0.01) { vec2 q = p.xz - d.xz * max(p.y, 0.0) / d.y; if (onLid(q)) return screenAt(q) * 1.15 + env(reflect(d, vec3(0, 1, 0))) * 0.05; } return env(d); }
// Un rayon entre dans le verre, le traverse, en ressort ou touche l'écran.
vec3 through(vec3 p, vec3 d, vec3 n, int steps) {
    float f = fres(dot(-d, n), 0.04); vec3 c = beyond(p + n * 0.01, reflect(d, n)) * f, di = refract(d, n, 1.0 / 1.45), q = p - n * 0.02; float t = 0.02; bool down = false;
    for (int i = 0; i < steps; i++) { vec3 a = q + di * t; if (foot.w > 0.001 && a.y < 0.0 && a.z > edge()) { down = true; break; } float e = -liquid(a); if (e < 0.002 || t > 7.0) break; t += max(e, 0.006); }
    q += di * t; vec3 body = exp(-t * vec3(0.16, 0.07, 0.025));
    if (down) return c + (1.0 - f) * body * screenAt(q.xz);
    vec3 m = -slope(q), r = refract(di, m, 1.46 + ior); if (dot(r, r) < 0.01) return c + (1.0 - f) * body * env(reflect(di, m)) * 0.85;
    vec3 a = refract(di, m, 1.434 + ior), b = refract(di, m, 1.486 + ior); if (dot(b, b) < 0.01) b = r;
    return c + (1.0 - f) * body * vec3(beyond(q, a).r, beyond(q, r).g, beyond(q, b).b);
}
// La goutte dans le reflet de l'écran : elle vient à la rencontre d'elle-même.
vec3 mirror(vec3 p, vec3 r) {
    if (ball.w < 0.5) return vec3(0);
    vec3 b = toLocal(vec3(0.0, ball.x, 0.0)), k = b - p; float along = dot(k, r); if (along < 0.0 || dot(k, k) - along * along > ball.y * ball.y * 1.8) return vec3(0);
    float t = max(along - ball.y * 1.5, 0.02); for (int i = 0; i < 40; i++) { vec3 q = p + r * t; float e = liquid(q); if (e < 0.004) return through(q, r, slope(q), 24); t += e; if (t > along + 3.0) break; }
    return vec3(0);
}
vec2 seen(vec3 l) { vec3 w = O + toWorld(l) * U - C; float z = max(dot(w, Z), 1.0); return vec2(dot(w, X), dot(w, Y)) * F / z / R + 0.5 - jit / R; }

void main() {
    vec2 px = gl_FragCoord.xy - R * 0.5 + jit; vec3 d = toLocal(normalize(Z * F + X * px.x + Y * px.y)), c = toLocal(C - O) / U, up = vec3(0, 1, 0);
    vec4 base = texture(A, gl_FragCoord.xy / R); vec3 col = base.rgb; float blur = base.a;
    // Le point de l'écran derrière ce pixel.
    float tf = d.y < -0.001 ? -c.y / d.y : -1.0; vec3 p0 = c + d * tf; bool lid = tf > 0.0 && onLid(p0.xz);
    // Ce que la goutte fait à l'écran avant de le toucher : son ombre, la lumière qu'elle concentre, son reflet.
    if (lid && ball.w > 0.5) {
        float gap = max(ball.x - ball.y, 0.0), r2 = dot(p0.xz, p0.xz), near = exp(-gap * 0.42);
        col *= 1.0 - 0.62 * near * exp(-r2 / (0.9 + 0.35 * gap)); col += vec3(0.55, 0.75, 1.15) * 0.9 * near * near * exp(-r2 * 9.0 / (0.6 + gap)) + vec3(0.30, 0.45, 0.80) * 0.16 * near * exp(-abs(sqrt(r2) - 0.9 - 0.22 * gap) * 5.0);
        col += mirror(p0 + up * 0.002, reflect(d, up)) * (fres(-d.y, 0.05) + 0.015);
    }
    vec3 a = (lo - c) / d, b = (hi - c) / d, mn = min(a, b), mx = max(a, b); float t = max(max(mn.x, mn.y), max(mn.z, 0.0)), far = min(mx.x, min(mx.y, mx.z)); bool hit = false;
    if (t < far) for (int i = 0; i < 150; i++) { float e = liquid(c + d * t); if (e < 0.0007 * (1.0 + t * 0.12)) { hit = true; break; } t += e; if (t > far) break; }
    if (hit) {
        vec3 p = c + d * t, n = slope(p); float solid = foot.w > 0.001 && ball.w < 0.5 ? smoothstep(0.03, 0.22, p.y) : foot.w > 0.001 ? smoothstep(0.03, 0.10, p.y) : 1.0;
        vec3 glass = vec3(0), film = col;
        if (solid > 0.0) glass = through(p, d, n, 40);
        if (solid < 1.0) {
            vec3 w = refract(d, n, 1.0 / 1.34), wf = refract(d, up, 1.0 / 1.34); vec2 q = p0.xz + (w.xz / max(0.2, -w.y) - wf.xz / max(0.2, -wf.y)) * 0.75, uv = seen(vec3(q.x, 0.0, q.y));
            film = all(greaterThan(uv, vec2(0.002))) && all(lessThan(uv, vec2(0.998))) ? texture(A, uv).rgb : screenAt(q);
            float k = smoothstep(0.0, 0.20, length(n.xz)); film += k * fres(dot(-d, n), 0.045) * env(reflect(d, n)) * 1.3;
        }
        film = mix(col, film, smoothstep(0.03, 0.30, p.z - edge()));
        if (ball.w < 0.5) solid *= smoothstep(0.0, 0.45, foot.w);   // À la fin, elle se fond dans la barre.
        col = mix(film, glass, solid); blur = mix(blur, clamp(t * U / focus - 1.0, -1.0, 1.0) * lens, solid);
    }
    o = vec4(min(col, vec3(7.0)), blur);
}`;
