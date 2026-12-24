// « La goutte ». Une goutte tombe sur l'écran du Mac, juste sur l'encoche, et devient la barre. Puis tout s'enchaîne, chaque coupe sur un battement, jusqu'au nom.
// Du cinéma : cinémascope (2,39:1), 24 images par seconde, obturateur à 180°, des plans et des coupes.
const DURATION = 24, FPS = 24, SHUTTER = .5 / FPS, W = 1920, H = 804, CUES = [], cue = (t, name, p) => CUES.push({ t, name, p });
const slow = x => { x = clamp(x); return x * x * x * (x * (6 * x - 15) + 10); }, glide = (t, a, b) => slow((t - a) / (b - a));
/// Des valeurs clés reliées sans jamais s'arrêter net : [instant, valeur], pente continue (cubique monotone).
function curve(keys) {
  const n = keys.length, x = keys.map(k => k[0]), many = Array.isArray(keys[0][1]), Y = (many ? keys[0][1] : [0]).map((_, j) => keys.map(k => many ? k[1][j] : k[1]));
  const M = Y.map(y => { const d = y.slice(1).map((v, i) => (v - y[i]) / (x[i + 1] - x[i])); return y.map((_, i) => i === 0 || i === n - 1 ? 0 : d[i - 1] * d[i] <= 0 ? 0 : 2 / (1 / d[i - 1] + 1 / d[i])); });
  return t => { const i = clamp(x.findIndex(v => v > t) - 1, 0, n - 2), at = t >= x[n - 1] ? n - 2 : t <= x[0] ? 0 : i, h = x[at + 1] - x[at], u = clamp((t - x[at]) / h), v = Y.map((y, j) => (1 + 2 * u) * (1 - u) ** 2 * y[at] + u * (1 - u) ** 2 * h * M[j][at] + u * u * (3 - 2 * u) * y[at + 1] + u * u * (u - 1) * h * M[j][at + 1]); return many ? v : v[0]; };
}
/// La secousse d'un impact, pour une caméra portée par une grue lourde.
const shake = (t, at, k) => { const x = t - at; return x < 0 ? [0, 0, 0] : [Math.sin(x * 61) + .6 * Math.sin(x * 97 + 1), Math.sin(x * 73 + 2) + .6 * Math.sin(x * 109), Math.sin(x * 47 + 1)].map(v => v * k * Math.exp(-x * 6.5) * Math.min(1, x * 60)); };

// ───────────── Le montage ───────────── Tout se passe au même endroit : devant le Mac. Du premier regard sur la goutte à la barre ouverte, il n'y a pas de coupe.
// Une fois la barre ouverte, le film a un tempo : 120 battements par minute, soit douze images. Chaque plan est coupé sur un battement.
const beat = n => 214 / 24 + n / 2 - 1e-3;
const CUT = { dark: 0, take: 4.0, message: beat(4), casque: beat(7), charge: beat(9), volume: beat(11), lumiere: beat(12), minuteur: beat(13), silence: beat(14), wide: beat(16), sign: beat(20) }, SNAP = 6.15, HIT = 7.6, OPEN = HIT + 1.32, FALL = .5, HIT2 = beat(17);
SCREEN.tilt = .75;   // Le capot grand ouvert : ce qui tombe droit tombe sur l'écran.
cue(.4, 'air'); cue(1.0, 'rim'); cue(CUT.take, 'swell'); cue(SNAP - 1.1, 'neck'); cue(SNAP, 'snap'); cue(SNAP + .55, 'fall'); cue(HIT, 'splash'); cue(OPEN, 'open'); for (const k of ['message', 'casque', 'charge', 'volume', 'lumiere', 'minuteur', 'silence', 'wide']) cue(CUT[k], k); cue(HIT2, 'drop'); cue(CUT.sign, 'sign'); cue(DURATION, 'end');

