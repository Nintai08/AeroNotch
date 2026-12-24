// « La goutte ». Une goutte tombe sur l'écran du Mac, juste sur l'encoche, et devient la barre. Puis tout s'enchaîne, chaque coupe sur un battement ; un doigt éteint l'écran, et une dernière goutte, tombée au milieu, le rallume sur le nom de l'app.
// Du cinéma : cinémascope (2,39:1), 24 images par seconde, obturateur à 180°, des plans et des coupes.
const DURATION = 27, FPS = 24, SHUTTER = .5 / FPS, W = 1920, H = 804, CUES = [], cue = (t, name, p) => CUES.push({ t, name, p });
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
const CUT = { dark: 0, take: 4.0, message: beat(4), casque: beat(7), charge: beat(9), touches: beat(11), mission: beat(12), micro: beat(14), volume: beat(16), nuit: beat(18), goutte: beat(22) }, SNAP = 6.15, HIT = 7.6, OPEN = HIT + 1.32, FALL = .5, HIT2 = beat(25);
SCREEN.tilt = .75;   // Le capot grand ouvert : ce qui tombe droit tombe sur l'écran.
cue(.4, 'air'); cue(1.0, 'rim'); cue(CUT.take, 'swell'); cue(SNAP - 1.1, 'neck'); cue(SNAP, 'snap'); cue(SNAP + .55, 'fall'); cue(HIT, 'splash'); cue(OPEN, 'open'); for (const k of ['message', 'casque', 'charge', 'touches', 'mission', 'micro', 'volume', 'nuit', 'goutte']) cue(CUT[k], k); cue(HIT2, 'drop'); cue(DURATION, 'end');

// ───────────── La goutte ─────────────
const BORN = beat(20.75);   // Presque un battement de noir complet, avant qu'elle apparaisse.
// U : une unité de la goutte, en points d'écran. SPOT : où elle touche, juste sous l'encoche. Le contour de la couronne finit sur celui de la barre.
const U = 48, SPOT = 52, PANEL = [372, 104, 30], HIGH = 4.9, onScreen = y => [0, (SCREEN.h + SCREEN.below - y) * Math.cos(SCREEN.tilt), -(SCREEN.h + SCREEN.below - y) * Math.sin(SCREEN.tilt)], O = onScreen(SPOT);
const HEART = 480, O2 = onScreen(HEART);   // La seconde tombe en plein milieu de l'écran, là où naît le nom.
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
/// Au milieu de l'écran (free), rien à dessiner : elle s'ouvre en rond et se fond dans la surface.
function splashAt(x, pace = 1, free = false) {
  x *= pace; if (x < 0 || x > 2.4) return null;
  const c = slow((x - .74) / .80), s0 = .40 * (1 - Math.exp(-x / .075)) + .42 * x, R = .62 + 1.62 * s0 ** .52, wide = free ? [R * 3.4, R * 3.4, R * 3.3] : [PANEL[0] / 2 / U, (PANEL[1] - SPOT) / U, PANEL[2] / U], over = 1 + .040 * Math.sin(Math.max(0, x - 1.30) * 9) * Math.exp(-Math.max(0, x - 1.30) * 3.2);
  const hx = mix(R, wide[0], c) * over, hy = mix(free ? R : 1.42 * (1 - Math.exp(-R / 1.30)), wide[1], c) * over, r = mix(Math.min(hx, hy) * .98, wide[2], c), high = 4.9 * s0 * Math.exp(-1.02 * s0) * (1 - c) ** 1.25;
  return { s: s0 + .5 * c, high, calm: 1 - ease(x, .85, 1.5), drops: spray(s0 + .9 * c), foot: [hx, hy, r, 1 - ease(x, 1.10, 1.52)], box: [2 * hx * U, SPOT + hy * U, r * U] };
}
function dropAt(t) {
  if (t >= CUT.take && t < CUT.message) { const a = fallAt(t), b = splashAt(t - HIT); return a || b ? { ...a, ...b } : null; }
  // La seconde naît dans le noir : une lueur la trouve, elle flotte un instant, puis tombe d'un coup.
  if (t >= BORN) { const x = HIT2 - t, b = splashAt(-x, 2.0, true), k = clamp(1 - x / FALL), y = t - BORN; return x > -.04 ? { ball: [Math.max(-1, x > 0 ? mix(HIGH + .25 * glide(t, BORN, HIT2 - FALL), .72, k ** 1.9) : .72 - 20 * -x), .30 + .66 * spring(y, .5, .22), 1.0 + .10 * Math.sin(y * 15) * Math.exp(-y * 3) + .14 * k, 1], lumen: 2.3 * glide(t, BORN - .05, BORN + .50) * (1 - .30 * ease(t, HIT2 - .1, HIT2 + .5)), ...b } : b; }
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
  [CUT.dark, curve([[0, [-330, 600, .48, .46, -.34, .008]], [4.0, [-215, 330, .78, .26, -.42, .004]]])]];
