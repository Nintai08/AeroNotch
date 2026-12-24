// La bande-son du film « La goutte ». Aucun son calculé : de vrais enregistrements, ralentis, retournés, superposés et montés.
//   node son.js <reperes.json> <dossier des enregistrements> <son.wav>
// Les enregistrements sont listés dans sons.txt, leurs auteurs et leurs licences dans SONS.md.
const fs = require('fs'), path = require('path'), { execFileSync } = require('child_process');
const [cuesFile, bank, outFile] = process.argv.slice(2), SR = 48000, TAU = Math.PI * 2;
const cues = JSON.parse(fs.readFileSync(cuesFile)), at = (n, i = 0) => cues.filter(c => c.name === n)[i].t, LENGTH = at('end'), N = Math.round(SR * LENGTH);
const clamp = (x, a = 0, b = 1) => Math.min(b, Math.max(a, x)), mix = (a, b, k) => a + (b - a) * k, smooth = (t, a, b) => { const x = clamp((t - a) / (b - a)); return x * x * (3 - 2 * x); };
const dB = v => Math.pow(10, v / 20), hz = n => 440 * Math.pow(2, (n - 69) / 12);

// ───────────── Les enregistrements ─────────────
const memory = {};
/// Un enregistrement, en stéréo : le blanc du début est coupé, la crête ramenée à 1.
function tape(name) {
  if (memory[name]) return memory[name];
  const b = execFileSync('ffmpeg', ['-v', 'error', '-i', path.join(bank, name), '-ac', '2', '-ar', String(SR), '-f', 'f32le', '-'], { maxBuffer: 1 << 28 }), f = new Float32Array(b.buffer.slice(b.byteOffset, b.byteOffset + b.length)), n = f.length >> 1, l = new Float32Array(n), r = new Float32Array(n);
  let peak = 0; for (let i = 0; i < n; i++) { l[i] = f[2 * i]; r[i] = f[2 * i + 1]; peak = Math.max(peak, Math.abs(l[i]), Math.abs(r[i])); }
  let head = 0; while (head < n && Math.max(Math.abs(l[head]), Math.abs(r[head])) < peak * .03) head++; head = Math.max(0, head - 96);
  return memory[name] = { l: l.subarray(head).map(v => v / peak), r: r.subarray(head).map(v => v / peak), head: head / SR };
}
/// Un filtre à état variable, 12 dB par octave.
class Filter { constructor() { this.a = 0; this.b = 0; } run(x, f, high) { const g = Math.tan(Math.PI * Math.min(f, SR * .45) / SR), k = 1.414, a1 = 1 / (1 + g * (g + k)), v3 = x - this.b, v1 = a1 * (this.a + g * v3), v2 = this.b + g * v1; this.a = 2 * v1 - this.a; this.b = 2 * v2 - this.b; return high ? x - k * v1 - v2 : v2; } }
const bus = () => [new Float32Array(N), new Float32Array(N)];
// Trois pistes : les chocs, qui font plier le reste ; la matière ; et ce qui part dans la salle.
const hits = bus(), bed = bus(), room = bus(), far = bus();
/// Pose un enregistrement. rate : la vitesse, donc la hauteur ; from : où commencer dans la bande ; len : la durée dans le film ;
/// low, high : coupe-bas et coupe-haut, fixes ou variables ; shape : le volume dans le temps ; back : à l'envers, `t` étant alors la fin.
function play(name, t, { db = 0, rate = 1, from = 0, len = 60, pan = 0, low = 25, high = 20000, up = .002, down = .05, wet = .25, deep = 0, back = false, shape = null, to = bed, width = 1 } = {}) {
  const s = tape(name), total = s.l.length, start = from * SR, moving = typeof rate === 'function', r0 = moving ? rate(0) : rate, n = Math.min(Math.round(len * SR), moving ? 1e9 : Math.floor((total - start - 4) / r0)); if (n < 8 || start < 0) throw new Error(`${name} à ${t} s : hors de la bande`);
  const f = [new Filter(), new Filter(), new Filter(), new Filter(), new Filter(), new Filter()], g = dB(db), first = Math.round((back ? t - n / SR : t) * SR); let pos = start;
  const read = (a, p) => { const i = p | 0, u = p - i, y0 = a[Math.max(0, i - 1)], y1 = a[i], y2 = a[i + 1], y3 = a[i + 2]; return ((((y3 - y0) * .5 + (y1 - y2) * 1.5) * u + (y0 - 2.5 * y1 + 2 * y2 - .5 * y3)) * u + (y2 - y0) * .5) * u + y1; };
  for (let i = 0; i < n; i++) {
    const x = i / SR, tape_ = back ? (n - 1 - i) / SR : x; if (back) pos = start + (n - 1 - i) * r0; else if (i) pos += moving ? rate(x) : r0; if (pos >= total - 3) { if (back) continue; break; }
    let l = read(s.l, pos), r = read(s.r, pos); const hp = typeof low === 'function' ? low(x) : low, lp = typeof high === 'function' ? high(x) : high;
    l = f[0].run(l, hp, true); r = f[1].run(r, hp, true); if (lp < 19000) { l = f[4].run(f[2].run(l, lp), lp); r = f[5].run(f[3].run(r, lp), lp); }
    const e = g * Math.min(1, tape_ / up) * Math.min(1, (n / SR - tape_) / down) * (shape ? shape(x) : 1), p = typeof pan === 'function' ? pan(x) : pan, m = (l + r) / 2, sd = (l - r) / 2 * width, L = (m + sd) * Math.cos((p + 1) * Math.PI / 4) * 1.414 * e, R = (m - sd) * Math.sin((p + 1) * Math.PI / 4) * 1.414 * e, k = first + i;
    if (k < 0 || k >= N) continue; to[0][k] += L; to[1][k] += R; room[0][k] += L * wet; room[1][k] += R * wet; if (deep) { far[0][k] += L * deep; far[1][k] += R * deep; }
  }
}
const swell = (a, b, c, d) => x => smooth(x, a, b) * (1 - smooth(x, c, d));