// ───────────── La goutte ─────────────
// U : une unité de la goutte, en points d'écran. SPOT : où elle touche, juste sous l'encoche. Le contour de la couronne finit sur celui de la barre.
const U = 48, SPOT = 52, PANEL = [372, 104, 30], HIGH = 4.9, O = [0, (SCREEN.h + SCREEN.below - SPOT) * Math.cos(SCREEN.tilt), -(SCREEN.h + SCREEN.below - SPOT) * Math.sin(SCREEN.tilt)];
const hangs = curve([[0, 2.10], [.8, 1.55], [1.5, 1.08], [SNAP - CUT.take, .55]]);
/// Avant le choc : elle gonfle, son col s'étire et lâche, elle tombe. Le col tient tant que le rayon de fusion dépasse deux fois l'écart entre les deux masses.
function fallAt(t) {
  const x = t - SNAP; if (t >= HIT + .07) return null;
  if (x < 0) { const u = (t - CUT.take) / (SNAP - CUT.take), y = hangs(t - CUT.take), r = mix(.80, .98, glide(u, 0, .8)), e = mix(1.0, 1.10, u), gap = 2.78 - y - r * e; return { ball: [HIGH + y - .55, r, e, 1], hang: [HIGH + 2.47, Math.max(2 * gap * (1.012 + .8 * (1 - u) ** 1.4), 1.9 * (1 - u) ** .7 + .05), 1] }; }
  const h = t < HIT ? HIGH - 1.0 * x - (HIGH - .72 - 1.0 * (HIT - SNAP)) * (x / (HIT - SNAP)) ** 2 : .72 - 13 * (t - HIT);
  return { ball: [h, .98, 1.10 - .10 * clamp(x * 4) + .05 * Math.sin(x * 26) * Math.exp(-x * 3), 1], hang: [HIGH + 2.47 + x * .5, Math.max(.12, 2 * (2.0 + x * 5) * (1 - 14 * x) * .5), x < .5 ? 1 : 0] };
}
/// Les gouttelettes quittent les pointes de la couronne, puis retombent à la verticale.
const chance = n => { const x = Math.sin(n * 12.9898) * 43758.5453; return x - Math.floor(x); }, crest = s => 4.9 * s * Math.exp(-1.02 * s);
const spray = s => Array.from({ length: 13 }, (_, k) => { const born = .16 + .34 * chance(k + 3), x = s - born; if (x <= 0) return [0, 0, 0, 0]; const a = (k + .4 * (chance(k) - .5)) / 13 * 6.2832, fall = 1.75 * x * x, away = .62 + 1.62 * born ** .52 + .5 * crest(born) + (.55 + .8 * chance(k + 7)) * x, y = crest(born) + (2.6 + 1.3 * chance(k + 5)) * x - fall * Math.sin(SCREEN.tilt); return [Math.cos(a) * away * 1.1, y, Math.sin(a) * Math.min(away, 1.9 + .3 * away) + fall * Math.cos(SCREEN.tilt) * .6, (.05 + .085 * chance(k + 9)) * ease(y, -.2, .3)]; });
/// Après : la couronne jaillit, reste un instant suspendue, puis se couche et s'élargit jusqu'à la barre. pace : 1 au ralenti, plus pour aller vite.
function splashAt(x, pace = 1) {
  x *= pace; if (x < 0 || x > 2.4) return null;
  const c = slow((x - .74) / .80), s0 = .40 * (1 - Math.exp(-x / .075)) + .42 * x, R = .62 + 1.62 * s0 ** .52, over = 1 + .040 * Math.sin(Math.max(0, x - 1.30) * 9) * Math.exp(-Math.max(0, x - 1.30) * 3.2);
  const hx = mix(R, PANEL[0] / 2 / U, c) * over, hy = mix(1.42 * (1 - Math.exp(-R / 1.30)), (PANEL[1] - SPOT) / U, c) * over, r = mix(Math.min(hx, hy) * .98, PANEL[2] / U, c), high = 4.9 * s0 * Math.exp(-1.02 * s0) * (1 - c) ** 1.25;
  return { s: s0 + .5 * c, high, calm: 1 - ease(x, .85, 1.5), drops: spray(s0 + .9 * c), foot: [hx, hy, r, 1 - ease(x, 1.10, 1.52)], box: [2 * hx * U, SPOT + hy * U, r * U] };
}
function dropAt(t) {
  if (t >= CUT.take && t < CUT.message) { const a = fallAt(t), b = splashAt(t - HIT); return a || b ? { ...a, ...b } : null; }
  if (t >= CUT.wide && t < CUT.sign) { const x = HIT2 - t, b = splashAt(-x, 2.1), k = 1 - x / FALL; return x > -.04 ? { ball: [Math.max(-1, .72 + 8.4 * (1 - Math.max(0, k) ** 1.6) - (x < 0 ? 18 * -x : 0)), .95, 1.12, 1], ...b } : b; }
  return null;
}
/// La boîte où chercher la goutte, pour ne pas calculer le reste de l'image.
function around(d) {
  const sa = Math.sin(SCREEN.tilt), ca = Math.cos(SCREEN.tilt), lo = [1e3, 1e3, 1e3], hi = [-1e3, -1e3, -1e3], grow = (p, r) => p.forEach((v, i) => { lo[i] = Math.min(lo[i], v - r[i]); hi[i] = Math.max(hi[i], v + r[i]); }), up = h => [0, h * sa, -h * ca];
  if (d.ball) grow(up(d.ball[0]), [1.35, 1.35, 1.35]); if (d.hang?.[2]) grow(up(d.hang[0]), [2.4, 1.6, 1.6]);
  if (d.foot) { const f = d.foot, w = d.high > .02 || d.s < 1.9 ? 4.2 : 1; grow([0, 1.2, 0], [f[0] + w, d.high * 1.9 + 2.2, f[1] + w]); lo[1] = -.2; }
  return { lo, hi };
}