/// Les plans rapides : le contenu, la taille du verre, sa teinte, le fond, la force du coup, et la caméra (arrivée brusque, puis dérive).
const SEA = [[.004, .018, .026], [.045, .200, .260], [.34, .90, 1.05], [.40, .62, 1.10]], LEAF = [[.004, .020, .014], [.045, .220, .150], [.36, 1.0, .66], [.30, .70, .95]], EMBER = [[.030, .014, .008], [.290, .140, .070], [1.15, .72, .36], [1.05, .40, .36]], ROSE = [[.028, .008, .020], [.280, .075, .170], [1.10, .46, .62], [1.05, .58, .34]];
const NIGHT = [[.012, .010, .030], [.100, .080, .230], [.60, .52, 1.0], [.80, .36, .62]], BLUE = [[.006, .011, .026], [.075, .150, .370], [.46, .72, 1.20], [.80, .42, 1.00]];
const IRIS = [[.016, .014, .048], [.150, .120, .390], [.86, .70, 1.45], [1.15, .50, .90]];
const SHOW = [
  ['message', [392, 116, 32], [.20, .62, .46], BLUE, .55, [[0, [-46, 58, 5.6, .54, .12, .030]], [.28, [-12, 73, 4.25, .43, .08, .016]], [1.5, [8, 78, 3.80, .10, .02, -.006]]]],
  ['casque', [330, 94, 28], [.34, .58, .90], SEA, .50, [[0, [56, 46, 6.0, -.56, .06, -.030]], [.26, [12, 60, 4.75, -.44, .06, -.016]], [1, [2, 63, 4.45, -.32, .04, -.006]]]],
  ['charge', [330, 94, 28], [.26, .74, .44], LEAF, .55, [[0, [-10, 30, 6.4, .10, -.52, .012]], [.26, [0, 56, 4.85, .08, -.40, .006]], [1, [0, 60, 4.55, .04, -.30, 0]]]],
  ['touches', [179, 32, 10], [.40, .56, 1.0], IRIS, .30, [[0, [-150, 0, 800, .62, .34, 1.75]], [.5, [-196, 0, 772, .56, .26, 2.15]]], { crane: true, lens: 2.6 }],
  ['mission', [179, 32, 10], [.40, .56, 1.0], IRIS, .55, [[0, [-590, 120, 2.6, .34, .10, .020]], [.30, [-360, 420, .92, .26, .03, .010]], [1, [-345, 462, .81, .14, -.02, .004]]], { lens: 1.0 }],
  ['micro', [179, 32, 10], [.62, .62, .74], NIGHT, .50, [[0, [-330, 40, 470, .60, -.44, .80]], [.27, [-338, 48, 400, .52, -.36, .78]], [.60, [-452, 92, 70, .34, -.25, 1.12]], [1, [-450, 96, 60, .32, -.20, 1.17]]], { crane: true, lens: 1.3 }],
  ['volume', [179, 32, 10], [.62, .62, .74], ROSE, .45, [[0, [450, 110, 260, .50, -.62, .76]], [.3, [440, 134, 206, .58, -.42, .615]], [1, [446, 138, 200, .60, -.31, .635]]], { crane: true, lens: 1.3 }],
  ['nuit', [179, 32, 10], [.95, .70, .34], EMBER, .45, [[0, [-450, 110, 260, .50, .62, .76]], [.3, [-440, 134, 206, .58, .42, .615]], [2, [-410, 138, 196, .61, .20, .645]]], { crane: true, lens: 1.3 }],
].map(([id, box, tint, pal, amp, cam, more], i) => ({ id, i, ...more, at: CUT[id], end: Object.values(CUT).find(c => c > CUT[id]), box, tint, pal: pal.flat(), amp, cam: curve(cam.map(([x, v]) => [CUT[id] + x, v])) }));
const shot = t => t >= CUT.message && t < CUT.goutte ? SHOW.findLast(s => t >= s.at) : null;
SHOTS.push(...SHOW.filter(s => !s.crane).map(s => [s.at, s.cam])); SHOTS.sort((a, b) => a[0] - b[0]);
const HITS = [[HIT, .9], [OPEN, .30], ...SHOW.map(s => [s.at, s.amp]), [HIT2, .9]];
// La seconde goutte, jusqu'à la fin, sans coupe : de près dans le noir, puis, au choc, la grue monte face à l'écran et le nom se découvre.
const LAST = curve([[CUT.goutte, [0, O2[1] + 186, O2[2], .08, .20, 1.95]], [HIT2 - FALL, [0, O2[1] + 168, O2[2], .14, .10, 2.10]], [HIT2, [0, O2[1] + 52, O2[2], .27, .02, 2.22]], [HIT2 + .30, [0, O2[1] + 26, O2[2], .36, -.03, 2.10]], [HIT2 + 1.7, [-10, O2[1] - 8, O2[2] + 8, .76, -.07, 1.44]], [DURATION, [6, O2[1] - 8, O2[2] + 8, .77, .05, 1.36]]]);
/// La caméra à l'instant t, et la distance où l'objectif est au point.
function eyeAt(t) {
  const jolt = s => HITS.map(([a, g]) => shake(t, a, 5.5 * g / s)).reduce((a, b) => add(a, b));
  if (t >= CUT.take && t < CUT.message) { const [up, out, el, az, s] = TAKE(t), k = jolt(s), at = add(O, [k[0], up + k[1], out]), c = crane({ at, el, az, s, roll: k[2] * .002 }, W, H), h = fallAt(Math.min(t, HIT))?.ball[0] ?? 0, on = add(O, [0, U * h * (1 - glide(t, HIT - .5, HIT + .1)), 0]); return { ...c, s, near: Math.hypot(...add(on, c.C, -1)) }; }
  const g = shot(t)?.crane ? shot(t).cam : t >= CUT.goutte ? LAST : null;
  // Tourner autour d'un écran couché le ferait pencher : à la fin, la tête de la caméra rattrape, et le nom reste d'aplomb.
  if (g) { const [x, y, z, el, az, s] = g(t), k = jolt(s); return { ...crane({ at: [x + k[0], y + k[1], z], el, az, s, roll: k[2] * .002 - (t < CUT.goutte ? 0 : az * Math.sin(el)) }, W, H), s, near: H * 1.9 / s }; }
  const [x, y, s, yaw, pitch, roll] = SHOTS.findLast(s => t >= s[0])[1](t), k = jolt(s); return { ...camera({ x: x + k[0], y: y + k[1], s, yaw, pitch, roll: roll + k[2] * .002 }, W, H), s, near: H * 1.9 / s };
}

