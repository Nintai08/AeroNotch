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
// La musique a sa piste et sa salle à elle : rien ne vient la hacher. En deux actes, avant et après la nuit : ce qui sonnait encore quand tout s'éteint ne revient pas.
const ACTS = [0, 1].map(() => ({ dry: bus(), nave: bus(), dome: bus() })), score = ACTS[0].dry;
/// Pose un enregistrement. rate : la vitesse, donc la hauteur ; from : où commencer dans la bande ; len : la durée dans le film ;
/// low, high : coupe-bas et coupe-haut, fixes ou variables ; shape : le volume dans le temps ; back : à l'envers, `t` étant alors la fin.
function play(name, t, { db = 0, rate = 1, from = 0, len = 60, pan = 0, low = 25, high = 20000, up = .002, down = .05, wet = .25, deep = 0, back = false, shape = null, to = bed, width = 1 } = {}) {
  const act = to === score ? ACTS[t >= T.goutte ? 1 : 0] : { dry: to, nave: room, dome: far }, [out, send, deepSend] = [act.dry, act.nave, act.dome], s = tape(name), total = s.l.length, start = from * SR, moving = typeof rate === 'function', r0 = moving ? rate(0) : rate, n = Math.min(Math.round(len * SR), moving ? 1e9 : Math.floor((total - start - 4) / r0)); if (n < 8 || start < 0) throw new Error(`${name} à ${t} s : hors de la bande`);
  const f = [new Filter(), new Filter(), new Filter(), new Filter(), new Filter(), new Filter()], g = dB(db), first = Math.round((back ? t - n / SR : t) * SR); let pos = start;
  const read = (a, p) => { const i = p | 0, u = p - i, y0 = a[Math.max(0, i - 1)], y1 = a[i], y2 = a[i + 1], y3 = a[i + 2]; return ((((y3 - y0) * .5 + (y1 - y2) * 1.5) * u + (y0 - 2.5 * y1 + 2 * y2 - .5 * y3)) * u + (y2 - y0) * .5) * u + y1; };
  for (let i = 0; i < n; i++) {
    const x = i / SR, tape_ = back ? (n - 1 - i) / SR : x; if (back) pos = start + (n - 1 - i) * r0; else if (i) pos += moving ? rate(x) : r0; if (pos >= total - 3) { if (back) continue; break; }
    let l = read(s.l, pos), r = read(s.r, pos); const hp = typeof low === 'function' ? low(x) : low, lp = typeof high === 'function' ? high(x) : high;
    l = f[0].run(l, hp, true); r = f[1].run(r, hp, true); if (lp < 19000) { l = f[4].run(f[2].run(l, lp), lp); r = f[5].run(f[3].run(r, lp), lp); }
    const e = g * Math.min(1, tape_ / up) * Math.min(1, (n / SR - tape_) / down) * (shape ? shape(x) : 1), p = typeof pan === 'function' ? pan(x) : pan, m = (l + r) / 2, sd = (l - r) / 2 * width, L = (m + sd) * Math.cos((p + 1) * Math.PI / 4) * 1.414 * e, R = (m - sd) * Math.sin((p + 1) * Math.PI / 4) * 1.414 * e, k = first + i;
    if (k < 0 || k >= N) continue; out[0][k] += L; out[1][k] += R; send[0][k] += L * wet; send[1][k] += R * wet; if (deep) { deepSend[0][k] += L * deep; deepSend[1][k] += R * deep; }
  }
}
const swell = (a, b, c, d) => x => smooth(x, a, b) * (1 - smooth(x, c, d));