// ───────────── Les caméras ─────────────
// Pour la goutte : la hauteur visée au-dessus du point d'impact, le recul, la hauteur et l'angle d'où l'on regarde, le grossissement, la mise au point (1 : sur la goutte).
const TAKE = curve([[4.0, [160, 0, .12, -.40, 2.20, 1]], [6.15, [140, 0, .05, -.26, 2.40, 1]], [6.95, [112, 0, -.10, -.19, 2.44, 1]], [HIT, [40, 0, -.27, -.12, 2.62, 1]], [8.35, [40, 6, -.27, -.04, 2.85, 1]], [9.1, [2, 8, .26, .03, 3.40, 1]], [10.0, [-15, 14, .71, .06, 3.95, 1]], [12.6, [-16, 15, .76, -.05, 4.12, 1]]]);
// Pour l'écran : x, y visés, grossissement, lacet, tangage, roulis.
const SHOTS = [
  [CUT.dark, curve([[0, [-330, 600, .48, .46, -.34, .008]], [4.0, [-215, 330, .78, .26, -.42, .004]]])],
  [CUT.wide, curve([[CUT.wide, [410, 360, .52, -.44, -.36, -.014]], [CUT.sign + .1, [318, 380, .66, -.18, -.30, 0]]])],
  [CUT.sign, curve([[CUT.sign, [0, 492, 1.72, .0, .02, 0]], [CUT.sign + .6, [-14, 494, 1.42, -.09, .02, -.003]], [DURATION, [6, 492, 1.365, .045, .02, .003]]])]];
/// Les plans rapides : le contenu, la taille du verre, sa teinte, le fond, la force du coup, et la caméra (arrivée brusque, puis dérive).
const SEA = [[.004, .018, .026], [.045, .200, .260], [.34, .90, 1.05], [.40, .62, 1.10]], LEAF = [[.004, .020, .014], [.045, .220, .150], [.36, 1.0, .66], [.30, .70, .95]], EMBER = [[.030, .014, .008], [.290, .140, .070], [1.15, .72, .36], [1.05, .40, .36]], ROSE = [[.028, .008, .020], [.280, .075, .170], [1.10, .46, .62], [1.05, .58, .34]];
const NIGHT = [[.012, .010, .030], [.100, .080, .230], [.60, .52, 1.0], [.80, .36, .62]], BLUE = [[.006, .011, .026], [.075, .150, .370], [.46, .72, 1.20], [.80, .42, 1.00]];
const SHOW = [
  ['message', [392, 116, 32], [.20, .62, .46], BLUE, .55, [[0, [-46, 58, 5.6, .54, .12, .030]], [.28, [-12, 73, 4.25, .43, .08, .016]], [1.5, [8, 78, 3.80, .10, .02, -.006]]]],
  ['casque', [330, 94, 28], [.34, .58, .90], SEA, .50, [[0, [56, 46, 6.0, -.56, .06, -.030]], [.26, [12, 60, 4.75, -.44, .06, -.016]], [1, [2, 63, 4.45, -.32, .04, -.006]]]],
  ['charge', [330, 94, 28], [.26, .74, .44], LEAF, .55, [[0, [-10, 30, 6.4, .10, -.52, .012]], [.26, [0, 56, 4.85, .08, -.40, .006]], [1, [0, 60, 4.55, .04, -.30, 0]]]],
  ['volume', [303, 63, 21], [.62, .62, .74], NIGHT, .42, [[0, [-70, 34, 7.0, .38, .08, .026]], [.18, [-6, 47, 5.1, .28, .06, .012]], [.5, [0, 50, 4.8, .20, .05, .006]]]],
  ['lumiere', [303, 63, 21], [.95, .70, .34], EMBER, .42, [[0, [70, 34, 7.0, -.38, .08, -.026]], [.18, [6, 47, 5.1, -.28, .06, -.012]], [.5, [0, 50, 4.8, -.20, .05, -.006]]]],
  ['minuteur', [340, 112, 34], [.95, .55, .24], ROSE, .55, [[0, [0, 60, 3.2, .02, .03, 0]], [.20, [0, 72, 4.3, .01, .02, 0]], [.5, [0, 74, 4.6, 0, .02, 0]]]],
  ['silence', [340, 112, 34], [.46, .40, .86], NIGHT, 0, [[0, [0, 75, 4.5, -.05, .02, 0]], [1, [0, 77, 4.0, .05, .02, 0]]]],
].map(([id, box, tint, pal, amp, cam], i) => ({ id, i, at: CUT[id], end: Object.values(CUT).find(c => c > CUT[id]), box, tint, pal: pal.flat(), amp, cam: curve(cam.map(([x, v]) => [CUT[id] + x, v])) }));
const shot = t => t >= CUT.message && t < CUT.wide ? SHOW.findLast(s => t >= s.at) : null;
SHOTS.push(...SHOW.map(s => [s.at, s.cam])); SHOTS.sort((a, b) => a[0] - b[0]);
const HITS = [[HIT, .9], [OPEN, .30], ...SHOW.map(s => [s.at, s.amp]), [HIT2, .35], [CUT.sign, .8]];
/// La caméra à l'instant t, et la distance où l'objectif est au point.
function eyeAt(t) {
  const jolt = s => HITS.map(([a, g]) => shake(t, a, 5.5 * g / s)).reduce((a, b) => add(a, b));
  if (t >= CUT.take && t < CUT.message) { const [up, out, el, az, s] = TAKE(t), k = jolt(s), at = add(O, [k[0], up + k[1], out]), c = crane({ at, el, az, s, roll: k[2] * .002 }, W, H), h = fallAt(Math.min(t, HIT))?.ball[0] ?? 0, on = add(O, [0, U * h * (1 - glide(t, HIT - .5, HIT + .1)), 0]); return { ...c, s, near: Math.hypot(...add(on, c.C, -1)) }; }
  const [x, y, s, yaw, pitch, roll] = SHOTS.findLast(s => t >= s[0])[1](t), k = jolt(s); return { ...camera({ x: x + k[0], y: y + k[1], s, yaw, pitch, roll: roll + k[2] * .002 }, W, H), s, near: H * 1.9 / s };
}