// ───────────── Les instruments ───────────── Chaque note part de l'enregistrement le plus proche.
const NOTE = { C: 0, Cs: 1, D: 2, Ds: 3, E: 4, F: 5, Fs: 6, G: 7, Gs: 8, A: 9, As: 10, B: 11 }, midi = s => { const m = s.match(/^([A-G]s?)(\d)$/); return NOTE[m[1]] + 12 * (+m[2] + 1); };
const RACK = {}; for (const f of fs.readdirSync(bank)) { const m = f.match(/^(piano|contrebasse|violoncelle|tuba|trombone|cor)_([A-G]s?\d)$/); if (m) (RACK[m[1]] ??= []).push([midi(m[2]), f]); }
function note(inst, n, t, opt = {}) { if (inst === 'piano') opt = { width: .55, ...opt }; const m = typeof n === 'string' ? midi(n) : n, [base, file] = RACK[inst].reduce((a, b) => Math.abs(b[0] - m) < Math.abs(a[0] - m) ? b : a); play(file, t, { rate: Math.pow(2, (m - base) / 12), ...opt }); }
/// Un accord tenu, chaque pupitre à sa place dans l'orchestre.
function chord(t, len, parts, db, shape) { parts.forEach(([inst, n, pan, k = 0], i) => note(inst, n, t + i * .012, { len, db: db + k, pan, shape, up: .08, down: .5, wet: .28, deep: .07, high: 3600 })); }

// ───────────── Les chocs ─────────────
const BOOM = 1.6592;   // L'instant exact de l'explosion dans la bande « boom ».
/// Un grand choc : une porte de hangar, une grosse caisse et un tom ralentis, le « boom », le bas du piano, des cymbales à mi-vitesse.
function impact(t, k = 0, { bright = 0, brass = null, piano = true, boom = 0, tune = 1 } = {}) {
  const to = hits;
  play('boom', t, { from: BOOM - tape('boom').head, db: -3 + k + boom, to, wet: .10, down: 1.5, high: x => 11000 * Math.exp(-x * 1.1) + 260, shape: x => .22 + .78 * Math.exp(-x * 1.5) });
  play('sub', t, { rate: .76 * tune, db: -7 + k, to, wet: 0, down: .6, high: 160, shape: x => Math.exp(-x * .9) });
  play('caisse', t, { rate: .52 * tune, db: -5 + k, to, wet: .5, deep: .25 });
  play('tom', t + .004, { rate: .42 * tune, db: -6 + k, to, wet: .6, deep: .35, pan: -.2 });
  play('tom', t + .011, { rate: .36 * tune, db: -8 + k, to, wet: .6, deep: .35, pan: .25 });
  play('porte', t, { from: .165 - tape('porte').head, rate: .62 * tune, db: -7 + k, to, wet: .5, deep: .3 });
  play('choc1', t, { rate: .55 * tune, db: -9 + k, to, wet: .5, deep: .3, pan: .15 });
  play('choc2', t + .003, { rate: .7 * tune, db: -13 + k + bright, to, wet: .6, deep: .2, pan: -.3 });
  play('cymbale', t, { rate: .5, db: -17 + k + bright, to, wet: .4, deep: .2, pan: -.35, high: 11000 });
  play('splash', t + .006, { rate: .46, db: -17 + k + bright, to, wet: .4, deep: .2, pan: .35, high: 10000 });
  // L'air déplacé : une cymbale à sa vraie vitesse, et de la vapeur.
  play('cymbale', t + .002, { db: -25 + k + bright, to, wet: .3, deep: .15, pan: .2 }); play('vapeur', t, { from: .1, len: 2.6, db: -21 + k + bright, low: 1800, up: .004, down: .6, shape: x => Math.exp(-x * 2.4), to, wet: .3, width: 1.3 });
  if (piano) { note('piano', 'F1', t, { db: -10 + k, to, wet: .5, deep: .2, down: 2, len: 6, pan: -.1 }); note('piano', 'C1', t + .006, { db: -14 + k, to, wet: .5, deep: .2, down: 2, len: 6, pan: .1, high: 900 }); }
  if (brass) for (const [inst, n, pan, g = 0] of brass) note(inst, n, t + .01, { db: -10 + k + g, to, pan, len: 3.4, up: .03, down: 2.2, wet: .5, deep: .25, high: x => 3800 * Math.exp(-x * 1.3) + 380, shape: x => Math.exp(-x * .6) });
}
/// Ce qui précède un choc : une cymbale et une salle à l'envers, qui aspirent.
function suck(t, len, db = 0) {
  play('splash', t, { back: true, rate: .55, len: Math.min(len, 3.2), db: -19 + db, high: 8000, down: .01, wet: .15, pan: -.3 }); play('cymbale', t - .01, { back: true, rate: .42, len: Math.min(len, 3), db: -21 + db, high: 9000, wet: .15, pan: .3 });
  const run = Math.min(len, BOOM - tape('boom').head - .01); play('boom', t - run, { from: BOOM - tape('boom').head - run, len: run, db: -15 + db, high: 2400, down: .012, wet: .1 });
}
/// Une goutte d'eau, à la hauteur voulue.
const drip = (n, t, rate, db, pan = 0, more = {}) => play('goutte' + n, t, { rate, db, pan, wet: .55, deep: .35, high: 9000, ...more });