// ───────────── Les instruments ───────────── Chaque note part de l'enregistrement le plus proche.
const NOTE = { C: 0, Cs: 1, D: 2, Ds: 3, E: 4, F: 5, Fs: 6, G: 7, Gs: 8, A: 9, As: 10, B: 11 }, midi = s => { if (typeof s === 'number') return s; const m = s.match(/^([A-G]s?)(\d)$/); return NOTE[m[1]] + 12 * (+m[2] + 1); };
const RACK = {}; for (const f of fs.readdirSync(bank)) { const m = f.match(/^(piano|contrebasse|violoncelle|tuba|trombone|cor|violons|celli|basses|harpe|feutre)_([A-G]s?\d)$/); if (m) (RACK[m[1]] ??= []).push([midi(m[2]), f]); }
function note(inst, n, t, opt = {}) { if (inst === 'piano') opt = { width: .55, ...opt }; const m = typeof n === 'string' ? midi(n) : n, [base, file] = RACK[inst].reduce((a, b) => Math.abs(b[0] - m) < Math.abs(a[0] - m) ? b : a); play(file, t, { rate: Math.pow(2, (m - base) / 12), ...opt }); }
/// Le hasard, toujours le même d'une fois sur l'autre.
let seed = 7; const luck = () => (seed = (seed * 16807) % 2147483647) / 2147483647;
/// Ce qu'il faut corriger pour que chaque enregistrement soit juste, en centièmes de demi-ton.
const OFF = { violons_A3: 2, violons_A4: 14, violons_A5: -6, violons_C4: -7, violons_C6: -20, violons_E4: 4, violons_E6: -5, violons_G3: -3, violons_G4: 13, violons_G6: 13, harpe_A4: -10, harpe_B3: -8, harpe_B5: -9, harpe_C5: -8, harpe_D4: -12, harpe_D6: -4, harpe_E3: -3, harpe_E5: -13, harpe_F6: -5, harpe_G3: -5, harpe_G5: -6, harpe_A2: -2, basses_G1: -4 };
/// Un pupitre d'orchestre : trois archets par note, chacun son enregistrement, sa place et son léger retard. Quand un archet arrive au bout, le suivant est déjà là.
function section(inst, n, t, len, { db = -28, pan = 0, up = .5, down = .8, high = 3600, players = 3, swell = null, wet = .45, deep = .5 } = {}) {
  const m = midi(n), near = [...RACK[inst]].sort((a, b) => Math.abs(a[0] - m) - Math.abs(b[0] - m));
  for (let j = 0; j < players; j++) {
    const [base, file] = near[j % Math.min(3, near.length)], rate = Math.pow(2, (m - base + (j - 1) * .045 - (OFF[file] ?? 0) / 100) / 12), start = t + j * .021, from = .10 + .22 * luck(), long = (tape(file).l.length / SR - from) / rate - .25;
    for (let x = 0; ;) { const rest = len - x, last = rest <= long, L = last ? rest : Math.min(long, rest - .9) * (x ? 1 : 1 - .16 * j), at0 = x; if (L < .3) break;
      play(file, start + x, { rate, from, len: L, db, to: score, wet, deep, high, pan: clamp(pan + (j - 1) * .28, -.95, .95), up: x ? Math.min(.6, L / 2) : Math.min(up, L / 2), down: last ? Math.min(down, L / 2) : Math.min(.6, L / 2), shape: swell && (y => swell(at0 + y)) }); if (last) break; x += L - .55; }
  }
}
/// Une nappe : des grains d'un enregistrement tenu, pris au hasard et fondus les uns dans les autres. Un chœur d'une seconde et demie dure ainsi autant qu'on veut.
function cloud(name, t, len, { rate = 1, db = -26, grain = .7, from = [.06, .5], up = .6, down = .8, swell = null, high = 7000, wide = .8, wet = .5, deep = .6 } = {}) {
  for (let x = -grain / 2; x < len - grain / 2; x += grain / 5) { const at0 = x, env = y => Math.sin(Math.PI * clamp(y / grain)) ** 2 * clamp((at0 + y) / up) * clamp((len - at0 - y) / down) * (swell ? swell(Math.max(0, at0 + y)) : 1); play(name, t + x, { rate: rate * (1 + (luck() - .5) * .006), from: mix(from[0], from[1], luck()), len: grain, db, to: score, wet, deep, high, pan: (luck() * 2 - 1) * wide, up: .004, down: .004, shape: env }); }
}
/// Le piano de la musique : feutré, la pédale tenue. Il attaque doucement et chante longtemps.
function felt(n, t, db, pan = 0, { len = 5, high = 8000, wet = .55, deep = .55 } = {}) { note('feutre', n, t, { to: score, db, pan, len, up: .005, down: Math.min(3, len * .6), high, wet, deep, width: .8, shape: x => .60 + 1.15 * (1 - Math.exp(-x * 1.7)) }); }
const pluck = (n, t, db, pan = 0, more = {}) => { const m = midi(n), [base, file] = RACK.harpe.reduce((a, b) => Math.abs(b[0] - m) < Math.abs(a[0] - m) ? b : a); play(file, t, { rate: Math.pow(2, (m - base - (OFF[file] ?? 0) / 100) / 12), to: score, db, pan, len: 4, down: 2, up: .003, high: 9000, wet: .55, deep: .5, ...more }); };
/// Une clochette, à la note voulue : la bande sonne 49 centièmes au-dessus d'un la.
const bell = n => hz(midi(n)) / 3620.9;

