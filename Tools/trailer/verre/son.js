// Le son du film lent : presque pas de musique, un travail de bruitage. Tout est calculé ici, sans aucun enregistrement.
//   node son.js <reperes.json> <son.wav>
// Trois familles : le grave (l'espace), le verre (l'objet), l'air (le mouvement). Et le silence, qui compte autant.
const fs = require('fs'), SR = 48000, LENGTH = 67, N = SR * LENGTH, TAU = Math.PI * 2;
const cues = JSON.parse(fs.readFileSync(process.argv[2]));
const clamp = (x, a = 0, b = 1) => Math.min(b, Math.max(a, x)), mix = (a, b, k) => a + (b - a) * k, smooth = (t, a, b) => { const x = clamp((t - a) / (b - a)); return x * x * (3 - 2 * x); };
let seed = 7; const rnd = () => { seed = (seed * 1664525 + 1013904223) >>> 0; return seed / 2147483648 - 1; };
const midi = n => 440 * Math.pow(2, (n - 69) / 12);
/// Un filtre à état variable : 'l' grave, 'h' aigu, 'b' bande.
class Filter { constructor() { this.a = 0; this.b = 0; } run(x, hz, q = .7, kind = 'l') { const g = Math.tan(Math.PI * Math.min(hz, SR * .45) / SR), k = 1 / q, a1 = 1 / (1 + g * (g + k)), v3 = x - this.b, v1 = a1 * (this.a + g * v3), v2 = this.b + g * v1; this.a = 2 * v1 - this.a; this.b = 2 * v2 - this.b; return kind === 'l' ? v2 : kind === 'b' ? v1 * k : x - k * v1 - v2; } }
const bus = () => [new Float32Array(N), new Float32Array(N)], dry = bus(), hall = bus();
/// Pose un son : f(x) rend une valeur, ou [gauche, droite]. `wet` : ce qui part dans la salle.
function put(t, len, gain, f, { pan = 0, wet = .4, fade = .02 } = {}) {
  const s = Math.round(t * SR), n = Math.round(len * SR), moving = typeof pan === 'function';
  for (let i = 0; i < n; i++) { const x = i / SR, v = f(x), at = s + i; if (at < 0 || at >= N) continue; const e = gain * Math.min(1, (len - x) / fade), p = moving ? pan(x) : pan, l = Array.isArray(v) ? v[0] : v, r = Array.isArray(v) ? v[1] : v, gl = Math.cos((p + 1) * Math.PI / 4) * 1.414, gr = Math.sin((p + 1) * Math.PI / 4) * 1.414;
    dry[0][at] += l * e * gl * (1 - wet * .5); dry[1][at] += r * e * gr * (1 - wet * .5); hall[0][at] += l * e * gl * wet; hall[1][at] += r * e * gr * wet; }
}