// ───────────── La lumière ───────────── Les bleus de la goutte ; une couleur par plan rapide ; puis le petit jour.
const DAWN = [[.022, .020, .050], [.150, .120, .280], [.86, .66, .86], [1.10, .56, .40]].flat(), DEEP = BLUE.flat();
const palette = t => shot(t)?.pal ?? (t < CUT.message ? DEEP : DAWN);
/// Chaque coupe est un éclair : la lumière part trop haut et retombe aussitôt.
const phased = (start, during, after) => t => { const s = shot(t); return t < CUT.message ? start(t) : s ? during(t - s.at, s) : after(t); };
const bright = phased(curve([[0, .5], [2.2, .95], [3.8, 1.0], [6.8, 1.05], [HIT - .02, 1.0], [HIT + .06, 1.75], [HIT + .7, 1.15], [OPEN, 1.25], [12.599, 1], [12.6, 1.6], [13.2, 1.05], [15.999, 1], [16.0, 1.3], [16.6, .9], [17.7, .30], [19.399, .26], [19.4, 1.15], [HIT2 - .02, 1.05], [HIT2 + .08, 1.7], [HIT2 + 1, 1.35], [23.399, 1.35], [23.4, 2.6], [24.3, 1.30], [32, 1.15]]), x => 1.22 + 1.1 * Math.exp(-x / .10), curve([[CUT.goutte, 1.2], [HIT2 - .02, 1.2], [HIT2 + .10, 2.3], [HIT2 + 1.0, 1.35], [DURATION, 1.15]]));
const lamp = phased(curve([[0, [-150, 40, 60]], [3.999, [120, 40, 60]], [4.0, [-130, 40, 60]], [HIT, [70, 40, 60]], [OPEN, [-200, 60, 60]], [10.2, [-60, 150, 60]], [12.599, [240, 130, 60]], [12.6, [240, 60, 60]], [13.9, [120, 160, 60]], [15.999, [-220, 140, 60]], [16.0, [-230, 60, 60]], [17.3, [-60, 165, 60]], [19.399, [190, 130, 60]], [19.4, [-200, 60, 90]], [23.399, [200, 120, 90]], [23.4, [-560, 470, 90]], [25.7, [60, 440, 90]], [32, [560, 430, 90]]]), (x, s) => { const k = x / (s.end - s.at), d = s.i % 2 ? 1 : -1; return [d * mix(-.62, .46, 1 - (1 - k) ** 2) * s.box[0], s.box[1] * mix(.55, 1.32, Math.min(1, k * 1.6)), 60]; }, curve([[CUT.goutte, [-560, 470, 90]], [HIT2 + .3, [-560, 470, 90]], [HIT2 + 2.4, [60, 440, 90]], [DURATION, [560, 430, 90]]]));
const shine = phased(curve([[0, 1], [HIT, 1.2], [OPEN, 2.0], [10, 1.1], [12.599, 1], [12.6, 1.9], [13.5, 1], [15.999, 1], [16.0, 1.6], [17.5, .75], [19.399, .8], [19.4, 1], [23.4, 3.2], [24.7, 2.0], [32, 1.9]]), x => 1.05 + 1.1 * Math.exp(-x / .22), curve([[CUT.goutte, 1], [HIT2, 1.2], [HIT2 + .5, 3.0], [HIT2 + 1.8, 2.0], [DURATION, 1.9]]));
const wallZoom = phased(() => 1.25, (x, s) => s.crane || s.id === 'mission' ? .8 : 1.7, t => mix(.97, .9, (t - CUT.goutte) / (DURATION - CUT.goutte)));
const haze = phased(curve([[0, 3], [3.999, 3], [4.0, 7], [HIT, 7], [10, 3.5], [12.6, 3]]), () => 3, () => 1.5);   // La brume bleue derrière le Mac.
const outline = curve([[0, 0], [.7, 0], [1.6, 2.6], [3.999, 2.6], [4.0, 1.1], [6.6, .9], [HIT, .5], [HIT + .3, 0], [32, 0]]);   // Le filet de lumière qui dessine l'encoche.