// ───────────── Le film ─────────────
const T = Object.fromEntries(['rim', 'swell', 'neck', 'snap', 'fall', 'splash', 'open', 'message', 'casque', 'charge', 'touches', 'mission', 'volume', 'nuit', 'goutte', 'born', 'drop', 'sign'].map(n => [n, at(n)])), OPEN = T.open;

// 1. Le Mac, dans le noir. Un doigt fait chanter un verre ; un archet, très loin ; une seule note de piano.
play('vapeur', .3, { rate: .42, len: 3.8, db: -37, high: 1500, up: 1.2, down: .3, wet: .1 });
note('contrebasse', 'F1', .55, { len: T.neck - .2, db: -20, up: 1.8, down: .5, wet: .5, deep: .3, high: 600 });
play('verre', .9, { rate: .4715, len: 3.3, db: -29, up: 1.4, down: .5, wet: .6, deep: .5, high: 2600, pan: x => mix(-.7, .5, x / 3.3) });
play('verre_grave', .8, { rate: .794, len: T.neck - .4, db: -21, up: 1.5, down: .8, wet: .5, deep: .4, high: 1200, pan: .2 });
note('piano', 'F4', 1.35, { db: -15, len: 5, down: 1.5, wet: .6, deep: .6, high: 3600, pan: -.15 });
suck(T.swell, 1.4, -10);
// 2. La goutte gonfle. De l'eau ralentie quatre fois : elle devient énorme.
play('tom_doux', T.swell, { rate: .40, db: -13, wet: .6, deep: .6, to: hits }); play('caisse_douce', T.swell, { rate: .42, db: -11, wet: .4, deep: .4, to: hits }); note('piano', 'F1', T.swell, { db: -18, len: 4, down: 1.5, wet: .5, deep: .4 });
drip(3, T.swell + .55, .20, -17, -.25, { high: 2200 }); drip(1, T.swell + 1.35, .15, -18, .25, { high: 1800 }); drip(2, T.swell + 1.95, .22, -21, 0, { high: 2200 });
play('verre', T.swell + .3, { rate: .4715, len: 2.6, db: -27, up: 1, down: .3, wet: .6, deep: .5, high: 3000, pan: x => mix(.6, -.4, x / 2.6) });
// 3. Le col s'étire : tout monte, puis plus rien ne tient.
const len = T.snap - T.neck; play('caisse_douce', T.neck, { rate: .36, db: -13, wet: .4, deep: .4, to: hits });
play('verre_hante', T.neck, { rate: x => .55 * Math.pow(2, .9 * (x / len) ** 2), len, db: -13, shape: x => .15 + .85 * (x / len) ** 2, down: .015, wet: .25, high: 5200 });
play('verre', T.neck + .1, { rate: .944, len: len - .1, db: -24, shape: x => .05 + .95 * (x / len) ** 2.4, down: .015, wet: .3, high: 4200, pan: x => .5 * Math.sin(x * 5) }); play('splash', T.snap, { back: true, rate: .6, len: 1.3, db: -20, down: .01, high: 9000, wet: .15 });
for (const [i, n, p] of [['contrebasse', 'F2', -.3], ['violoncelle', 'Gs2', .3], ['violoncelle', 'C3', .1], ['violoncelle', 'Cs3', -.1]]) note(i, n, T.neck, { len, db: -19, up: .3, shape: x => .1 + .9 * (x / len) ** 2, down: .015, wet: .25, high: x => 700 + 2600 * (x / len) ** 2, pan: p });
play('souffle', T.snap, { back: true, rate: .9, from: 1.2, len: 1.3, db: -14, down: .015, high: 1500, wet: .1 });
drip(2, T.snap, .62, -5, .1); drip(3, T.snap + .02, .85, -10, .1); play('eclat', T.snap, { rate: 1.4, db: -22, wet: .6, deep: .5 });
// 4. La chute vers l'encoche. Presque rien : un souffle qui passe, et un cœur.
play('passage', T.snap + .12, { rate: .55, len: 1.5, db: -21, high: 700, up: .3, down: .6, wet: .4, pan: x => mix(-.2, .4, x) });
play('caisse_douce', T.fall + .12, { rate: .82, db: -13, high: 280, wet: .15, deep: .3 }); play('caisse_douce', T.fall + .34, { rate: .90, db: -18, high: 280, wet: .15, deep: .3 });
// 5. Le choc.
impact(T.splash, 0, { bright: 2, brass: [['tuba', 'F1', 0], ['trombone', 'F2', -.35], ['trombone', 'C2', .3, -1], ['cor', 'F3', -.5, -4], ['contrebasse', 'F1', .4]] });
[[1, .42, -7, 0], [2, .36, -6, -.4], [3, .30, -7, .4], [3, .55, -11, -.2]].forEach(([n, r, db, p], i) => drip(n, T.splash + .012 * i, r, db, p, { to: hits }));
play('embruns', T.splash + .02, { rate: 1.25, len: 4, db: -15, high: x => 12000 * Math.exp(-x * .9) + 900, low: 500, up: .01, down: 1.5, wet: .35, width: 1.4 });
for (const [d, n, r, db, p] of [[.62, 3, 1.1, -21, .6], [.83, 2, 1.4, -23, -.7], [1.02, 3, 1.5, -24, .3], [1.31, 1, 1.2, -25, -.4], [1.46, 2, 1.05, -23, .75], [1.78, 3, .9, -23, -.6], [2.12, 2, 1.25, -26, .2]]) drip(n, T.splash + d, r, db, p);
play('verre_grave', T.splash + .6, { rate: .794, from: 1, len: 2.4, db: -20, up: .9, down: .4, wet: .5, deep: .3, high: 1500 });
suck(OPEN, .8, -9);
// 6. La couronne se couche et devient la barre : de l'eau, puis du métal et du verre.
/// Le verre qui se déploie.
function unfold(t, k) { play('plaque', t, { rate: .5, db: -13 + k, wet: .6, deep: .4, to: hits, high: 5000, pan: -.1 }); play('eclat', t + .01, { rate: .7, db: -13 + k, wet: .6, deep: .4, to: hits, pan: .2 }); play('cloche2', t, { rate: .75, db: -13 + k, wet: .6, deep: .4, to: hits, high: 6000, pan: .1 }); play('passage', t - .38, { rate: 1.15, db: -13 + k, high: 3800, wet: .35, pan: x => mix(-.6, .6, x / 1.2) }); }
drip(1, OPEN - .30, .7, -14, -.3); drip(3, OPEN - .12, .55, -12, .3);
impact(OPEN, -7, { tune: 1.12, boom: -5, bright: -1, brass: [['tuba', 'Cs2', 0], ['trombone', 'Gs2', .3, -2], ['contrebasse', 'Cs2', -.3]] }); unfold(OPEN, 0);
// 7. Le tempo. 120 battements par minute, de la barre ouverte jusqu'au nom. Deux touches le suspendent, un doigt le fait monter, un autre l'éteint.
const BEAT = .5, beat = n => 214 / 24 + n * BEAT, on = t => Math.round((t - beat(0)) / BEAT), [TAP, MISSION, LOUD, DARK] = [T.touches, T.mission, T.volume, T.nuit].map(on), LAST = DARK + 3, DROP = Math.round((T.drop - beat(0)) / BEAT), NAME = Math.round((T.sign - beat(0)) / BEAT);
/// Un coup sec, pour les coupes : les mêmes peaux et la même porte que le grand choc, sans sa traîne.
function strike(t, k = 0, { tune = 1, bright = 0 } = {}) {
  const to = hits; play('sub', t, { rate: .95 * tune, len: .5, db: -9 + k, to, wet: 0, down: .25, high: 170, shape: x => Math.exp(-x * 5) });
  play('caisse', t, { rate: .60 * tune, db: -5 + k, to, wet: .4, deep: .12 }); play('tom', t + .003, { rate: .52 * tune, db: -7 + k, to, wet: .45, deep: .12, pan: -.25 }); play('tom', t + .009, { rate: .45 * tune, db: -9 + k, to, wet: .45, deep: .12, pan: .3 });
  play('porte', t, { from: .165 - tape('porte').head, rate: .92 * tune, len: .5, db: -12 + k, to, wet: .4, down: .3 }); play('choc1', t, { rate: .8 * tune, db: -13 + k, to, wet: .4, pan: .15 });
  play('cymbale', t + .002, { len: 1.1, db: -23 + k + bright, to, wet: .3, down: .7, pan: .25 }); play('passage', t - .23, { rate: 1.9, len: .55, db: -16 + k, high: 5200, wet: .3, down: .2, pan: x => mix(-.6, .6, x / .5) });
}
/// Le volume du film obéit aux doigts : bas puis de plus en plus fort au bord droit ; au bord gauche, il s'étouffe comme l'écran s'éteint. En décibels, et le coupe-haut.
const ticks = cues.filter(c => c.name === 'tick'), hand = n => { const t = beat(n); return n < LOUD || n >= DROP ? [0, 20000] : n < DARK ? [mix(-13, 2.5, smooth(t, T.volume + .05, T.volume + .85)), mix(1500, 20000, smooth(t, T.volume, T.volume + .85) ** 2)] : [mix(1, -20, smooth(t, T.nuit + .2, T.nuit + 1.6)), 9000 * Math.exp(-3.9 * smooth(t, T.nuit + .1, T.nuit + 1.5))]; };
// L'harmonie, battement par battement : la basse, puis les voix au-dessus.
const PATH = [[0, 'Cs2', ['Gs2', 'F3', 'C4']], [4, 'As1', ['F2', 'Cs3', 'Gs3']], [7, 'Fs1', ['Cs3', 'F3', 'As3']], [9, 'Gs1', ['Ds3', 'C4', 'Gs3']], [MISSION, 'As1', ['F3', 'Cs4', 'Gs3']], [LOUD, 'Fs1', ['Cs3', 'As3', 'F4']], [DARK, 'Gs1', ['Ds3', 'C4', 'Gs3']], [DARK + 1.5, 'Cs2', ['Gs2', 'F3', 'C4']], [DROP, 'Fs1', ['Cs3', 'As3', 'F3']], [DROP + 2, 'Gs1', ['Ds3', 'C4', 'Gs3']]], chordAt = n => PATH.findLast(c => n >= c[0] - 1e-6);
// Un archet met près d'un dixième de seconde à parler : les notes brèves entrent dans la bande après l'attaque (from), pour tomber sur le temps.
/// Le moteur : une grosse caisse sur chaque temps, des toms en 3-3-2, des cordes brèves, et tout qui se resserre. a, b : les battements ; v : l'élan, de 0 à 1.
function drive(a, b, v) {
  for (let i = 0; i < (b - a) * 4; i++) { const n = a + i / 4, t = beat(n), k = v(i / ((b - a) * 4)), pos = Math.round(n * 4) % 8, side = i % 2 ? .4 : -.4, [, root, up] = chordAt(n), accent = pos === 0 || pos === 3 || pos === 6, [vol, top] = hand(n);
    if (pos % 4 === 0 && i) play('caisse', t, { rate: .60, db: vol + mix(-18, -10.5, k), high: top, to: hits, wet: .25, len: .6, down: .3 });
    if (accent) play('tom', t, { rate: pos === 0 ? .56 : pos === 3 ? .66 : .74, db: vol + mix(-21, -12, k), high: top, wet: .35, deep: .08, pan: side });
    else if (k > .35) play('tom_doux', t, { rate: .8 + .1 * (pos % 3), db: vol + mix(-27, -15, k), high: top, wet: .3, pan: -side });
    if (k > .15) play('ride', t, { rate: 1.25, len: .11, db: vol + mix(-36, -26, k) + (pos % 4 === 2 ? 4 : 0) - (top < 5000 ? 60 : 0), low: 3500, down: .08, wet: .15, pan: side * .8 });
    if (pos % 2 === 0) { note('piano', root, t, { len: .30, down: .14, db: vol + mix(-20, -12, k) + (accent ? 1.5 : 0), high: Math.min(top, mix(700, 2600, k)), wet: .2 }); note('contrebasse', midi(root) + 12, t, { from: .10, len: .24, up: .010, down: .12, db: vol + mix(-23, -15, k), high: Math.min(top, mix(700, 1800, k)), wet: .25 }); }
    if (k > .2 && (accent || k > .55)) note('violoncelle', midi(up[0]) + (accent ? 0 : 12 * (pos % 2)), t, { from: .10, len: .19, up: .008, down: .10, db: vol + mix(-26, -16, k) + (accent ? 2 : 0), high: Math.min(top, mix(1500, 4200, k)), wet: .35, deep: .06, pan: side * .7 }); }
}
drive(1, TAP, k => .9 * k); drive(MISSION, LAST, k => .92 + .08 * k); drive(DROP, NAME, k => .55 + .45 * k);
for (const [n, , up] of PATH) {
  const next = PATH.find(c => c[0] > n)?.[0] ?? NAME, end = n < TAP ? Math.min(next, TAP) : n < DROP ? Math.min(next, DARK + 3.6) : Math.min(next, NAME), len = (end - n) * BEAT, k = n < DROP ? Math.min(1, n / LOUD) : 1, held = x => hand(n + x / BEAT);
  up.forEach((v, i) => note(n >= 7 && i === 2 ? 'cor' : 'violoncelle', v, beat(n) + .01, { len: len + .06, up: .05, down: .08, db: mix(-25, -18, k) - (i === 2 ? 3 : 0), shape: x => dB(held(x)[0]), pan: [-.45, .45, .1][i], wet: .35, deep: .06, high: x => Math.min(held(x)[1], mix(1600, 3800, k)) }));
}
// Les coupes, chacune à sa hauteur, et une note de piano qui monte.
[['message', -4.5, 1.12], ['casque', -4.5, 1.0], ['charge', -3.5, 1.08], ['touches', -7, 1.2], ['volume', -6, 1.16], ['nuit', -2.5, 1.0]].forEach(([n, k, tune]) => strike(T[n], k, { tune, bright: 1 }));
for (const [n, v, db, p] of [[1, 'F4', -13, -.2], [2, 'Gs4', -13, 0], [3, 'C5', -12, .15], [4, 'Cs5', -11, .1], [5.5, 'F4', -14, -.2], [7, 'As4', -11, .1], [8, 'Cs5', -13, .2], [9, 'C5', -11, 0], [10, 'Ds5', -12, .2], [12, 'F5', -9, -.1], [13, 'Cs5', -12, .15], [14, 'As4', -11, -.1], [14.5, 'Cs5', -11, 0], [15, 'F5', -10, .1], [15.5, 'Gs5', -10, .2], [16, 'Ds5', -10, 0], [17.5, 'C5', -11, -.15], [18.5, 'Gs4', -11, .1]]) { const [vol, top] = hand(n); note('piano', v, beat(n), { db: db + vol * .8, pan: p, len: 1.6, down: .8, wet: .45, deep: .2, high: Math.min(5600, top * 1.6) }); if (n >= 7) note('piano', midi(v) - 12, beat(n), { db: db - 3 + vol * .8, pan: -p, len: 1.2, down: .6, wet: .4, high: Math.min(4200, top * 1.6) }); }
// Ce que fait chaque plan : deux notes pour le message, le verre du casque, la charge qui monte, les deux touches, les fenêtres qui s'écartent, les crans sous le doigt.
play('cloche', T.message + .125, { rate: .80, db: -11, pan: .15, len: 2, down: 1, wet: .45, deep: .3 }); play('cloche', T.message + .25, { rate: 1.067, db: -9, pan: .25, len: 2, down: 1, wet: .45, deep: .3 });
play('eclat', T.casque + .125, { rate: 1.3, db: -17, wet: .5, deep: .3, pan: -.2 }); play('cloche2', T.casque + .25, { rate: 1.5, db: -16, wet: .5, deep: .3, len: 1.2, down: .7, pan: .2 });
play('verre_hante', T.charge + .04, { rate: x => .6 * Math.pow(2, 1.3 * x / .6), len: .6, db: -15, shape: x => .3 + .7 * x / .6, down: .05, wet: .3, high: 5200 }); play('cloche2', T.charge + .625, { rate: 2, db: -16, wet: .5, deep: .3, len: 1, down: .6 });
// Deux touches, et rien d'autre : tout s'est tu. Puis l'écran répond.
for (const [i, c] of cues.filter(c => c.name === 'tap').entries()) { play('choc2', c.t, { rate: 1.5 + .25 * i, len: .22, db: -8, low: 180, down: .15, to: hits, wet: .5, deep: .2, pan: -.2 }); play('tom_doux', c.t, { rate: 1.5 + .2 * i, db: -9, to: hits, wet: .4, len: .4, down: .3 }); drip(1, c.t, 1.25 + .25 * i, -13, -.2); }
impact(T.mission, -4.5, { tune: 1.12, boom: -4, bright: 1, brass: [['tuba', 'As1', 0], ['trombone', 'F3', .3, -3], ['contrebasse', 'As1', -.2]] }); unfold(T.mission, -4);
for (let i = 0; i < 5; i++) play('passage', T.mission + .03 + .028 * i, { rate: 2.1 + .18 * i, len: .30, db: -17, high: 6500, up: .02, down: .2, wet: .4, pan: [-.6, 0, .6, -.35, .35][i] });
for (const c of ticks) { const up = c.t < T.nuit, v = c.p.v; play('choc2', c.t, { rate: 1.5 + .9 * v, len: .10, db: up ? -19 + 6 * v : -13, low: 450, down: .06, wet: .25, pan: up ? .3 : -.3 }); play('cloche', c.t, { rate: .9 + 1.0 * v, len: .6, db: up ? -26 + 6 * v : -21, down: .4, wet: .5, deep: .2, pan: up ? .3 : -.3, high: up ? 9000 : 1200 + 5000 * v }); }
// 8. La nuit. Une corde et un verre descendent avec la lumière, la salle se vide, puis plus rien.
play('verre_hante', T.nuit + .25, { rate: x => .95 * Math.pow(2, -1.5 * x / 1.5), len: 1.5, db: -15, up: .2, down: .3, wet: .5, deep: .4, high: x => 5200 * Math.exp(-1.5 * x) + 200, pan: x => mix(.3, -.4, x / 1.5) });
note('contrebasse', 'Cs2', T.nuit + .3, { len: 1.6, up: .3, down: .5, db: -15, high: x => 900 * Math.exp(-1.2 * x) + 90, wet: .4, deep: .2 });
// 9. La goutte, seule. Un souffle de verre quand elle apparaît, l'air quand elle tombe ; et tout se rallume.
play('verre', T.born, { rate: .944, len: T.drop - T.born - .1, db: -21, up: .45, down: .12, wet: .7, deep: .6, high: 4200, pan: .15 }); play('eclat', T.born + .12, { rate: 1.5, db: -21, wet: .7, deep: .6, pan: -.15 }); note('piano', 'F5', T.born + .12, { db: -19, len: 2, down: 1, wet: .6, deep: .6, high: 4500 }); note('piano', 'C6', T.born + .37, { db: -23, len: 1.6, down: .8, wet: .6, deep: .6, high: 4500, pan: .2 });
play('passage', T.drop - .5, { rate: x => 2.3 - 1.5 * x, len: .46, db: -11, high: 3600, up: .2, down: .03, wet: .3 });
impact(T.drop, -.5, { tune: 1.0, bright: 1, brass: [['tuba', 'Fs1', 0], ['trombone', 'Cs3', -.35], ['trombone', 'As2', .35, -3], ['contrebasse', 'Fs1', .3]] }); drip(2, T.drop, .52, -7, .1, { to: hits }); drip(3, T.drop + .015, .42, -9, -.2, { to: hits });
play('embruns', T.drop + .02, { rate: 1.6, len: 1.6, db: -17, high: 9000, low: 600, up: .01, down: .9, wet: .35, width: 1.4 }); unfold(T.drop + .45, -5);
note('piano', 'Cs5', T.drop + .01, { db: -9, len: 2, down: 1, wet: .5, deep: .4 }); note('piano', 'F5', beat(DROP + 1), { db: -11, len: 2, down: 1, wet: .5, deep: .3, pan: .1 }); note('piano', 'Gs5', beat(DROP + 2), { db: -11, len: 2, down: 1, wet: .5, deep: .3, pan: -.1 }); note('piano', 'C6', beat(DROP + 3), { db: -11, len: 1.4, down: .7, wet: .5, deep: .3, pan: .15 });
const rise = T.sign - T.drop - .06, grow = x => .25 + .75 * smooth(x, .1, rise) ** 1.4;
[['contrebasse', 'Cs2', 0], ['tuba', 'Cs2', 0, -4], ['cor', 'Cs4', -.3, -4], ['cor', 'F4', .3, -6]].forEach(([i, n, p, k = 0]) => note(i, n, T.drop + .05, { len: rise, db: -16 + k, pan: p, shape: grow, up: .08, down: .04, wet: .4, deep: .1, high: x => 1200 + 3600 * smooth(x, 0, rise) ** 2 }));
play('roulement', T.drop + .45, { rate: .42, len: rise - .45, db: -13, shape: x => smooth(x, 0, rise - .45) ** 2, down: .03, wet: .35, high: 2200 }); suck(T.sign - .04, 1.3, 1);
for (let i = 0; i < 4; i++) play('tom', beat(NAME - 1) + i / 8, { rate: .80 - .08 * i, db: -12 + 1.6 * i, to: hits, wet: .4, pan: i % 2 ? .4 : -.4 });
// 10. Le nom.
const FINAL = [['tuba', 'Cs2', 0], ['contrebasse', 'Cs2', .1], ['trombone', 'Gs2', -.35], ['trombone', 'F3', .35, -4], ['cor', 'F3', -.5, -2], ['cor', 'C4', .5, -5]];
impact(T.sign, 0, { tune: .94, bright: 1, brass: FINAL }); unfold(T.sign, -3);
chord(T.sign + .02, LENGTH - T.sign - .1, [['contrebasse', 'Cs2', 0], ['violoncelle', 'Gs2', -.45], ['violoncelle', 'F3', .45], ['violoncelle', 'C4', -.15, -4], ['cor', 'Gs3', .25, -6]], -17, x => (.55 + .45 * Math.exp(-x * .6)) * (1 - smooth(x, 2.4, 4.7)));
play('verre', T.sign + .6, { rate: .4715, len: 4.0, db: -28, up: 1.0, down: 1.6, wet: .7, deep: .6, high: 3500, pan: x => mix(-.6, .6, x / 4) });
for (const [n, v, db, p] of [[2, 'F4', -12, -.2], [3, 'Gs4', -13, 0], [4, 'C5', -11, .15], [6, 'F5', -10, .25]]) note('piano', v, beat(NAME + n), { db, pan: p, len: 3, down: 1.5, wet: .5, deep: .45, high: 5200 });
note('piano', 'Cs2', beat(NAME + 6), { db: -20, len: 2.5, down: 1.2, wet: .5, deep: .4 });
drip(2, LENGTH - .72, .80, -12, .1);   // Une dernière goutte, sur le noir.