// ───────────── Le grave ─────────────
/// Un impact de cinéma : une chute dans l'extrême grave, un corps que les petits haut-parleurs savent rendre, un gong lointain, et l'air déplacé.
function impact(t, g = 1, { low = 30, long = 5, metal = 1 } = {}) {
  let p = 0, q = 0; const f = new Filter(), h = new Filter(), a = new Filter();
  put(t, long, .95 * g, x => { p += (low + 78 * Math.exp(-x * 9)) / SR; q += (low * 3.1 + 150 * Math.exp(-x * 12)) / SR; return Math.tanh(1.9 * Math.sin(TAU * p) * Math.exp(-x * 1.15)) * .66 + Math.tanh(3.2 * Math.sin(TAU * q) * Math.exp(-x * 1.5)) * .46 * Math.exp(-x * 1.1); }, { wet: .22, fade: 1.2 });
  put(t, 1.6, 1.5 * g, x => f.run(rnd(), 330 * Math.exp(-x * 2) + 60, 1.1) * Math.exp(-x * 5) * Math.min(1, x / .003), { wet: .6 });
  put(t, .25, .30 * g, x => h.run(rnd(), 1700, .8, 'b') * Math.exp(-x * 34), { wet: .7 });
  put(t - .02, 3.2, .16 * g, x => a.run(rnd(), 700 + 2600 * Math.exp(-x * 2.2), .6) * Math.min(1, x / .05) * Math.exp(-x * 1.7), { wet: .8, fade: .6 });
  if (metal) for (const [r, v, d] of [[1, 1, .42], [1.51, .7, .5], [2.03, .55, .62], [2.74, .42, .75], [3.76, .30, .95], [5.4, .18, 1.3], [7.13, .10, 1.8]]) { const w = TAU * 73.4 * r, w2 = w * (1 + .0022 / r); put(t, 7, .12 * g * metal * v, x => [Math.sin(w * x) * Math.exp(-x * d), Math.sin(w2 * x + .7) * Math.exp(-x * d)].map(v => v * Math.min(1, x / .02)), { wet: .75, fade: 1.5 }); }
}
/// Une nappe grave, à peine une note. `shape(x)` donne sa force.
function drone(t, len, notes, g, shape, open = 260) {
  for (const n of notes) { const hz = midi(n), ph = Array.from({ length: 6 }, () => Math.abs(rnd())), dt = [-.09, -.04, 0, .03, .07, .11].map(c => hz * Math.pow(2, c / 12) / SR), fl = new Filter(), fr = new Filter();
    put(t, len, .5 * g / notes.length, x => { let a = 0, b = 0; for (let i = 0; i < 6; i++) { ph[i] = (ph[i] + dt[i]) % 1; const s = 2 * ph[i] - 1; if (i % 2) b += s; else a += s; } const e = shape(x), cut = open * (.35 + .65 * e) * (1 + .12 * Math.sin(TAU * x * .11 + n)); return [fl.run(a, cut, .8) * e, fr.run(b, cut, .8) * e]; }, { wet: .5, fade: .3 }); }
}
/// Un battement de cœur, très loin.
function heart(t, g) { for (const [d, k, hz] of [[0, 1, 46], [.21, .62, 54]]) { let p = 0; put(t + d, .5, .75 * g * k, x => { p += (hz + 34 * Math.exp(-x * 30)) / SR; return Math.tanh(2.1 * Math.sin(TAU * p)) * Math.exp(-x * 11) * Math.min(1, x / .004); }, { wet: .3 }); } }

// ───────────── Le verre ─────────────
/// Un verre que l'on frappe : des partiels qui ne sont pas des harmoniques, un peu de battement, une longue fin.
function glass(t, n, g = 1, { pan = 0, long = 5, soft = 0, wet = .65 } = {}) {
  const hz = midi(n); [[1, .9, .75], [2.32, .50, 1.2], [4.25, .36, 1.8], [6.63, .24, 2.7], [9.38, .15, 3.8]].forEach(([r, v, d], i) => { if (hz * r > 15000) return; const w = TAU * hz * r, w2 = w * (1 + .0011 / r), a = (.004 + soft); put(t, long, .16 * g * v * (soft && i > 1 ? .4 : 1), x => { const e = Math.exp(-x * d * (4 / long)) * Math.min(1, x / a); return [Math.sin(w * x) * e, Math.sin(w2 * x + .4) * e]; }, { pan, wet, fade: .5 }); });
  const f = new Filter(); if (!soft) put(t, .03, .22 * g, x => f.run(rnd(), 6200, 1.5, 'b') * Math.exp(-x * 220), { pan, wet: .6 });
}
/// Un doigt mouillé sur le bord d'un verre : la note naît du frottement, tremble, et tourne.
function rub(t, len, n, g, pan = 0, shape = x => Math.sin(Math.PI * x) ** 1.4) {
  const hz = midi(n), f = new Filter(); let p = 0; put(t, len, .060 * g, x => { const e = shape(x / len), v = 1 + .0018 * Math.sin(TAU * 4.7 * x + n); p += hz * v / SR; const trem = 1 - .28 * (.5 + .5 * Math.sin(TAU * (3.1 + .6 * Math.sin(x * .7)) * x)); return (Math.sin(TAU * p) + .22 * Math.sin(TAU * p * 2.003) + .07 * Math.sin(TAU * p * 3.01) + .10 * f.run(rnd(), hz * 2, 9, 'b')) * e * trem; }, { pan, wet: .72, fade: .3 });
}
/// Une bulle dans l'eau : une note courte qui monte.
function bubble(t, hz, g, pan = 0) { let p = 0; put(t, .16, .30 * g, x => { p += hz * (1 + 5.5 * x) / SR; return Math.sin(TAU * p) * Math.exp(-x * 34) * Math.min(1, x / .003); }, { pan, wet: .55 }); }
const pour = (t, len, g, many = 14) => { for (let i = 0; i < many; i++) { const k = (i + .5 + .4 * rnd()) / many; bubble(t + len * k * k, mix(900, 300, k) * (1 + .3 * rnd()), g * (1 - .7 * k) * (.6 + .4 * Math.abs(rnd())), .7 * rnd()); } };