// ───────────── Les gestes du trackpad ─────────────
// Le volume monte sous un doigt, au bord droit ; la luminosité descend sous l'autre, au bord gauche, jusqu'à éteindre l'écran.
const TAPS = [CUT.touches + 1 / 6, CUT.touches + 1 / 3], loud = t => mix(.28, .92, glide(t, CUT.volume + .10, CUT.volume + .80)), sun = t => mix(.86, 0, slow((t - CUT.nuit - .30) / 1.35) * .5 + .5 * clamp((t - CUT.nuit - .30) / 1.35));
// Trois touches dans le coin du bas : le micro se coupe, et la lueur rouge de l'app monte au bas de l'écran (Glow.swift : vive un instant, puis posée).
const THREE = [.05, .17, .29].map(x => CUT.micro + x), MUTE = THREE[2] + .03;
const glowAt = t => { const x = t - MUTE; return t < CUT.micro || t >= CUT.goutte || x < 0 ? [0, 0] : [ease(x, 0, .22), x < .41 ? mix(.15, 1.75, outCubic(x / .41)) : mix(1.75, 1, glide(x, .41, 1.15))]; };
for (const t of [...TAPS, ...THREE]) cue(t, 'tap'); cue(MUTE, 'mute');
// Un cran sous le doigt à chaque huitième de la barre.
for (const [from, to, v] of [[CUT.volume, CUT.nuit, loud], [CUT.nuit, CUT.goutte, sun]]) for (let t = from + 1 / 240; t < to; t += 1 / 240) if (Math.floor(v(t) * 8) !== Math.floor(v(t - 1 / 240) * 8)) cue(t, 'tick', { v: v(t) });
cue(BORN, 'born');
function fingerAt(t) {
  const id = shot(t)?.id, x = t - (shot(t)?.at ?? 0);
  if (id === 'touches') { const last = TAPS.findLast(a => t >= a - .03) ?? 1e9; return [-268, 726, ease(t, last - .03, last + .02) * (1 - ease(t, last + .07, last + .13)) * 1.15, t < last ? 0 : 1 - ease(t, last, last + .34)]; }
  if (id === 'micro') { const last = THREE.findLast(a => t >= a - .03) ?? 1e9; return [-268, 985, ease(t, last - .03, last + .015) * (1 - ease(t, last + .05, last + .09)) * 1.15, t < last ? 0 : 1 - ease(t, last, last + .34)]; }
  if (id === 'volume') return [292, mix(985, 742, (loud(t) - .28) / .64), ease(x, .0, .10), 0];
  if (id === 'nuit') return [-292, mix(1000, 742, sun(t) / .86), ease(x, .04, .2) * (1 - ease(x, 1.62, 1.86)), 0];
  return [0, 0, 0, 0];
}
/// L'écran éteint, puis rallumé en onde ; et ce qui reste visible autour de lui.
const power = t => t < CUT.nuit ? [1, 0] : t < CUT.goutte ? [(sun(t) / .86) ** 1.3, 0] : [t > HIT2 + 1.1 ? 1 : 0, t > HIT2 ? 40 + 1900 * (1 - (1 - clamp((t - HIT2) / 1.05)) ** 2.2) : 0];
const night = t => t < CUT.nuit ? 1 : t < CUT.goutte ? mix(1, 0, glide(t, CUT.nuit + .7, CUT.nuit + 1.85)) : ease(t, HIT2, HIT2 + .5);
const out = new Track(0).to(CUT.mission - .002, 0, .001, 0).to(CUT.mission, 1, .34, .30).to(CUT.micro - .002, 0, .001, 0).to(MUTE, 1, .34, .30).to(CUT.volume - .002, 0, .001, 0).to(CUT.volume + .04, 1, .34, .28).to(CUT.nuit - .002, 0, .001, 0).to(CUT.nuit + .08, 1, .36, .28);
const RED = [1, .32, .34];
function haloAt(t) {
  const id = shot(t)?.id, on = out.at(t);
  if (id === 'mission') return { halo: [3, clamp(on), 0, mix(.75, 1.5, Math.exp(-(t - CUT.mission) / .25))], haloBox: [735 - 74 + (1 - on) * 190, 9 - (1 - on) * 62, 236, 106], haloCol: TONE.blue, haloDeep: deep(TONE.blue).map(v => v * .45) };
  if (id === 'micro') return { halo: [4, clamp(on), 0, mix(.55, 1.1, Math.exp(-Math.max(0, t - MUTE) / .25))], haloBox: [735 - 66 + (1 - on) * 176, 956 - 9 + (1 - on) * 62, 220, 106], haloCol: RED, haloDeep: deep(RED).map(v => v * .45) };
  if (id === 'volume' || id === 'nuit') { const v = id === 'volume' ? loud(t) : sun(t), c = id === 'volume' ? [.92, .88, 1] : TONE.yellow; return { halo: [id === 'volume' ? 1 : 2, clamp(on), 700 - 440 * v, .35 + .75 * v], haloBox: [735 - 9 + (1 - on) * 80, 478, 124, 300], haloCol: c, haloDeep: c.map(v => v * .07) }; }
  return { halo: [0, 0, 0, 0], haloBox: [0, 0, 1, 1], haloCol: [1, 1, 1], haloDeep: [0, 0, 0] };
}
// Mission Control : cinq fenêtres empilées s'écartent, l'une après l'autre.
const STACK = [[40, 470, 330, 215], [-60, 430, 360, 230], [90, 520, 300, 200], [-20, 500, 340, 220], [20, 450, 320, 210]], SPREAD = [[-452, 372, 205, 138], [-8, 330, 212, 146], [440, 372, 200, 134], [-236, 690, 196, 128], [228, 690, 206, 134]];
const winsAt = t => STACK.map((a, i) => { const k = spring(t - CUT.mission - .03 - .028 * i, .46, .24); return a.map((v, j) => mix(v, SPREAD[i][j], k)); });