// ───────────── La lumière ───────────── Les bleus de la goutte ; une couleur par plan rapide ; puis le petit jour.
const DAWN = [[.022, .020, .050], [.150, .120, .280], [.86, .66, .86], [1.10, .56, .40]].flat(), DEEP = BLUE.flat();
const palette = t => shot(t)?.pal ?? (t < CUT.message ? DEEP : DAWN);
/// Chaque coupe est un éclair : la lumière part trop haut et retombe aussitôt.
const phased = (start, during, after) => t => { const s = shot(t); return t < CUT.message ? start(t) : s ? during(t - s.at, s) : after(t); };
const bright = phased(curve([[0, .5], [2.2, .95], [3.8, 1.0], [6.8, 1.05], [HIT - .02, 1.0], [HIT + .06, 1.75], [HIT + .7, 1.15], [OPEN, 1.25], [12.599, 1], [12.6, 1.6], [13.2, 1.05], [15.999, 1], [16.0, 1.3], [16.6, .9], [17.7, .30], [19.399, .26], [19.4, 1.15], [HIT2 - .02, 1.05], [HIT2 + .08, 1.7], [HIT2 + 1, 1.35], [23.399, 1.35], [23.4, 2.6], [24.3, 1.30], [32, 1.15]]), (x, s) => s.id === 'silence' ? mix(.75, .27, ease(x, 0, .45)) : 1.22 + 1.1 * Math.exp(-x / .10), curve([[CUT.wide, 1.15], [HIT2 - .02, 1.05], [HIT2 + .06, 1.9], [HIT2 + .7, 1.35], [CUT.sign - .002, 1.40], [CUT.sign, 2.6], [CUT.sign + .8, 1.30], [DURATION, 1.15]]));
const lamp = phased(curve([[0, [-150, 40, 60]], [3.999, [120, 40, 60]], [4.0, [-130, 40, 60]], [HIT, [70, 40, 60]], [OPEN, [-200, 60, 60]], [10.2, [-60, 150, 60]], [12.599, [240, 130, 60]], [12.6, [240, 60, 60]], [13.9, [120, 160, 60]], [15.999, [-220, 140, 60]], [16.0, [-230, 60, 60]], [17.3, [-60, 165, 60]], [19.399, [190, 130, 60]], [19.4, [-200, 60, 90]], [23.399, [200, 120, 90]], [23.4, [-560, 470, 90]], [25.7, [60, 440, 90]], [32, [560, 430, 90]]]), (x, s) => { const k = x / (s.end - s.at), d = s.i % 2 ? 1 : -1; return [d * mix(-.62, .46, 1 - (1 - k) ** 2) * s.box[0], s.box[1] * mix(.55, 1.32, Math.min(1, k * 1.6)), 60]; }, curve([[CUT.wide, [-200, 60, 90]], [CUT.sign - .002, [200, 120, 90]], [CUT.sign, [-560, 470, 90]], [CUT.sign + 1.8, [60, 440, 90]], [DURATION, [560, 430, 90]]]));
const shine = phased(curve([[0, 1], [HIT, 1.2], [OPEN, 2.0], [10, 1.1], [12.599, 1], [12.6, 1.9], [13.5, 1], [15.999, 1], [16.0, 1.6], [17.5, .75], [19.399, .8], [19.4, 1], [23.4, 3.2], [24.7, 2.0], [32, 1.9]]), (x, s) => s.id === 'silence' ? .8 : 1.05 + 1.1 * Math.exp(-x / .22), curve([[CUT.wide, 1], [CUT.sign - .002, 1.1], [CUT.sign, 3.2], [CUT.sign + 1.1, 2.0], [DURATION, 1.9]]));
const wallZoom = phased(() => 1.25, () => 1.7, t => t < CUT.sign ? .8 : mix(.95, .9, (t - CUT.sign) / 5));
const haze = phased(curve([[0, 3], [3.999, 3], [4.0, 7], [HIT, 7], [10, 3.5], [12.6, 3]]), () => 3, () => 1.5);   // La brume bleue derrière le Mac.
const outline = curve([[0, 0], [.7, 0], [1.6, 2.6], [3.999, 2.6], [4.0, 1.1], [6.6, .9], [HIT, .5], [HIT + .3, 0], [32, 0]]);   // Le filet de lumière qui dessine l'encoche.