// ───────────── L'air ─────────────
function air(t, len, g, hz0, hz1, peak, pan = 0, q = .9) { const a = new Filter(), b = new Filter(); put(t, len, .5 * g, x => { const k = x / len, e = k < peak ? Math.pow(k / peak, 2.4) : Math.pow(1 - (k - peak) / (1 - peak), 2), hz = hz0 * Math.pow(hz1 / hz0, k < peak ? k / peak : 1 - .55 * (k - peak) / (1 - peak)); return [a.run(rnd(), hz, q, 'b') * e, b.run(rnd(), hz * 1.06, q, 'b') * e]; }, { pan, wet: .45 }); }
/// Le son à l'envers : tout ce qui va arriver, aspiré.
function pull(t, len, notes, g) { notes.forEach((n, i) => { const w = TAU * midi(n); put(t - len, len, .075 * g, x => { const k = x / len; return (Math.sin(w * x) + .35 * Math.sin(2.32 * w * x)) * Math.pow(k, 3.2); }, { pan: (i / (notes.length - 1 || 1) - .5) * 1.2, wet: .4, fade: .012 }); }); air(t - len, len, .24 * g, 240, 2900, .97, 0, .7); }

// ───────────── Le film ─────────────
const D = 38, at = name => cues.filter(c => c.name === name).map(c => c.t);   // ré : la seule tonalité du film
const [open1, open2, open3] = at('open'), [silence] = at('silence'), [thread] = at('thread'), [swell] = at('swell'), [music] = at('music'), [ding] = at('ding'), [wide] = at('wide'), [sign] = at('sign'), [close_] = at('close');
// Le noir, puis le fil de lumière : un doigt sur le verre, de gauche à droite.
drone(.2, open1 - .5, [D - 12, D - 5, D], .34, x => .55 * smooth(x, 0, 4) + .45 * smooth(x, 9, 16));
rub(thread, 7.6, 81, .75, x => mix(-.8, .7, x / 7.6)); rub(thread + 1.6, 6.4, 88, .34, x => mix(-.7, .8, x / 6.4)); air(thread - .2, 7.5, .10, 1800, 5200, .5, x => mix(-.8, .7, x / 7.5), 2);
// La goutte : la tension. Des cœurs qui se rapprochent, un verre qui chante de plus en plus haut, puis tout s'arrête un instant.
[swell + .1, swell + 2.2, swell + 4.0, swell + 5.4, swell + 6.4].forEach((t, i) => heart(t, .40 + i * .07));
rub(swell, open1 - swell - .32, 74, .85, -.3, x => Math.pow(x, 1.6)); rub(swell + 1.8, open1 - swell - 2.12, 81, .75, .35, x => Math.pow(x, 2.1)); rub(swell + 3.6, open1 - swell - 3.92, 87, .60, 0, x => Math.pow(x, 2.6));
[.8, 2.1, 3.0, 4.3, 5.2, 5.9].forEach((d, i) => bubble(swell + d, 260 + 70 * i, .34 + .05 * i, i % 2 ? .3 : -.3)); pull(open1 - .30, 3.1, [62, 69, 74, 81], .95);
// Elle s'ouvre.
impact(open1, 1.05, { long: 6 }); pour(open1 + .10, 1.5, .85, 18); air(open1 - .03, 2.6, .55, 260, 1500, .16, x => .5 * Math.sin(x * 2.4)); [62, 69, 76, 81].forEach((n, i) => glass(open1 + .05 + i * .05, n, .62 - i * .07, { pan: -.5 + i * .33, long: 7, soft: .02 }));
// La lumière glisse sur le verre vide.
rub(open1 + 1.6, 5.6, 78, .62, x => mix(-.7, .7, x / 5.6)); rub(open1 + 2.4, 4.8, 86, .26, x => mix(-.6, .8, x / 4.8)); drone(open1 + 1.2, 16, [D - 12, D - 5], .20, x => smooth(x, 0, 3) * (1 - smooth(x, 12, 16)));
// La musique : cinq notes, entendues à travers le verre. Il n'y en aura pas d'autres.
[[.2, 62], [1.75, 69], [3.3, 66], [5.0, 74], [6.75, 69]].forEach(([d, n], i) => { const hz = midi(n), f = new Filter(); put(music + d, 5, .15, x => { let s = 0; for (let k = 1; k < 7; k++) s += Math.sin(TAU * hz * k * Math.sqrt(1 + .0004 * k * k) * x) * [0, 1, .38, .16, .07, .03, .015][k] * Math.exp(-x * (.55 + .4 * k)); return f.run(s * Math.min(1, x / .006) + .10 * rnd() * Math.exp(-x * 60), 1500, .6); }, { pan: -.25 + i * .12, wet: .62, fade: 1 }); });
// Entre deux moments, le verre se ramasse puis se rouvre : un souffle à l'envers, un choc sourd.
for (const [g, o, k] of [[at('gather')[0], open2, .50], [at('gather')[1], open3, .40]]) { air(g - .1, o - g - .02, .34, 260, 1500, .86, 0, .8); bubble(g + .25, 420, .35, -.2); bubble(g + .5, 330, .30, .2); impact(o, k, { long: 3.6, low: 34, metal: .55 }); pour(o + .08, .8, .42, 8); }
// Un message : deux verres.
glass(ding, 81, .95, { pan: -.18, long: 6 }); glass(ding + .19, 86, .80, { pan: .2, long: 7 }); drone(open2 + .5, 9.0, [D - 12, D - 5], .17, x => smooth(x, 0, 2) * (1 - smooth(x, 6.5, 9)));
// Le silence : un dernier verre, puis rien. La fermeture s'entend à peine.
glass(open3 + .35, 74, .42, { long: 4, soft: .03 }); bubble(close_ + .15, 300, .20); air(close_, 1.1, .13, 900, 260, .3);
// Le Mac dans la pénombre : un grand accord grave qui respire une fois.
heart(wide - .35, .5); drone(wide - .2, 7.6, [D - 12, D - 5, D, D + 4], .62, x => smooth(x, 0, 3.6) * (1 - smooth(x, 4.8, 7.4)), 520); air(wide, 6.4, .30, 130, 620, .52, x => mix(-.5, .5, x / 6.4), .6); rub(wide + 1.2, 5.2, 74, .40, .3); rub(wide + 2, 4.6, 81, .22, -.4);
pull(sign - .24, 2.4, [62, 69, 74, 78, 86], .85);
// Le nom : le dernier impact, puis une lettre après l'autre, du verre.
impact(sign, 1.1, { low: 29, long: 6.5, metal: 1.15 }); [62, 66, 69, 74, 78, 81, 86, 90, 93].forEach((n, i) => glass(sign + .15 + i * .31, n, .50 - i * .018, { pan: -.75 + i * .19, long: 6, soft: .008 })); drone(sign + .1, 7, [D - 12, D - 5, D], .26, x => smooth(x, 0, 1.6) * (1 - smooth(x, 4.6, 7)), 340); rub(sign + 2.4, 5, 86, .26, .2);
// L'air de la pièce, toujours là : sans lui, le silence ressemblerait à une panne. Il échappe donc aux coupures plus bas.
const roomTone = bus();
{ const F = [0, 1].map(() => [new Filter(), new Filter()]); for (let i = 0; i < N; i++) for (const c of [0, 1]) roomTone[c][i] = .011 * smooth(i / SR, 0, 1.2) * (.75 + .25 * Math.sin(TAU * i / SR * .07)) * F[c][0].run(F[c][1].run(rnd(), 420, .6), 45, .7, 'h'); }