// ───────────── Le verre ─────────────
const boxTrack = new Track([179, 32, 10]), inkOn = new Track(.0), wobble = [], rings = [], tint = new Track([.92, .50, .16]);
boxTrack.to(HIT, PANEL, .01, 0); inkOn.to(HIT + 1.05, .9, .6, 0); wobble.push([HIT, .7], [OPEN - .1, .5]); rings.push([HIT, 1]);
// À chaque plan, le verre repart de l'encoche et claque à sa taille.
for (const s of SHOW) { boxTrack.to(s.at - .002, s.box[1] > 40 ? [196, 38, 14] : s.box, .001, 0).to(s.at, s.box, .40, .36); tint.to(s.at - .002, s.tint, .001, 0); wobble.push([s.at, s.amp]); rings.push([s.at, s.amp * 1.1]); }
inkOn.to(CUT.touches - .002, 0, .001, 0); boxTrack.to(CUT.goutte - .002, [179, 32, 10], .001, 0); tint.to(CUT.goutte - .002, [.85, .36, .46], .001, 0);
const boxAt = t => dropAt(t)?.box ?? boxTrack.at(t);
const liquidAt = t => wobble.reduce((s, [a, g]) => t < a ? s : s + 4.6 * g * ease(t, a, a + .06) * Math.exp(-(t - a) * 1.9), 0) + .22;
const ringAt = t => { const r = rings.findLast(([a]) => t >= a); if (!r) return [0, 20, 0, 0]; const x = t - r[0]; return [0, 40, 20 + 430 * x, 70 * r[1] * Math.exp(-x * 1.1) * ease(x, 0, .05)]; };

// ───────────── Ce que montre la barre ─────────────
/// Une coupe est une coupe : un contenu n'existe qu'entre ses deux coupes. rate : pour jouer plus vite une animation de l'app.
const between = (at, end, make, rate = 1) => { const n = layers.length; make(); for (const l of layers.slice(n)) { l.at = at; l.end = end; if (rate !== 1) { const u = l.update; l.update = (s, l, t) => u(s * rate, l, t); } } };
const soft = (t, a, b, d = .55) => glide(t, a, a + d);
// Un morceau, un artiste et une pochette inventés pour le film : un vrai disque demanderait l'accord de ses ayants droit.
COVERS[0] = { title: 'Motus &amp; Biscuits', artist: 'Capitaine Velours', rgb: [1, .62, .20], length: 173, art: `<rect width="300" height="300" fill="#f39a2d"/><path d="M150 150L410 150L403 208Z M150 150L384 263L353 312Z M150 150L312 353L263 384Z M150 150L208 403L150 410Z M150 150L92 403L37 384Z M150 150L-12 353L-53 312Z M150 150L-84 263L-103 208Z M150 150L-110 150L-103 92Z M150 150L-84 37L-53 -12Z M150 150L-12 -53L37 -84Z M150 150L92 -103L150 -110Z M150 150L208 -103L263 -84Z M150 150L312 -53L353 -12Z M150 150L384 37L403 92Z" fill="#ffc35a"/><circle cx="150" cy="150" r="124" fill="#17131c"/>${[112, 102, 92].map(r => `<circle cx="150" cy="150" r="${r}" fill="none" stroke="#4a4152" stroke-width="2.500"/>`).join('')}<path d="M150 150L236 60A124 124 0 0 1 262 98Z" fill="#fff" opacity=".16"/><path d="M150 150L64 240A124 124 0 0 1 38 202Z" fill="#fff" opacity=".12"/><circle cx="150" cy="150" r="80" fill="#b9732f"/><circle cx="150" cy="147" r="77" fill="#e6ad63"/>${[[112, 98, 9], [186, 92, 8], [208, 150, 8], [92, 152, 8], [150, 88, 6], [122, 206, 8], [180, 208, 7]].map(([x, y, r]) => `<circle cx="${x}" cy="${y}" r="${r}" fill="#5b2f17"/>`).join('')}<path d="M108 134q14 -15 28 0M164 134q14 -15 28 0" fill="none" stroke="#2a1510" stroke-width="8" stroke-linecap="round"/><path d="M106 174H194" stroke="#2a1510" stroke-width="7" stroke-linecap="round"/><path d="${[116, 131, 146, 161, 176].map(x => `M${x} 163V185`).join('')}" stroke="#2a1510" stroke-width="6" stroke-linecap="round"/><rect x="186" y="167" width="24" height="14" rx="5" fill="#dfe6ee" stroke="#2a1510" stroke-width="4"/>` };
const music = (from, to) => layer(from + .1, to + .1, 'announce', `<div class="abs" id="cov" style="left:20px;top:42px;width:48px;height:48px;border-radius:11.500px;overflow:hidden;box-shadow:0 4px 12px rgba(0,0,0,.4)">${coverSvg(0)}<div class="abs" style="inset:0;border-radius:inherit;box-shadow:inset 0 0 0 .6px rgba(255,255,255,.2)"></div></div><div class="abs n" style="left:83px;top:47px">${names(COVERS[0].title, COVERS[0].artist)}</div><div class="abs w" style="right:22px;top:56px">${waveHtml(25, 20, rgb(brightOf(COVERS[0].rgb)))}</div>`,
  (_, l, t) => { const a = soft(t, from + .22, 0), b = soft(t, from + .42, 0), c = soft(t, from + .62, 0); const c0 = l.q('#cov'); c0.style.opacity = a; c0.style.transform = `translateY(${(1 - a) * -10}px) scale(${.86 + .14 * a})`; l.q('.n').style.opacity = b; l.q('.n').style.filter = b < .995 ? `blur(${(1 - b) * 5}px)` : 'none'; l.q('.w').style.opacity = c; drawWave(l.q('.wave'), t * .62, c); }, { enter: 'none' });