// ───────────── La salle ───────────── Son empreinte, telle quelle, puis à demi-vitesse : deux fois plus grande.
function fft(re, im, inverse) { const n = re.length; for (let i = 1, j = 0; i < n; i++) { let b = n >> 1; for (; j & b; b >>= 1) j ^= b; j ^= b; if (i < j) { [re[i], re[j]] = [re[j], re[i]]; [im[i], im[j]] = [im[j], im[i]]; } } for (let s = 2; s <= n; s <<= 1) { const h = s >> 1, a = (inverse ? TAU : -TAU) / s, c = new Float64Array(h), d = new Float64Array(h); for (let k = 0; k < h; k++) { c[k] = Math.cos(a * k); d[k] = Math.sin(a * k); } for (let i = 0; i < n; i += s) for (let k = 0; k < h; k++) { const p = i + k, q = p + h, x = re[q] * c[k] - im[q] * d[k], y = re[q] * d[k] + im[q] * c[k]; re[q] = re[p] - x; im[q] = im[p] - y; re[p] += x; im[p] += y; } } if (inverse) for (let i = 0; i < n; i++) { re[i] /= n; im[i] /= n; } }
function hall(source, rate, low, high, gain) {
  const s = tape('salle'), len = Math.floor((s.l.length - 4) / rate), M = 1 << Math.ceil(Math.log2(N + len));
  return [0, 1].map(c => { const a = c ? s.r : s.l, re = new Float64Array(M), im = new Float64Array(M), hr = new Float64Array(M), hi = new Float64Array(M), f = new Filter(), h = new Filter(); let e = 0;
    for (let i = 0; i < len; i++) { const p = i * rate, k = p | 0, v = h.run(f.run(a[k] + (a[k + 1] - a[k]) * (p - k), high), low, true); hr[i] = v; e += v * v; } e = Math.sqrt(e); re.set(source[c]); fft(re, im); fft(hr, hi);
    for (let i = 0; i < M; i++) { const x = re[i] * hr[i] - im[i] * hi[i]; im[i] = re[i] * hi[i] + im[i] * hr[i]; re[i] = x; } fft(re, im, true); const out = new Float32Array(N); for (let i = 0; i < N; i++) out[i] = re[i] / e * gain; return out; });
}
const near = hall(room, 1, 140, 6500, .9), wide = hall(far, .5, 160, 4200, 1.0);