// ───────────── Le verre ─────────────
const boxTrack = new Track([179, 32, 10]), inkOn = new Track(.0), wobble = [], rings = [], tint = new Track([.85, .36, .46]);
boxTrack.to(HIT, PANEL, .01, 0); inkOn.to(HIT + 1.05, .9, .6, 0); wobble.push([HIT, .7], [OPEN - .1, .5]); rings.push([HIT, 1]);
// À chaque plan, le verre repart de l'encoche et claque à sa taille.
for (const s of SHOW) { boxTrack.to(s.at - .002, s.amp ? [196, 38, 14] : [330, 108, 33], .001, 0).to(s.at, s.box, .40, .36); tint.to(s.at - .002, s.tint, .001, 0); wobble.push([s.at, s.amp]); rings.push([s.at, s.amp * 1.1]); }
boxTrack.to(CUT.wide - .002, [179, 32, 10], .001, 0); inkOn.to(CUT.wide - .002, 0, .001, 0); tint.to(CUT.wide - .002, [.85, .36, .46], .001, 0); boxTrack.to(HIT2, PANEL, .01, 0); inkOn.to(HIT2 + .34, .9, .35, 0); wobble.push([HIT2, .6]); rings.push([HIT2, .9]);
const boxAt = t => dropAt(t)?.box ?? boxTrack.at(t);
const liquidAt = t => wobble.reduce((s, [a, g]) => t < a ? s : s + 4.6 * g * ease(t, a, a + .06) * Math.exp(-(t - a) * 1.9), 0) + .22;
const ringAt = t => { const r = rings.findLast(([a]) => t >= a); if (!r) return [0, 20, 0, 0]; const x = t - r[0]; return [0, 40, 20 + 430 * x, 70 * r[1] * Math.exp(-x * 1.1) * ease(x, 0, .05)]; };

// ───────────── Ce que montre la barre ─────────────
/// Une coupe est une coupe : un contenu n'existe qu'entre ses deux coupes. rate : pour jouer plus vite une animation de l'app.
const between = (at, end, make, rate = 1) => { const n = layers.length; make(); for (const l of layers.slice(n)) { l.at = at; l.end = end; if (rate !== 1) { const u = l.update; l.update = (s, l, t) => u(s * rate, l, t); } } };
const soft = (t, a, b, d = .55) => glide(t, a, a + d);
const music = (from, to) => layer(from + .1, to + .1, 'announce', `<div class="abs" id="cov" style="left:20px;top:42px;width:48px;height:48px;border-radius:11.500px;overflow:hidden;box-shadow:0 4px 12px rgba(0,0,0,.4)">${coverSvg(0)}<div class="abs" style="inset:0;border-radius:inherit;box-shadow:inset 0 0 0 .6px rgba(255,255,255,.2)"></div></div><div class="abs n" style="left:83px;top:47px">${names(COVERS[0].title, COVERS[0].artist)}</div><div class="abs w" style="right:22px;top:56px">${waveHtml(25, 20, rgb(brightOf(COVERS[0].rgb)))}</div>`,
  (_, l, t) => { const a = soft(t, from + .22, 0), b = soft(t, from + .42, 0), c = soft(t, from + .62, 0); const c0 = l.q('#cov'); c0.style.opacity = a; c0.style.transform = `translateY(${(1 - a) * -10}px) scale(${.86 + .14 * a})`; l.q('.n').style.opacity = b; l.q('.n').style.filter = b < .995 ? `blur(${(1 - b) * 5}px)` : 'none'; l.q('.w').style.opacity = c; drawWave(l.q('.wave'), t * .62, c); }, { enter: 'none' });