between(0, CUT.message, () => music(OPEN + .05, CUT.message));
const bubble = `<svg viewBox="0 0 60 60" width="40" height="40" style="display:block"><defs><linearGradient id="gm" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#7cf07a"/><stop offset="1" stop-color="#23b53c"/></linearGradient></defs><rect width="60" height="60" rx="14.500" fill="url(#gm)"/><path d="M30 12c-11.600 0-21 7.300-21 16.300 0 5.300 3.200 9.900 8.200 12.900-.3 2.200-1.500 4.200-3.400 5.800 3.800-.2 7-1.500 9.300-3.500 2.200.6 4.500.9 6.900.9 11.600 0 21-7.200 21-16.100S41.600 12 30 12Z" fill="#fff"/></svg>`;
const show = (l, q, a) => { const e = l.q(q); e.style.opacity = a; e.style.filter = a < .995 ? `blur(${((1 - a) * 5).toFixed(2)}px)` : 'none'; };
const quick = (t, at, d = .22) => outCubic((t - at) / d);
between(CUT.message, CUT.casque, () => layer(CUT.message, CUT.casque + 1, 'message', `<div class="abs m" style="left:23px;top:49px">${bubble}</div><div class="abs n" style="left:79px;right:22px;top:48px;text-shadow:0 1px 3px rgba(0,0,0,.3)"><div class="row t" style="justify-content:space-between"><span style="font-size:15px;font-weight:600">Camille</span><span style="font-size:11px;font-weight:500;color:rgba(255,255,255,.6)">Messages</span></div><div class="t" style="font-size:13px;font-weight:500;color:rgba(255,255,255,.84);margin-top:3px">Toujours dispo pour ce soir\u202f? 😏</div></div>`,
  (_, l, t) => { const a = quick(t, CUT.message + .06); show(l, '.m', a); l.q('.m').style.transform = `scale(${.7 + .3 * spring(t - CUT.message - .06, .36, .4)})`; show(l, '.n', quick(t, CUT.message + .15)); }, { enter: 'none' }));
between(CUT.casque, CUT.charge, () => arrival(CUT.casque - .10, CUT.charge + 1, { title: 'AirPods Pro', value: 'Connecté', ic: 'airpods', color: [.40, .72, 1], level: .78 }), 2.1);
between(CUT.charge, CUT.touches, () => arrival(CUT.charge - .10, CUT.touches + 1, { title: 'En charge', value: 'Chargeur 30 W', color: [.34, .90, .50], charger: true, level: .73 }), 2.1);
// Le nom du geste et les barres debout, posés sur le verre qui sort du bord.
between(CUT.mission, CUT.micro, () => layer(CUT.mission, CUT.micro + 1, [190, 62], `<div class="abs row t" style="inset:0;padding:0 18px;gap:10px;font-size:14.500px;font-weight:600;text-shadow:0 0 5px rgba(0,0,0,.5)"><div style="width:28px">${icon('mission', 26, rgb(brightOf(TONE.blue)))}</div>Mission Control</div>`,
  (_, l, t) => { const on = out.at(t); l.el.style.left = -735 - (1 - on) * 190 + 'px'; l.el.style.top = -(1 - on) * 62 + 'px'; l.el.style.opacity = clamp((on - .5) / .4); }, { host: '#free', enter: 'none' }));
between(CUT.micro, CUT.volume, () => layer(CUT.micro, CUT.volume + 1, [176, 62], `<div class="abs row t" style="inset:0;padding:0 18px;gap:10px;font-size:14.500px;font-weight:600;text-shadow:0 0 5px rgba(0,0,0,.5)"><div style="width:24px">${icon('micOff', 24, rgb(brightOf(RED)))}</div>Micro coupé</div>`,
  (_, l, t) => { const on = out.at(t); l.el.style.left = -735 - (1 - on) * 176 + 'px'; l.el.style.top = 956 - 62 + (1 - on) * 62 + 'px'; l.el.style.opacity = clamp((on - .5) / .4); }, { host: '#free', enter: 'none' }));
const upright = (id, next, value, right, symbol, color) => between(CUT[id], CUT[next], () => layer(CUT[id], CUT[next] + 1, [71, 300], `<div class="abs col" style="inset:22px 0;align-items:center;gap:12px;text-shadow:0 0 4px rgba(0,0,0,.4)"><div class="num v" style="font-size:17px;font-weight:600"></div><div style="position:relative;flex:1;width:12px;border-radius:6px;background:rgba(255,255,255,.18)"><div class="abs f" style="left:0;bottom:0;width:12px;border-radius:6px;background:${color};box-shadow:0 0 18px ${color}"></div></div>${symbol}</div>`,
  (_, l, t) => { const on = out.at(t), v = value(t); l.el.style.left = (right ? 735 - 71 + (1 - on) * 80 : -735 - (1 - on) * 80) + 'px'; l.el.style.top = 478 - 150 + 'px'; l.el.style.opacity = clamp((on - .5) / .4); l.q('.v').textContent = Math.round(v * 100); l.q('.f').style.height = v * 100 + '%'; l.all('[data-w]').forEach(e => e.style.opacity = v > +e.dataset.w / 3 ? 1 : .3); }, { host: '#free', enter: 'none' }));