// ───────────── Le mixage ─────────────
// Les vrais silences : la salle elle-même s'éteint juste avant les coups, et pendant « Le silence ».
const CUTS = [[T.splash - .42, .22, T.splash], [T.nuit + 1.55, .45, T.goutte + .30], [T.drop - .05, .04, T.drop], [T.sign - .05, .03, T.sign]];
const gate = t => { let g = 1; for (const [a, d, b] of CUTS) if (t > a && t < b) g = Math.min(g, 1 - smooth(t, a, a + d)); return g * (1 - smooth(t, LENGTH - .25, LENGTH)); };
for (const b of [...hits, ...bed, ...near, ...wide]) if (!b.every(Number.isFinite)) throw new Error('mixage invalide');
const L = new Float32Array(N), R = new Float32Array(N); let env = 0;
for (let i = 0; i < N; i++) {
  const t = i / SR, h = Math.max(Math.abs(hits[0][i]), Math.abs(hits[1][i])); env = Math.max(h, env * Math.exp(-1 / (SR * .28))); const duck = 1 / (1 + 1.5 * env), g = gate(t), b = g * (t < T.mission ? 1 - .92 * smooth(t, T.touches + .06, T.touches + .14) : 1);   // Sous les deux touches, tout se tait sauf elles.
  L[i] = hits[0][i] * g + bed[0][i] * duck * b + (near[0][i] + wide[0][i]) * b * mix(1, duck, .35); R[i] = hits[1][i] * g + bed[1][i] * duck * b + (near[1][i] + wide[1][i]) * b * mix(1, duck, .35);
}
// La console : le grave au centre, un coupe-bas, une saturation douce, puis un limiteur qui voit venir.
const f = [new Filter(), new Filter()], side = new Filter(), DRIVE = .92, CEIL = dB(-1.6), LOOK = Math.round(SR * .004);
for (let i = 0; i < N; i++) { const m = (L[i] + R[i]) / 2, s = side.run((L[i] - R[i]) / 2, 130, true) * .85; L[i] = m + s; R[i] = m - s; L[i] = Math.tanh(f[0].run(L[i], 24, true) * DRIVE) * .98; R[i] = Math.tanh(f[1].run(R[i], 24, true) * DRIVE) * .98; }
const need = new Float32Array(N); for (let i = 0; i < N; i++) need[i] = Math.min(1, CEIL / Math.max(1e-6, Math.abs(L[i]), Math.abs(R[i])));
const pcm = Buffer.alloc(44 + N * 4); let g = 1, dither = 1;
for (let i = 0; i < N; i++) { let m = 1; for (let j = 0; j <= LOOK && i + j < N; j += 4) m = Math.min(m, need[i + j]); g = m < g ? mix(g, m, .035) : mix(g, 1, 1 / (SR * .12)); const k = Math.min(g, need[i]); for (const [c, x] of [[0, L[i]], [1, R[i]]]) { dither = (dither * 16807) % 2147483647; pcm.writeInt16LE(Math.round(clamp(x * k, -1, 1) * 32766 + dither / 2147483647 - .5), 44 + i * 4 + c * 2); } }
pcm.write('RIFF', 0); pcm.writeUInt32LE(36 + N * 4, 4); pcm.write('WAVEfmt ', 8); pcm.writeUInt32LE(16, 16); pcm.writeUInt16LE(1, 20); pcm.writeUInt16LE(2, 22); pcm.writeUInt32LE(SR, 24); pcm.writeUInt32LE(SR * 4, 28); pcm.writeUInt16LE(4, 32); pcm.writeUInt16LE(16, 34); pcm.write('data', 36); pcm.writeUInt32LE(N * 4, 40);
fs.writeFileSync(outFile, pcm);