// ───────────── La salle ───────────── Une convolution : six secondes de bruit qui s'éteint, l'aigu avant le grave.
function fft(re, im, inverse) { const n = re.length; for (let i = 1, j = 0; i < n; i++) { let b = n >> 1; for (; j & b; b >>= 1) j ^= b; j ^= b; if (i < j) { let t = re[i]; re[i] = re[j]; re[j] = t; t = im[i]; im[i] = im[j]; im[j] = t; } }
  for (let len = 2; len <= n; len <<= 1) { const h = len >> 1, ang = (inverse ? 1 : -1) * TAU / len, cs = new Float64Array(h), sn = new Float64Array(h); for (let k = 0; k < h; k++) { cs[k] = Math.cos(ang * k); sn[k] = Math.sin(ang * k); } for (let i = 0; i < n; i += len) for (let k = 0; k < h; k++) { const a = i + k, b = a + h, x = re[b] * cs[k] - im[b] * sn[k], y = re[b] * sn[k] + im[b] * cs[k]; re[b] = re[a] - x; im[b] = im[a] - y; re[a] += x; im[a] += y; } }
  if (inverse) for (let i = 0; i < n; i++) { re[i] /= n; im[i] /= n; } }
const wetOut = [0, 1].map(c => { const M = 1 << 22, a = new Float64Array(M), z = new Float64Array(M), b = new Float64Array(M), y = new Float64Array(M), hp = new Filter(); for (let i = 0; i < N; i++) a[i] = hp.run(hall[c][i], 90, .7, 'h');
  const bands = [[250, 6.2, 1], [900, 5.0, .9], [2800, 3.4, .75], [7000, 2.4, .8]].map(([hz, s, v]) => ({ f: new Filter(), hz, k: 6.91 / s, v })); let e = 0; const n = 6 * SR, pre = Math.round(.028 * SR); for (let i = 0; i < n; i++) { const x = i / SR, w = rnd(); let s = 0; for (const o of bands) s += o.f.run(w, o.hz, .8, 'b') * o.v * Math.exp(-x * o.k); s *= Math.min(1, x / .05) * Math.min(1, (n - i) / SR); b[i + pre] = s; e += s * s; } for (let i = 0; i < n + pre; i++) b[i] /= Math.sqrt(e);
  fft(a, z); fft(b, y); for (let i = 0; i < M; i++) { const r = a[i] * b[i] - z[i] * y[i]; z[i] = a[i] * y[i] + z[i] * b[i]; a[i] = r; } fft(a, z, true); return a; });