upright('volume', 'nuit', loud, true, speaker(22), '#fff'); upright('nuit', 'goutte', sun, false, icon('sun', 24, rgb(TONE.yellow)), rgb(TONE.yellow));
// ───────────── Les mots ─────────────
const words = [];
function say(from, to, text, { x = null, y = 672, size = 50, color = 'rgba(255,255,255,.95)', weight = 500, spacing = -.022, quick = .55, out = .28 } = {}) { const el = document.createElement('div'); el.className = 'cap'; el.style.cssText = `top:${y - size / 2}px;font-size:${size}px;font-weight:${weight};color:${color};${x === null ? '' : `left:${x}px;width:auto;text-align:left;white-space:pre;line-height:1.16;`}`; el.textContent = text; $('#text').append(el); words.push({ from, to, el, spacing, quick, out }); }
say(1.2, 3.9, 'Vous ne la\nregardiez plus.', { x: 190, y: 402, size: 58 }); say(4.7, 6.45, 'Regardez.', { x: 190, y: 402, size: 58 });
say(9.75, CUT.message, 'La musique.', { out: .03 });
for (const [id, text] of [['message', 'Un message.'], ['casque', 'Vos écouteurs.'], ['charge', 'La charge.']]) { const s = SHOW.find(s => s.id === id); say(s.at + .06, s.end, text, { quick: .24, out: .03 }); }
say(CUT.touches + .02, CUT.micro, 'Deux touches.', { x: 150, y: 402, size: 58, quick: .16, out: .03 });
say(CUT.micro + .02, CUT.volume, 'Trois touches.', { x: 150, y: 300, size: 58, quick: .16, out: .03 });
say(CUT.volume + .06, CUT.nuit, 'Un doigt.', { x: 1470, y: 300, size: 58, quick: .24, out: .03 });
say(CUT.nuit + .10, CUT.nuit + 1.80, 'Et la nuit tombe.', { x: 150, y: 300, size: 58, quick: .3, out: .5 });
say(beat(29) - .12, DURATION - .6, 'Votre encoche prend vie.', { y: 610, size: 42, color: 'rgba(255,255,255,.92)', quick: .6 });
say(beat(30), DURATION - .6, 'Projet indépendant, sans lien avec Apple. Images recréées d’après l’app.', { y: 752, size: 16, weight: 400, color: 'rgba(255,255,255,.45)', spacing: 0, quick: .6 });
function drawWords(t) { for (const w of words) { const on = t > w.from && t < w.to; w.el.style.display = on ? 'block' : 'none'; if (!on) continue; const a = glide(t, w.from, w.from + w.quick), z = glide(t, w.to - w.out, w.to); w.el.style.opacity = a * (1 - z); const b = (1 - a) * 10 + z * 5; w.el.style.filter = b > .05 ? `blur(${b.toFixed(2)}px)` : 'none'; w.el.style.letterSpacing = (w.spacing + (1 - a) * .04 + .010 * clamp((t - w.from) / (w.to - w.from))).toFixed(4) + 'em'; } }