between(0, CUT.message, () => music(OPEN + .05, CUT.message)); between(CUT.wide, CUT.sign, () => { const again = music(HIT2 + .28, CUT.sign + .3).el; again.innerHTML = again.innerHTML.replace(/(id="|url\((?:&quot;|")?#)(?!cov")/g, '$1b'); });
const bubble = `<svg viewBox="0 0 60 60" width="40" height="40" style="display:block"><defs><linearGradient id="gm" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#7cf07a"/><stop offset="1" stop-color="#23b53c"/></linearGradient></defs><rect width="60" height="60" rx="14.500" fill="url(#gm)"/><path d="M30 12c-11.600 0-21 7.300-21 16.300 0 5.300 3.200 9.900 8.200 12.900-.3 2.200-1.500 4.200-3.400 5.800 3.800-.2 7-1.500 9.300-3.500 2.200.6 4.500.9 6.900.9 11.600 0 21-7.200 21-16.100S41.600 12 30 12Z" fill="#fff"/></svg>`;
const show = (l, q, a) => { const e = l.q(q); e.style.opacity = a; e.style.filter = a < .995 ? `blur(${((1 - a) * 5).toFixed(2)}px)` : 'none'; };
const quick = (t, at, d = .22) => outCubic((t - at) / d);
between(CUT.message, CUT.casque, () => layer(CUT.message, CUT.casque + 1, 'message', `<div class="abs m" style="left:23px;top:49px">${bubble}</div><div class="abs n" style="left:79px;right:22px;top:48px;text-shadow:0 1px 3px rgba(0,0,0,.3)"><div class="row t" style="justify-content:space-between"><span style="font-size:15px;font-weight:600">Camille</span><span style="font-size:11px;font-weight:500;color:rgba(255,255,255,.6)">Messages</span></div><div class="t" style="font-size:13px;font-weight:500;color:rgba(255,255,255,.84);margin-top:3px">Tu regardes la lune, toi aussi ?</div></div>`,
  (_, l, t) => { const a = quick(t, CUT.message + .06); show(l, '.m', a); l.q('.m').style.transform = `scale(${.7 + .3 * spring(t - CUT.message - .06, .36, .4)})`; show(l, '.n', quick(t, CUT.message + .15)); }, { enter: 'none' }));
between(CUT.casque, CUT.charge, () => arrival(CUT.casque - .10, CUT.charge + 1, { title: 'AirPods Pro', value: 'Connecté', ic: 'airpods', color: [.40, .72, 1], level: .78 }), 2.1);
between(CUT.charge, CUT.volume, () => arrival(CUT.charge - .10, CUT.volume + 1, { title: 'En charge', value: 'Chargeur 30 W', color: [.34, .90, .50], charger: true, level: .73 }), 2.1);
const steps = (at, from, by) => { const k = new Track(from); for (let i = 0; i < 4; i++) k.to(at + .04 + i * .0833, from + by * (i + 1), .14, .1); return k; };
between(CUT.volume, CUT.lumiere, () => levelLayer(CUT.volume - .16, CUT.lumiere + 1, 'volume', steps(CUT.volume, .25, .125)));
between(CUT.lumiere, CUT.minuteur, () => levelLayer(CUT.lumiere - .16, CUT.minuteur + 1, 'brightness', steps(CUT.lumiere, .38, .125)));
const dialled = (from, to, tone, ic, label, value, part, slowly) => between(from, to, () => layer(from, to + 1, [340, 112], `<div class="abs m" style="left:26px;top:43px">${ring(50, 4, rgb(tone), icon(ic, 21, rgb(tone)))}</div><div class="abs n" style="left:94px;top:42px"><div class="num c" style="font-size:31px;font-weight:400;line-height:1.1"></div><div class="t" style="font-size:12px;font-weight:500;color:rgba(255,255,255,.66);margin-top:1px">${label}</div></div>`,
  (_, l, t) => { show(l, '.m', quick(t, from + .04 * slowly)); setRing(l.q('.ring'), part(t - from)); show(l, '.n', quick(t, from + .09 * slowly, .20 * slowly)); l.q('.c').textContent = value(t - from); }, { enter: 'none' }));
dialled(CUT.minuteur, CUT.silence, TONE.timer, 'timer', 'Minuteur', x => clock(300 - Math.floor(x * 24)), x => 1 - .55 * x, 1);
dialled(CUT.silence, CUT.wide, TONE.focus, 'moon', 'Rien ne vous dérange', x => clock(1500 - (x > .6 ? 1 : 0)), x => .97 * glide(x, .05, .7), 2);
// ───────────── Les mots ─────────────
const words = [];
function say(from, to, text, { x = null, y = 672, size = 50, color = 'rgba(255,255,255,.95)', weight = 500, spacing = -.022, quick = .55, out = .28 } = {}) { const el = document.createElement('div'); el.className = 'cap'; el.style.cssText = `top:${y - size / 2}px;font-size:${size}px;font-weight:${weight};color:${color};${x === null ? '' : `left:${x}px;width:auto;text-align:left;white-space:pre;line-height:1.16;`}`; el.textContent = text; $('#text').append(el); words.push({ from, to, el, spacing, quick, out }); }
say(1.2, 3.9, 'Vous ne la\nregardiez plus.', { x: 190, y: 402, size: 58 }); say(4.7, 6.45, 'Regardez.', { x: 190, y: 402, size: 58 });
say(9.75, CUT.message, 'La musique.', { out: .03 });
for (const [id, text] of [['message', 'Un message.'], ['casque', 'Vos écouteurs.'], ['charge', 'La charge.'], ['volume', 'Le son.'], ['lumiere', 'La lumière.'], ['minuteur', 'Le temps.'], ['silence', 'Le silence.']]) { const s = SHOW.find(s => s.id === id), long = s.end - s.at > .8; say(s.at + (long ? .06 : 0), s.end, text, { quick: long ? .24 : .10, out: .03 }); }
say(HIT2 + .20, CUT.sign, 'Du verre.\nDe la lumière.', { x: 1330, y: 402, size: 58, quick: .32, out: .03 });
say(CUT.sign + 1.0, 23.4, 'Votre encoche prend vie.', { y: 610, size: 42, color: 'rgba(255,255,255,.92)', quick: .6 });
say(CUT.sign + 1.5, 23.4, 'Projet indépendant, sans lien avec Apple. Images recréées d’après l’app.', { y: 752, size: 16, weight: 400, color: 'rgba(255,255,255,.45)', spacing: 0, quick: .6 });
function drawWords(t) { for (const w of words) { const on = t > w.from && t < w.to; w.el.style.display = on ? 'block' : 'none'; if (!on) continue; const a = glide(t, w.from, w.from + w.quick), z = glide(t, w.to - w.out, w.to); w.el.style.opacity = a * (1 - z); const b = (1 - a) * 10 + z * 5; w.el.style.filter = b > .05 ? `blur(${b.toFixed(2)}px)` : 'none'; w.el.style.letterSpacing = (w.spacing + (1 - a) * .04 + .010 * clamp((t - w.from) / (w.to - w.from))).toFixed(4) + 'em'; } }

// ───────────── L'image ─────────────
const veil = curve([[0, 1], [.25, 1], [1.5, 0], [22.7, 0], [23.7, 1], [DURATION, 1]]);
const OPT = { ...LOGO, weight: 25 }, world = new Verre($('#gl'), OPT); let lens, prog;
const motion = (T, open) => [0, open];   // Le flou de mouvement est dans l'image elle-même : plusieurs prises par obturateur.
const FRONT = { x: 0, y: 470, s: 1 };
/// Le Mac, dans une cible. front : son écran seul, vu de face ; c'est ce que la goutte réfracte.
function screenAt(t, target, jit, front) {
  const e = front ? null : eyeAt(t), c = front ? camera(FRONT, 1600, 1060) : e, [w, h, r] = boxAt(t), p = palette(t), last = t >= CUT.sign, take = t >= CUT.take && t < CUT.message, wide = !take && !last && e?.s < 1, body = !last && t < CUT.message || wide, wet = dropAt(t)?.foot;
  world.into(target, { R: [target.w, target.h], jit, C: c.C, X: c.X, Y: c.Y, Z: c.Z, F: c.F * target.w / (front ? 1600 : W), T: t * 1.7 + 8 + (shot(t)?.i ?? 0) * 7, tilt: c.tilt, 'P[0]': [0, 1, 2, 3, 1, 0, 1].map(i => p.slice(i * 3, i * 3 + 3)), bright: Math.max(0, bright(t)), dusk: front || body ? 0 : last ? .25 : .55, wz: wallZoom(t), aura: front ? 0 : body ? haze(t) : 0, sweep: outline(t),
    box: [w, h, r, 0], glassOn: last ? 0 : wet ? clamp((t - (take ? HIT : HIT2)) / .05) : 1, tint: tint.at(t), halo: [0, 0, 0, 0], finger: [0, 0, 0, 0], keys: body ? .9 : 0, deckOn: !front && body ? 1 : 0, focus: front ? 1e4 : e.near, lens: wide ? 1.6 : take ? 2.4 : 1.9,
    ring: last ? [0, 480, 330 + 900 * (t - CUT.sign), 46 * Math.exp(-(t - CUT.sign) * 1.3)] : ringAt(t), drop: [0, 14, 0, 30], lamp: lamp(t), liquid: liquidAt(t), inkOn: clamp(inkOn.at(t)), bevel: 19, shine: shine(t), signOn: last ? .25 + .75 * ease(t, CUT.sign - .1, CUT.sign + .9) : 0, sign: [0, 480, .66, OPT.weight], signSize: world.sign.size });
}
function shoot(t, to, jit, i, n) {
  const d = dropAt(t); if (!d) return screenAt(t, to, jit);
  screenAt(t, lens.plate, jit); if (!i) screenAt(t, lens.front, [0, 0], true);
  const e = eyeAt(t); lens.run(prog, to, { ball: [0, 0, 1, 0], hang: [0, 1, 0, 0], foot: [1, 1, 1, 0], s: 0, high: 0, calm: 0, drops: spray(0), haze: haze(t) / 7, glow: add([0, 0, 0], add(palette(t).slice(3, 6), palette(t).slice(6, 9), .22), bright(t)), ...d, ...around(d), foot: d.foot ?? [1, 1, 1, 0], hang: [...(d.hang ?? [0, 1, 0]), 0], R: [to.w, to.h], jit, tilt: e.tilt, C: e.C, X: e.X, Y: e.Y, Z: e.Z, F: e.F * to.w / W, O, U, spot: SPOT, focus: e.near, lens: 2.4, turn: t < CUT.wide ? mix(-.75, .35, (t - CUT.take) / 4) : -.25, T: t, ior: n > 1 ? .034 * ((i * .618 + .5) % 1 - .5) : 0 }, { A: lens.plate, M: lens.front });
}
function seek(t) {
  const cut = Object.values(CUT).findLast(c => t >= c - 1e-6), next = Object.values(CUT).find(c => c > t + 1e-6) ?? DURATION, open = Math.min(SHUTTER, next - t - 4e-3), frame = Math.round(t * FPS), take = t >= CUT.take && t < CUT.message, wet = dropAt(t), fast = t - cut < .9 || (take && t > SNAP + .7 && t < HIT + .5) || (t > HIT2 - .7 && t < HIT2 + .5 && t < CUT.sign);
  const n = fast ? 8 : wet ? 6 : 3; lens.expose(n, lens.sharp, (i, to, jit) => shoot(t + open * i / Math.max(1, n - 1), to, jit, i, n));
  lens.develop(lens.scene, { fade: 1 - veil(t), frame, soft: wet ? .8 : 0, ...(take ? { blur: mix(18, 11, glide(t, OPEN - .3, OPEN + .6)), streak: .6, bloom: 1 } : t >= CUT.sign ? { blur: 6, streak: .5, bloom: 1 } : t >= CUT.wide || t < CUT.take ? { blur: 12, streak: .6, bloom: 1.25 } : { blur: 11, streak: .55, bloom: 1 }) });
  const flat = t >= OPEN && t < CUT.sign; $('#ui').style.display = flat ? 'block' : 'none';
  if (flat) { const [w, h, r] = boxAt(t); $('#ui').style.transform = eyeAt(t + open / 2).css(1); $('#clip').style.cssText = `left:${-w / 2}px;width:${w}px;height:${Math.max(h, 0)}px;border-radius:0 0 ${r}px ${r}px`; }
  drawLayers(t); for (const l of layers) if (t < l.at || t >= l.end) l.el.style.display = 'none';
  drawWords(t); $('#veil').style.display = 'none'; for (const e of ['#text', '#ui']) $(e).style.opacity = 1 - veil(t);
}
function ready(scale) { const c = $('#gl'); c.width = Math.round(W * scale); c.height = Math.round(H * scale); lens = new Optique(world.g, c.width, c.height); prog = lens.program(GOUTTE); return document.fonts.ready.then(() => { seek(11); seek(0); return { duration: DURATION, cues: CUES.sort((a, b) => a.t - b.t) }; }); }