// ───────────── Le mélange ─────────────
// Le silence coupe aussi la salle ; et juste avant les deux grands impacts, un souffle de vide.
const gate = t => { let g = 1; for (const [a, b] of [[open1 - .28, open1], [sign - .22, sign]]) if (t > a && t < b) g *= 1 - .97 * smooth(t, a, a + .10); g *= 1 - .965 * smooth(t, silence - .5, silence + 1.3) * (1 - smooth(t, close_ - .1, close_ + .2)); return g * (1 - smooth(t, 65.2, 66.9)); };
const master = bus(), sub = [new Filter(), new Filter()], top = [new Filter(), new Filter()]; let env = 0;
for (let i = 0; i < N; i++) { const g = gate(i / SR), v = [0, 1].map(c => { const s = (dry[c][i] + wetOut[c][i] * .95) * g, h = sub[c].run(s, 24, .7, 'h'); return h + .7 * top[c].run(h, 3400, .6, 'h') + roomTone[c][i] * (1 - smooth(i / SR, 65.6, 66.95)); }), p = Math.max(Math.abs(v[0]), Math.abs(v[1])) * 1.0; env = Math.max(p, env * Math.exp(-1 / (.22 * SR))); const k = env > .5 ? Math.pow(env / .5, -.45) : 1; for (const c of [0, 1]) master[c][i] = Math.tanh(v[c] * k * 1.05); }
const pcm = Buffer.alloc(44 + N * 6); pcm.write('RIFF', 0); pcm.writeUInt32LE(36 + N * 6, 4); pcm.write('WAVEfmt ', 8); pcm.writeUInt32LE(16, 16); pcm.writeUInt16LE(1, 20); pcm.writeUInt16LE(2, 22); pcm.writeUInt32LE(SR, 24); pcm.writeUInt32LE(SR * 6, 28); pcm.writeUInt16LE(6, 32); pcm.writeUInt16LE(24, 34); pcm.write('data', 36); pcm.writeUInt32LE(N * 6, 40);
for (let i = 0; i < N; i++) for (const c of [0, 1]) pcm.writeIntLE(Math.round(clamp(master[c][i], -1, 1) * 8388000), 44 + i * 6 + c * 3, 3);
fs.writeFileSync(process.argv[3], pcm);