// ───────────── L'image ─────────────
const veil = curve([[0, 1], [.25, 1], [1.5, 0], [DURATION - 1.3, 0], [DURATION - .3, 1], [DURATION, 1]]);
const OPT = { ...LOGO, weight: 25 }, world = new Verre($('#gl'), OPT); let lens, prog;
const motion = (T, open) => [0, open];   // Le flou de mouvement est dans l'image elle-même : plusieurs prises par obturateur.
const FRONT = { x: 0, y: 470, s: 1 };
/// Le Mac, dans une cible. front : son écran seul, vu de face ; c'est ce que la goutte réfracte.
function screenAt(t, target, jit, front) {
  const e = front ? null : eyeAt(t), c = front ? camera(FRONT, 1600, 1060) : e, [w, h, r] = boxAt(t), p = palette(t), last = t >= CUT.goutte, now = shot(t), take = t >= CUT.take && t < CUT.message, wide = !take && !last && (now ? now.crane : true), body = last || t < CUT.message || wide, wet = dropAt(t)?.foot;
  world.into(target, { R: [target.w, target.h], jit, C: c.C, X: c.X, Y: c.Y, Z: c.Z, F: c.F * target.w / (front ? 1600 : W), T: t * 1.7 + 8 + (now?.i ?? 0) * 7, power: power(t), night: night(t), mute: glowAt(t), 'wins[0]': winsAt(t), winOn: now?.id === 'mission' ? 1 : 0, ...haloAt(t), tilt: c.tilt, 'P[0]': [0, 1, 2, 3, 1, 0, 1].map(i => p.slice(i * 3, i * 3 + 3)), bright: Math.max(0, bright(t)), dusk: front ? 0 : last ? .25 * glide(t, HIT2 + .3, HIT2 + 1.6) : body ? 0 : now?.id === 'mission' ? .30 : .55, wz: wallZoom(t), aura: front ? 0 : body ? haze(t) * night(t) : 0, sweep: outline(t),
    box: [w, h, r, 0], glassOn: last ? 0 : wet ? clamp((t - HIT) / .05) : 1, tint: tint.at(t), finger: fingerAt(t), keys: body ? .9 : 0, deckOn: !front && body ? 1 : 0, focus: front ? 1e4 : e.near, lens: now?.lens ?? (wide ? 1.6 : take ? 2.4 : 1.9),
    ring: last ? [0, HEART, 30 + 760 * Math.max(0, t - HIT2), 82 * Math.exp(-Math.max(0, t - HIT2) * 1.5) * glide(t, HIT2 + .05, HIT2 + .26)] : ringAt(t), drop: [0, 14, 0, 30], lamp: lamp(t), liquid: liquidAt(t), inkOn: clamp(inkOn.at(t)), bevel: 19, shine: shine(t), signOn: last ? .16 * ease(t, HIT2 + .04, HIT2 + .3) + .84 * glide(t, HIT2 + .06, HIT2 + 1.35) : 0, sign: [0, HEART, .66, OPT.weight], signSize: world.sign.size });
}
function shoot(t, to, jit, i, n) {
  const d = dropAt(t); if (!d) return screenAt(t, to, jit);
  screenAt(t, lens.plate, jit); if (!i) screenAt(t, lens.front, [0, 0], true);
  const e = eyeAt(t); lens.run(prog, to, { ball: [0, 0, 1, 0], hang: [0, 1, 0, 0], foot: [1, 1, 1, 0], s: 0, high: 0, calm: 0, drops: spray(0), haze: haze(t) / 7, glow: add([0, 0, 0], add(palette(t).slice(3, 6), palette(t).slice(6, 9), .22), bright(t) * Math.max(power(t)[0], ease(power(t)[1], 0, 800))), lumen: 1, ...d, ...around(d), foot: d.foot ?? [1, 1, 1, 0], hang: [...(d.hang ?? [0, 1, 0]), 0], R: [to.w, to.h], jit, tilt: e.tilt, C: e.C, X: e.X, Y: e.Y, Z: e.Z, F: e.F * to.w / W, O: t < CUT.goutte ? O : O2, U, spot: t < CUT.goutte ? SPOT : HEART, focus: e.near, lens: 2.4, turn: t < CUT.goutte ? mix(-.75, .35, (t - CUT.take) / 4) : -.25, T: t, ior: n > 1 ? .034 * ((i * .618 + .5) % 1 - .5) : 0 }, { A: lens.plate, M: lens.front });
}
function seek(t) {
  const cut = Object.values(CUT).findLast(c => t >= c - 1e-6), next = Object.values(CUT).find(c => c > t + 1e-6) ?? DURATION, open = Math.min(SHUTTER, next - t - 4e-3), frame = Math.round(t * FPS), take = t >= CUT.take && t < CUT.message, wet = dropAt(t), fast = t - cut < .9 || (take && t > SNAP + .7 && t < HIT + .5) || (t > HIT2 - .7 && t < HIT2 + 1);
  const n = t > HIT2 - .02 && t < HIT2 + .62 ? 22 : (t >= CUT.mission && t < CUT.mission + .34) || (t >= CUT.micro + .22 && t < CUT.micro + .64) ? 14 : fast ? 8 : wet ? 6 : 3; lens.expose(n, lens.sharp, (i, to, jit) => shoot(t + open * i / Math.max(1, n - 1), to, jit, i, n));
  lens.develop(lens.scene, { fade: 1 - veil(t), frame, soft: wet ? .8 : 0, ...(take ? { blur: mix(18, 11, glide(t, OPEN - .3, OPEN + .6)), streak: .6, bloom: 1 } : t >= CUT.goutte ? { blur: mix(12, 6, glide(t, HIT2 + .2, HIT2 + 1.3)), streak: .55, bloom: mix(1.25, 1, glide(t, HIT2, HIT2 + 1)) } : t < CUT.take ? { blur: 12, streak: .6, bloom: 1.25 } : { blur: 11, streak: .55, bloom: 1 }) });
  const flat = t >= OPEN && t < CUT.goutte; $('#ui').style.display = flat ? 'block' : 'none';
  if (flat) { const [w, h, r] = boxAt(t); $('#ui').style.transform = eyeAt(t + open / 2).css(1); $('#clip').style.cssText = `left:${-w / 2}px;width:${w}px;height:${Math.max(h, 0)}px;border-radius:0 0 ${r}px ${r}px`; }
  drawLayers(t); for (const l of layers) if (t < l.at || t >= l.end) l.el.style.display = 'none';
  drawWords(t); $('#veil').style.display = 'none'; for (const e of ['#text', '#ui']) $(e).style.opacity = (1 - veil(t)) * (e === '#ui' && t >= CUT.nuit && t < CUT.goutte ? power(t)[0] : 1);
}
function ready(scale) { const c = $('#gl'); c.width = Math.round(W * scale); c.height = Math.round(H * scale); lens = new Optique(world.g, c.width, c.height); prog = lens.program(GOUTTE); return document.fonts.ready.then(() => { seek(11); seek(0); return { duration: DURATION, cues: CUES.sort((a, b) => a.t - b.t) }; }); }