// ───────────── Les chocs ─────────────
const BOOM = 1.6592;   // L'instant exact de l'explosion dans la bande « boom ».
/// Un grand choc : une porte de hangar, une grosse caisse et un tom ralentis, le « boom », le bas du piano, des cymbales à mi-vitesse.
function impact(t, k = 0, { bright = 0, brass = null, piano = ['F1', 'C1'], boom = 0, tune = 1 } = {}) {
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
  if (piano) { note('piano', piano[0], t, { db: -10 + k, to, wet: .5, deep: .2, down: 2, len: 6, pan: -.1 }); note('piano', piano[1], t + .006, { db: -14 + k, to, wet: .5, deep: .2, down: 2, len: 6, pan: .1, high: 900 }); }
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
const T = Object.fromEntries(['rim', 'swell', 'neck', 'snap', 'fall', 'splash', 'open', 'message', 'casque', 'charge', 'touches', 'mission', 'micro', 'mute', 'volume', 'nuit', 'goutte', 'born', 'drop'].map(n => [n, at(n)])), OPEN = T.open;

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
play('verre_grave', T.splash + .6, { rate: .63, from: 1, len: 2.4, db: -20, up: .9, down: .4, wet: .5, deep: .3, high: 1500 });
suck(OPEN, .8, -9);
// 6. La couronne se couche et devient la barre : de l'eau, puis du métal et du verre.
/// Le verre qui se déploie.
function unfold(t, k) { play('plaque', t, { rate: .516, db: -13 + k, wet: .6, deep: .4, to: hits, high: 5000, pan: -.1 }); play('eclat', t + .01, { rate: .7207, db: -13 + k, wet: .6, deep: .4, to: hits, pan: .2 }); play('cloche2', t, { rate: .75, db: -13 + k, wet: .6, deep: .4, to: hits, high: 6000, pan: .1 }); play('passage', t - .38, { rate: 1.15, db: -13 + k, high: 3800, wet: .35, pan: x => mix(-.6, .6, x / 1.2) }); }
drip(1, OPEN - .30, .7, -14, -.3); drip(3, OPEN - .12, .55, -12, .3);
impact(OPEN, -7, { piano: ['Cs2', 'Cs1'], tune: 1.12, boom: -5, bright: -1, brass: [['tuba', 'Cs2', 0], ['trombone', 'Gs2', .3, -2], ['contrebasse', 'Cs2', -.3]] }); unfold(OPEN, 0);
// 7. Le tempo. 120 battements par minute, de la barre ouverte jusqu'à la nuit. Deux touches le suspendent, un doigt le fait monter, un autre l'éteint.
const BEAT = .5, beat = n => 214 / 24 + n * BEAT, on = t => Math.round((t - beat(0)) / BEAT), [TAP, MISSION, MICRO, LOUD, DARK] = [T.touches, T.mission, T.micro, T.volume, T.nuit].map(on), LAST = DARK + 3, DROP = on(T.drop);
/// Un coup sec, pour les coupes : les mêmes peaux et la même porte que le grand choc, sans sa traîne.
function strike(t, k = 0, { tune = 1, bright = 0 } = {}) {
  const to = hits; play('sub', t, { rate: .95 * tune, len: .5, db: -9 + k, to, wet: 0, down: .25, high: 170, shape: x => Math.exp(-x * 5) });
  play('caisse', t, { rate: .60 * tune, db: -5 + k, to, wet: .4, deep: .12 }); play('tom', t + .003, { rate: .52 * tune, db: -7 + k, to, wet: .45, deep: .12, pan: -.25 }); play('tom', t + .009, { rate: .45 * tune, db: -9 + k, to, wet: .45, deep: .12, pan: .3 });
  play('porte', t, { from: .165 - tape('porte').head, rate: .92 * tune, len: .5, db: -12 + k, to, wet: .4, down: .3 }); play('choc1', t, { rate: .8 * tune, db: -13 + k, to, wet: .4, pan: .15 });
  play('cymbale', t + .002, { len: 1.1, db: -23 + k + bright, to, wet: .3, down: .7, pan: .25 }); play('passage', t - .23, { rate: 1.9, len: .55, db: -16 + k, high: 5200, wet: .3, down: .2, pan: x => mix(-.6, .6, x / .5) });
}
/// Le volume du film obéit aux doigts : bas puis de plus en plus fort au bord droit ; au bord gauche, il s'étouffe comme l'écran s'éteint. En décibels, et le coupe-haut.
const ticks = cues.filter(c => c.name === 'tick'), hand = n => { const t = beat(n); return n < LOUD || n >= DROP ? [0, 20000] : n < DARK ? [mix(-13, 2.5, smooth(t, T.volume + .05, T.volume + .85)), mix(1500, 20000, smooth(t, T.volume, T.volume + .85) ** 2)] : [mix(1, -20, smooth(t, T.nuit + .2, T.nuit + 1.6)), 9000 * Math.exp(-3.9 * smooth(t, T.nuit + .1, T.nuit + 1.5))]; };
/// Le moteur : une grosse caisse sur chaque temps, des toms en 3-3-2, et tout qui se resserre. a, b : les battements ; v : l'élan, de 0 à 1.
function drive(a, b, v) {
  for (let i = 0; i < (b - a) * 4; i++) { const n = a + i / 4, t = beat(n), k = v(i / ((b - a) * 4)), pos = Math.round(n * 4) % 8, side = i % 2 ? .4 : -.4, accent = pos === 0 || pos === 3 || pos === 6, [vol, top] = hand(n);
    if (pos % 4 === 0 && i) play('caisse', t, { rate: .60, db: vol + mix(-19, -12, k), high: top, to: hits, wet: .25, len: .6, down: .3 });
    if (accent) play('tom', t, { rate: pos === 0 ? .56 : pos === 3 ? .66 : .74, db: vol + mix(-22, -14, k), high: top, wet: .35, deep: .08, pan: side });
    else if (k > .35) play('tom_doux', t, { rate: .8 + .1 * (pos % 3), db: vol + mix(-28, -17, k), high: top, wet: .3, pan: -side });
    if (k > .15) play('ride', t, { rate: 1.25, len: .11, db: vol + mix(-36, -26, k) + (pos % 4 === 2 ? 4 : 0) - (top < 5000 ? 60 : 0), low: 3500, down: .08, wet: .15, pan: side * .8 }); }
}
drive(1, TAP, k => .9 * k); drive(MISSION, LAST, k => .92 + .08 * k);
// Les coupes, chacune à sa hauteur.
[['message', -4.5, 1.12], ['casque', -4.5, 1.0], ['charge', -3.5, 1.08], ['touches', -7, 1.2], ['micro', -6.5, 1.08], ['volume', -6, 1.16], ['nuit', -2.5, 1.0]].forEach(([n, k, tune]) => strike(T[n], k, { tune, bright: 1 }));
// Ce que fait chaque plan : deux notes pour le message, le verre du casque, la charge qui monte, les deux touches, les fenêtres qui s'écartent, les crans sous le doigt.
play('cloche', T.message + .125, { rate: bell('Gs7'), db: -11, pan: .15, len: 2, down: 1, wet: .45, deep: .3 }); play('cloche', T.message + .25, { rate: bell('Cs8'), db: -9, pan: .25, len: 2, down: 1, wet: .45, deep: .3 });
play('eclat', T.casque + .125, { rate: 1.144, db: -17, wet: .5, deep: .3, pan: -.2 }); play('cloche2', T.casque + .25, { rate: 1.5, db: -16, wet: .5, deep: .3, len: 1.2, down: .7, pan: .2 });
play('verre_hante', T.charge + .04, { rate: x => .6 * Math.pow(2, 1.3 * x / .6), len: .6, db: -15, shape: x => .3 + .7 * x / .6, down: .05, wet: .3, high: 5200 }); play('cloche2', T.charge + .625, { rate: 2, db: -16, wet: .5, deep: .3, len: 1, down: .6 });
// Deux touches, et rien d'autre : tout s'est tu. Puis l'écran répond.
for (const [k, c] of cues.filter(c => c.name === 'tap').entries()) { const i = k < 2 ? k : k - 2; play('choc2', c.t, { rate: 1.5 + .25 * i, len: .22, db: -8, low: 180, down: .15, to: hits, wet: .5, deep: .2, pan: -.2 }); play('tom_doux', c.t, { rate: 1.5 + .2 * i, db: -9, to: hits, wet: .4, len: .4, down: .3 }); drip(1, c.t, 1.25 + .25 * i, -13, -.2); }
impact(T.mission, -4.5, { piano: ['As1', 'As0'], tune: 1.12, boom: -4, bright: 1, brass: [['tuba', 'As1', 0], ['trombone', 'F3', .3, -3], ['contrebasse', 'As1', -.2]] }); unfold(T.mission, -4);
for (let i = 0; i < 5; i++) play('passage', T.mission + .03 + .028 * i, { rate: 2.1 + .18 * i, len: .30, db: -17, high: 6500, up: .02, down: .2, wet: .4, pan: [-.6, 0, .6, -.35, .35][i] });
// Trois touches : le micro se coupe. Une braise de verre, grave, et l'étiquette qui sort du bord.
unfold(T.mute, -8); play('verre_grave', T.mute, { rate: .944, len: 1.1, db: -17, up: .16, down: .6, wet: .5, deep: .3, high: 1700 }); play('sub', T.mute, { rate: 1.3, len: .5, db: -15, to: hits, wet: 0, down: .3, high: 200, shape: x => Math.exp(-x * 5) }); play('cloche2', T.mute + .02, { rate: .5, len: 1.2, db: -17, down: .8, wet: .5, deep: .3, pan: -.25 });
// Les crans du doigt montent une gamme, puis redescendent celle de la nuit.
const UP = ['Cs7', 'Ds7', 'F7', 'Gs7', 'As7', 'Cs8', 'Ds8', 'F8', 'Gs8'], DOWN = ['Fs6', 'Gs6', 'As6', 'Cs7', 'Ds7', 'F7', 'Gs7', 'As7', 'Cs8'];
for (const c of ticks) { const up = c.t < T.nuit, v = c.p.v; play('choc2', c.t, { rate: 1.5 + .9 * v, len: .10, db: up ? -19 + 6 * v : -13, low: 450, down: .06, wet: .25, pan: up ? .3 : -.3 }); play('cloche', c.t, { rate: bell((up ? UP : DOWN)[Math.round(v * 8)]), len: .6, db: up ? -26 + 6 * v : -21, down: .4, wet: .5, deep: .2, pan: up ? .3 : -.3, high: up ? 9000 : 1200 + 5000 * v }); }
// 8. La nuit. Un verre descend avec la lumière, la salle se vide, puis plus rien.
play('verre_hante', T.nuit + .25, { rate: x => .95 * Math.pow(2, -1.5 * x / 1.5), len: 1.5, db: -19, up: .2, down: .3, wet: .5, deep: .4, high: x => 5200 * Math.exp(-1.5 * x) + 200, pan: x => mix(.3, -.4, x / 1.5) });
// 9. La goutte, seule. Un souffle de verre quand elle apparaît, l'air quand elle tombe.
play('verre', T.born, { rate: .944, len: T.drop - T.born - .1, db: -21, up: .45, down: .12, wet: .7, deep: .6, high: 4200, pan: .15 }); play('eclat', T.born + .12, { rate: 1.4413, db: -21, wet: .7, deep: .6, pan: -.15 });
play('passage', T.drop - .5, { rate: x => 2.3 - 1.5 * x, len: .46, db: -11, high: 3600, up: .2, down: .03, wet: .3 });
// 10. Un seul grand coup : la goutte touche le milieu de l'écran, tout se rallume, et le nom naît d'elle.
const FINAL = [['tuba', 'Cs2', 0], ['contrebasse', 'Cs2', .1], ['trombone', 'Gs2', -.35], ['trombone', 'F3', .35, -4], ['cor', 'F3', -.5, -2], ['cor', 'C4', .5, -5]];
impact(T.drop, 0, { piano: ['Cs2', 'Cs1'], tune: .94, bright: 1, brass: FINAL });
[[2, .52, -7, .1], [3, .42, -8, -.3], [1, .60, -10, .3]].forEach(([n, r, db, p], i) => drip(n, T.drop + .012 * i, r, db, p, { to: hits }));
play('embruns', T.drop + .02, { rate: 1.4, len: 2.4, db: -16, high: x => 11000 * Math.exp(-x * .9) + 900, low: 550, up: .01, down: 1.2, wet: .35, width: 1.4 });
// Les lettres se gonflent du centre vers les bords : du verre qui se déploie.
unfold(T.drop + .42, -4);
for (let i = 0; i < 4; i++) play('cloche', T.drop + .30 + .22 * i, { rate: bell(['Gs7', 'Cs8', 'F8', 'Gs8'][i]), len: 1.2, db: -23 - i, down: .8, wet: .6, deep: .4, pan: [-.2, .3, -.5, .6][i] });
play('verre', T.drop + .9, { rate: .4715, len: 4.2, db: -28, up: 1.0, down: 1.6, wet: .7, deep: .6, high: 3500, pan: x => mix(-.6, .6, x / 4.2) });
drip(2, LENGTH - .72, .80, -12, .1);   // Une dernière goutte, sur le noir.

// ───────────── La musique ───────────── Des cordes qui ne s'arrêtent pas, un chœur très loin, une harpe, un piano qu'on laisse résonner. L'accord change avec le plan.
// Du battement a au battement b : la basse, les violoncelles, les violons, le chœur (une tierce mineure, posée sur cette note), les quatre notes du piano qui coule, le volume.
const END = (LENGTH - beat(0)) / BEAT, SCORE = [
  [0, 4, 'Cs2', ['Gs2', 'F3'], ['Cs4', 'Gs4'], 'F4', ['Cs3', 'Gs3', 'Ds4', 'F4'], -3.5],
  [4, 7, 'As1', ['F2', 'Cs3'], ['Gs4', 'C5'], 'F4', ['As2', 'F3', 'C4', 'Cs4'], -2.5],
  [7, 9, 'Fs1', ['Cs3', 'As3'], ['F4', 'Cs5'], 'As3', ['Fs2', 'Cs3', 'Gs3', 'As3'], -1.5],
  [9, TAP, 'Gs1', ['Ds3', 'Gs3'], ['C5', 'Ds5'], 'C4', ['Gs2', 'Ds3', 'As3', 'C4'], -.5],
  [TAP, MISSION, null, [], ['Ds5', 'Gs5'], null, null, -4],
  [MISSION, MICRO, 'As1', ['F2', 'Cs3', 'F3'], ['Gs4', 'C5', 'F5'], 'F4', ['As2', 'F3', 'C4', 'Cs4'], 1.5],
  [MICRO, LOUD, 'Gs1', ['Ds3', 'C4'], ['Gs4', 'C5', 'Ds5'], 'C4', ['Gs2', 'Ds3', 'As3', 'C4'], 1],
  [LOUD, DARK, 'Fs1', ['Cs3', 'As3'], ['F4', 'Cs5', 'Gs5'], 'As4', ['Fs2', 'Cs3', 'Gs3', 'As3'], .5],
  [DARK, DARK + 3.6, 'Ds1', ['As2', 'Fs3'], ['F4', 'As4', 'Cs5'], 'As3', ['Ds3', 'As3', 'Cs4', 'F4'], .5],
  [DROP, DROP + 4, 'Cs2', ['Gs2', 'F3', 'Cs4'], ['F4', 'Gs4', 'C5', 'F5'], 'F4', ['Cs3', 'Gs3', 'Ds4', 'F4'], 1.5],
  [DROP + 4, DROP + 8, 'Fs1', ['Cs3', 'As3'], ['F4', 'Gs4', 'Cs5'], 'As3', ['Fs2', 'Cs3', 'Gs3', 'As3'], -3.5],
  [DROP + 8, END, 'Cs2', ['Gs2', 'F3'], ['Cs4', 'Gs4'], 'F4', ['Cs3', 'Gs3', 'Ds4', 'F4'], -6]];
for (const [a, b, bass, low, high, voice, run, k] of SCORE) {
  // L'archet parle un peu avant le temps, et lâche un peu après le suivant : les accords se fondent.
  const hit = a === DROP, t = beat(a) - (hit ? 0 : .14), len = beat(b) - t + (b === END ? -.05 : .5), up = hit ? .10 : a ? .42 : .9, push = x => .72 + .28 * smooth(x, 0, len);
  if (bass) { section('basses', bass, t, len, { db: -22 + k, up, high: 520, wet: .25, deep: .25, swell: push }); section('basses', midi(bass) + 12, t, len, { db: -28 + k, up, high: 900, players: 2, pan: .15, swell: push }); }
  low.forEach((n, i) => section('celli', n, t, len, { db: -25 + k, pan: [-.45, .40, -.1][i], up, high: 3600, swell: push }));
  high.forEach((n, i) => section('violons', n, t, len, { db: -25.5 + k - 1.0 * i, pan: [-.5, .45, -.25, .6][i], up: up * 1.25, high: 7500, swell: push }));
  if (voice) cloud('choeur', t, len, { rate: hz(midi(voice)) / 540.9, db: -21.5 + k, up: hit ? .25 : .7, down: .9, swell: push });
  // Le piano qui coule, en croches, la pédale tenue. Il hésite d'un rien, comme une main.
  if (run) for (let i = 0, n; (n = a + i * (a >= DROP + 4 ? 1 : .5)) < Math.min(b, a < DROP ? DARK + 2 : END - 2.5) - 1e-6; i++) felt(run[[0, 1, 2, 3, 2, 3, 1, 2][i % 8]], Math.max(beat(n) + (luck() - .5) * .014, beat(a)), -25 + k + (i % 4 ? 0 : 2) + luck() * 1.6, i % 2 ? .35 : -.35, { len: 3.2, high: 3800 });
}
// Le chant. Le même motif au début et à la fin : quatre notes qui montent, puis se posent.
for (const [n, v, db] of [[1, 'Gs4', -17], [2, 'Cs5', -16.5], [3, 'Ds5', -16], [4, 'F5', -14], [5.5, 'Ds5', -16], [6, 'C5', -16], [7, 'As4', -14.5], [8, 'Cs5', -15], [8.5, 'F5', -15], [9, 'Ds5', -14], [10, 'Gs5', -14], [MISSION, 'F5', -12], [MISSION + 1, 'Gs5', -13], [MISSION + 1.5, 'C6', -13.5], [MICRO, 'Ds5', -12.5], [MICRO + 1, 'C5', -13], [MICRO + 1.5, 'Gs4', -13.5], [LOUD, 'As4', -13], [LOUD + .5, 'Cs5', -12.5], [LOUD + 1, 'F5', -12], [LOUD + 1.5, 'Gs5', -11.5], [DARK, 'F5', -12], [DARK + 1, 'Ds5', -13], [DARK + 1.5, 'Cs5', -13], [DARK + 2, 'As4', -13],
  [DROP, 'F5', -12], [DROP + 2, 'Gs4', -13], [DROP + 3, 'Cs5', -13], [DROP + 4, 'F5', -11.5], [DROP + 5.5, 'Ds5', -13.5], [DROP + 6, 'Cs5', -13.5], [DROP + 8, 'Gs4', -14], [DROP + 9, 'F5', -16]]) { const t = beat(n) + (n % 1 ? .006 : .002); felt(v, t, db, .08); felt(midi(v) - 12, t + .009, db - 5, -.12, { high: 3000 }); }
// Dans le noir : deux notes, et des cordes si loin qu'on les devine. Elles grandissent jusqu'au choc.
felt('F5', T.born + .12, -18); felt('C6', T.born + .37, -22, .25);
const near0 = T.drop - T.born, dawn = x => .06 + .94 * smooth(x, 0, near0) ** 2; section('violons', 'Gs5', T.born, near0, { db: -40, up: .4, down: .1, high: 6000, swell: dawn, deep: .7 }); section('violons', 'C5', T.born, near0, { db: -40, up: .4, down: .1, swell: dawn, pan: -.3, deep: .7 }); cloud('choeur', T.born, near0, { rate: hz(midi('F4')) / 540.9, db: -38, up: .4, down: .1, swell: dawn });
// Le nom : la harpe suit les lettres, du centre vers les bords.
['Cs4', 'Gs4', 'C5', 'Ds5', 'F5', 'Gs5', 'C6', 'F6'].forEach((n, i) => pluck(n, T.drop + .06 + .135 * i, -19 - .5 * i, (i % 2 ? 1 : -1) * .1 * i));
for (const [n, v] of [[4, 'Fs2'], [8, 'Cs2'], [MISSION, 'As2'], [MICRO, 'Gs2'], [LOUD, 'Fs2'], [DROP, 'Cs3'], [DROP + 4, 'Fs2'], [DROP + 8, 'Cs3']]) if (n !== 8 && n !== 4) felt(v, beat(n), -15, 0, { high: 1800 });
/// La main sur le volume de la musique : elle retient son souffle sous les deux touches, monte avec un doigt, s'étouffe avec l'autre. En décibels, et le coupe-haut.
const fader = t => t >= T.goutte ? [0, 22000] : t >= T.nuit ? [mix(1, -34, smooth(t, T.nuit + .15, T.nuit + 1.7)), 22000 * Math.pow(.008, smooth(t, T.nuit + .05, T.nuit + 1.55))] : t >= T.volume - .05 ? [mix(mix(0, -9, smooth(t, T.volume - .05, T.volume + .07)), 1, smooth(t, T.volume + .08, T.volume + .92)), mix(mix(22000, 1500, smooth(t, T.volume - .05, T.volume + .07)), 22000, smooth(t, T.volume + .08, T.volume + .92) ** 2)] : [-9 * smooth(t, T.touches - .04, T.touches + .22) * (1 - smooth(t, T.mission - .16, T.mission + .10)) - 4 * smooth(t, T.micro - .02, T.micro + .08) * (1 - smooth(t, T.mute - .04, T.mute + .14)), 22000];

// ───────────── La salle ───────────── Son empreinte, telle quelle, puis à demi-vitesse : deux fois plus grande.
function fft(re, im, inverse) { const n = re.length; for (let i = 1, j = 0; i < n; i++) { let b = n >> 1; for (; j & b; b >>= 1) j ^= b; j ^= b; if (i < j) { [re[i], re[j]] = [re[j], re[i]]; [im[i], im[j]] = [im[j], im[i]]; } } for (let s = 2; s <= n; s <<= 1) { const h = s >> 1, a = (inverse ? TAU : -TAU) / s, c = new Float64Array(h), d = new Float64Array(h); for (let k = 0; k < h; k++) { c[k] = Math.cos(a * k); d[k] = Math.sin(a * k); } for (let i = 0; i < n; i += s) for (let k = 0; k < h; k++) { const p = i + k, q = p + h, x = re[q] * c[k] - im[q] * d[k], y = re[q] * d[k] + im[q] * c[k]; re[q] = re[p] - x; im[q] = im[p] - y; re[p] += x; im[p] += y; } } if (inverse) for (let i = 0; i < n; i++) { re[i] /= n; im[i] /= n; } }
function hall(source, rate, low, high, gain) {
  const s = tape('salle'), len = Math.floor((s.l.length - 4) / rate), M = 1 << Math.ceil(Math.log2(N + len));
  return [0, 1].map(c => { const a = c ? s.r : s.l, re = new Float64Array(M), im = new Float64Array(M), hr = new Float64Array(M), hi = new Float64Array(M), f = new Filter(), h = new Filter(); let e = 0;
    for (let i = 0; i < len; i++) { const p = i * rate, k = p | 0, v = h.run(f.run(a[k] + (a[k + 1] - a[k]) * (p - k), high), low, true); hr[i] = v; e += v * v; } e = Math.sqrt(e); re.set(source[c]); fft(re, im); fft(hr, hi);
    for (let i = 0; i < M; i++) { const x = re[i] * hr[i] - im[i] * hi[i]; im[i] = re[i] * hi[i] + im[i] * hr[i]; re[i] = x; } fft(re, im, true); const out = new Float32Array(N); for (let i = 0; i < N; i++) out[i] = re[i] / e * gain; return out; });
}
const near = hall(room, 1, 140, 6500, .9), wide = hall(far, .5, 160, 4200, 1.0), halls = ACTS.map(a => [a.dry, hall(a.nave, .9, 150, 6500, .9), hall(a.dome, .42, 180, 5200, 1.0)]);

// ───────────── Le mixage ─────────────
// Les vrais silences : la salle elle-même s'éteint juste avant les coups, et pendant le noir.
const CUTS = [[T.splash - .42, .22, T.splash], [T.nuit + 1.55, .45, T.goutte + .30, .25], [T.drop - .05, .04, T.drop]];
const gate = t => { let g = 1; for (const [a, d, b, open = 0] of CUTS) if (t > a && t < b + open) g = Math.min(g, t < b ? 1 - smooth(t, a, a + d) : smooth(t, b, b + open)); return g * (1 - smooth(t, LENGTH - .25, LENGTH)); };
for (const b of [...hits, ...bed, ...near, ...wide, ...halls.flat(2)]) if (!b.every(Number.isFinite)) throw new Error('mixage invalide');
const L = new Float32Array(N), R = new Float32Array(N), lp = Array.from({ length: 4 }, () => new Filter()); let env = 0, slow = 0;
for (let i = 0; i < N; i++) {
  const t = i / SR, h = Math.max(Math.abs(hits[0][i]), Math.abs(hits[1][i])); env = Math.max(h, env * Math.exp(-1 / (SR * .28))); const duck = 1 / (1 + 1.5 * env), g = gate(t), b = g * (1 - .92 * smooth(t, T.touches + .06, T.touches + .14) * (1 - smooth(t, T.mission - .01, T.mission + .05)));   // Sous les deux touches, tout se tait sauf elles.
  L[i] = hits[0][i] * g + bed[0][i] * duck * b + (near[0][i] + wide[0][i]) * b * mix(1, duck, .35); R[i] = hits[1][i] * g + bed[1][i] * duck * b + (near[1][i] + wide[1][i]) * b * mix(1, duck, .35);
  // La musique s'efface à peine sous les chocs, et en douceur : jamais d'un échantillon à l'autre.
  slow += (h - slow) / (SR * (h > slow ? .015 : .30)); const [v, top] = fader(t), m = dB(v - .8) * g / (1 + .55 * slow) * (1 - smooth(t, T.drop - .30, T.drop - .04) * (1 - smooth(t, T.drop - .004, T.drop + .008))) * (1 - smooth(t, LENGTH - 1.5, LENGTH - .1)); const [a, c, e] = halls[t < T.goutte + .15 ? 0 : 1]; let x = a[0][i] + c[0][i] + e[0][i], y = a[1][i] + c[1][i] + e[1][i];
  x = lp[1].run(lp[0].run(x, top), top); y = lp[3].run(lp[2].run(y, top), top);   // Toujours en marche : l'allumer en route claquerait.
  L[i] += x * m; R[i] += y * m;
}
// La console : le grave au centre, un coupe-bas, une saturation douce, puis un limiteur qui voit venir.
const f = [new Filter(), new Filter()], side = new Filter(), DRIVE = .92, CEIL = dB(-1.6), LOOK = Math.round(SR * .004);
for (let i = 0; i < N; i++) { const m = (L[i] + R[i]) / 2, s = side.run((L[i] - R[i]) / 2, 130, true) * .85; L[i] = m + s; R[i] = m - s; L[i] = Math.tanh(f[0].run(L[i], 24, true) * DRIVE) * .98; R[i] = Math.tanh(f[1].run(R[i], 24, true) * DRIVE) * .98; }
const need = new Float32Array(N); for (let i = 0; i < N; i++) need[i] = Math.min(1, CEIL / Math.max(1e-6, Math.abs(L[i]), Math.abs(R[i])));
const pcm = Buffer.alloc(44 + N * 4); let g = 1, dither = 1;
for (let i = 0; i < N; i++) { let m = 1; for (let j = 0; j <= LOOK && i + j < N; j += 4) m = Math.min(m, need[i + j]); g = m < g ? mix(g, m, .035) : mix(g, 1, 1 / (SR * .12)); const k = Math.min(g, need[i]); for (const [c, x] of [[0, L[i]], [1, R[i]]]) { dither = (dither * 16807) % 2147483647; pcm.writeInt16LE(Math.round(clamp(x * k, -1, 1) * 32766 + dither / 2147483647 - .5), 44 + i * 4 + c * 2); } }
pcm.write('RIFF', 0); pcm.writeUInt32LE(36 + N * 4, 4); pcm.write('WAVEfmt ', 8); pcm.writeUInt32LE(16, 16); pcm.writeUInt16LE(1, 20); pcm.writeUInt16LE(2, 22); pcm.writeUInt32LE(SR, 24); pcm.writeUInt32LE(SR * 4, 28); pcm.writeUInt16LE(4, 32); pcm.writeUInt16LE(16, 34); pcm.write('data', 36); pcm.writeUInt32LE(N * 4, 40);
fs.writeFileSync(outFile, pcm);
