// « La goutte ». Une goutte se forme sous l'encoche, tombe, frappe l'écran ; l'encoche s'ouvre. Trois moments, un nom.
// Du cinéma : cinémascope (2,39:1), 24 images par seconde, obturateur à 180°, des plans et des coupes.
const DURATION = 38, FPS = 24, SHUTTER = .5 / FPS, W = 1920, H = 804, CUES = [], cue = (t, name, p) => CUES.push({ t, name, p });
const slow = x => { x = clamp(x); return x * x * x * (x * (6 * x - 15) + 10); }, glide = (t, a, b) => slow((t - a) / (b - a));
/// Des valeurs clés reliées sans jamais s'arrêter net : [instant, valeur], pente continue (cubique monotone).
function curve(keys) {
  const n = keys.length, x = keys.map(k => k[0]), many = Array.isArray(keys[0][1]), Y = (many ? keys[0][1] : [0]).map((_, j) => keys.map(k => many ? k[1][j] : k[1]));
  const M = Y.map(y => { const d = y.slice(1).map((v, i) => (v - y[i]) / (x[i + 1] - x[i])); return y.map((_, i) => i === 0 || i === n - 1 ? 0 : d[i - 1] * d[i] <= 0 ? 0 : 2 / (1 / d[i - 1] + 1 / d[i])); });
  return t => { const i = clamp(x.findIndex(v => v > t) - 1, 0, n - 2), at = t >= x[n - 1] ? n - 2 : t <= x[0] ? 0 : i, h = x[at + 1] - x[at], u = clamp((t - x[at]) / h), v = Y.map((y, j) => (1 + 2 * u) * (1 - u) ** 2 * y[at] + u * (1 - u) ** 2 * h * M[j][at] + u * u * (3 - 2 * u) * y[at + 1] + u * u * (u - 1) * h * M[j][at + 1]); return many ? v : v[0]; };
}
/// La secousse d'un impact, pour une caméra portée par une grue lourde.
const shake = (t, at, k) => { const x = t - at; return x < 0 ? [0, 0, 0] : [Math.sin(x * 61) + .6 * Math.sin(x * 97 + 1), Math.sin(x * 73 + 2) + .6 * Math.sin(x * 109), Math.sin(x * 47 + 1)].map(v => v * k * Math.exp(-x * 6.5) * Math.min(1, x * 60)); };

// ───────────── Le montage ───────────── Chaque plan commence sur un son.
const CUT = { rim: 0, swell: 4.0, neck: 6.4, fall: 8.5, splash: 9.7, music: 12.3, message: 16.1, focus: 19.9, back: 23.7, wide: 25.9, sign: 29.3 }, SNAP = 7.75;
cue(.5, 'air'); cue(1.0, 'rim'); cue(CUT.swell, 'swell'); cue(CUT.neck, 'neck'); cue(SNAP, 'snap'); cue(CUT.fall, 'fall'); cue(CUT.splash, 'splash'); cue(CUT.music, 'open', 1); cue(CUT.message, 'open', .6); cue(CUT.focus, 'open', .5); cue(CUT.focus + 1.1, 'silence'); cue(CUT.back, 'back'); cue(CUT.back + 1.2, 'rise'); cue(CUT.wide, 'wide'); cue(CUT.sign, 'sign'); cue(DURATION, 'end');

// ───────────── La goutte ───────────── Six plans en trois dimensions. Chacun rend : ce qu'on voit, d'où, et le réglage de l'objectif.
const GONE = [0, 0, 1, 1], NONE = [0, 0, 1, 0];
const PLANS = [
  [CUT.rim, x => { const u = x / 4; return [{ mode: 0, hang: [mix(3.02, 2.52, slow(u * .9 + .1)), mix(.34, .60, u), 1.5, 1], turn: mix(-1.15, .10, u), glow: .62 * glide(x, .5, 3.4), focus: 8.9, lens: 2.2 }, [[mix(-2.9, -2.3, u), mix(1.05, 1.25, u), 8.6], [-1.75, 2.35, 0], 1.72, -.012], { blur: 15, streak: .75 }, 5]; }],
  [CUT.swell, x => { const u = x / 2.4; return [{ mode: 0, hang: [mix(2.30, 1.58, slow(u * .8 + .2)), mix(.78, .93, u), mix(2.1, 1.62, u), 1.06], turn: mix(-.75, .45, u), glow: mix(.65, .95, u), focus: mix(6.9, 6.3, u), lens: 2.4 }, [[mix(2.0, 1.3, u), mix(.35, .75, u), mix(6.7, 6.1, u)], [mix(.10, .02, u), mix(1.95, 1.62, u), 0], 1.55, .02], { blur: 20, streak: .7 }, 5]; }],
  // Le col s'étire, puis lâche : il tient tant que le rayon de fusion dépasse deux fois l'écart entre les deux masses.
  [CUT.neck, x => { const at = SNAP - CUT.neck, y = x < at ? 1.30 - .50 * slow(x / at * .62) - .12 * (x / at) ** 4 : .72 - .9 * (x - at) - 5.2 * (x - at) ** 2, free = Math.max(0, x - at), gap = 2.78 - y - .92 * 1.1; return [{ mode: 0, hang: [y, .92, x < at ? 2 * gap * (1.012 + .75 * (1 - x / at) ** 1.6) : Math.max(.12, 2 * gap * (1 - 14 * free)), 1.10 - .10 * clamp(free * 4) + .05 * Math.sin(free * 26) * Math.exp(-free * 4)], turn: mix(.25, -.15, x / 2.1), glow: 1, focus: 6.1, lens: 2.2 }, [[mix(-1.7, -1.55, x / 2.1), mix(1.0, .85, x / 2.1), 5.85], [-1.22, mix(1.36, 1.10, x / 2.1), 0], 1.22, 0], { blur: 20, streak: .65 }, x > at - .05 ? 9 : 5]; }],
  // La chute, au ralenti, sans un bruit.
  [CUT.fall, x => { const u = x / 1.2, y = 4.55 - 3.02 * u - .62 * u * u; return [{ mode: 1, ball: [y, .84, 1 + .055 * Math.sin(x * 9 + .6) * (1 - .4 * u), 1], turn: mix(-.30, .10, u), glow: mix(.8, 1, u), focus: 7.9, lens: 2.2 }, [[-1.3, mix(1.25, 1.0, u), 7.8], [mix(-.05, 0, u), mix(1.75, .95, u), 0], 1.55, .008], { blur: 20, streak: .6 }, 8]; }],
  // Le choc : tout va très vite, puis presque plus.
  [CUT.splash, x => { const s = .40 * (1 - Math.exp(-x / .075)) + .46 * x, k = shake(x, 0, .075), u = x / 2.6; return [{ mode: 2, s: Math.max(.004, s), ball: x < .09 ? [.55 - 16 * x, .84, .96, 1] : NONE, turn: mix(.05, -.30, u), glow: 1.05, focus: mix(8.4, 6.9, u), lens: 2.6 }, [[mix(-1.5, -.9, u) + k[0], mix(2.6, 3.3, u) + k[1], mix(9.0, 7.9, slow(u * .8 + .1))], [k[0] * .6, .80 + k[1] * .6, 0], mix(1.86, 1.62, u), k[2] * .12], { blur: 20, streak: .75 }, x < .35 ? 10 : 6]; }],
  // Le film se rembobine : la couronne se referme, la goutte remonte.
  [CUT.back, x => { const a = 1.2, k = clamp(x / a); if (x < a) return [{ mode: 2, s: Math.max(.004, 1.45 * (1 - k ** 2.1)), ball: k > .985 ? [.2, .8, .96, 1] : NONE, turn: mix(-.4, .2, k), glow: mix(.6, 1, k), focus: 8.1, lens: 2.1 }, [[1.5, mix(2.9, 1.9, k), mix(8.4, 7.4, k)], [0, .8, 0], mix(1.55, 1.75, k), .01], { blur: 20, streak: .6 }, 8]; const u = (x - a) / 1.0; return [{ mode: 1, ball: [.75 + 1.7 * u + 7.5 * u ** 3, .84, 1.02 + .12 * u, 1], turn: mix(.2, .6, u), glow: 1 - .55 * u, focus: 7.6, lens: 2.2 }, [[1.5, 1.9, 7.4], [0, mix(.8, 2.2, slow(u)), 0], mix(1.75, 1.5, u), .01], { blur: 20, streak: .6 }, 9]; }]];
const planAt = t => { const p = PLANS.findLast(p => t >= p[0]); return (t >= CUT.music && t < CUT.back) || t >= CUT.wide ? null : p[1](t - p[0]); };

// ───────────── L'écran ───────────── x, y visés, grossissement, lacet, tangage, roulis
const SHOTS = [
  [CUT.music, curve([[12.3, [4, 60, 5.4, -.03, .05, -.010]], [12.75, [0, 72, 4.25, -.03, .03, 0]], [16.1, [6, 74, 4.05, .10, .02, .006]]])],
  [CUT.message, curve([[16.1, [-34, 66, 5.0, .46, .09, .022]], [16.55, [-14, 74, 4.15, .42, .07, .016]], [19.9, [2, 76, 4.05, .27, .04, .008]]])],
  [CUT.focus, curve([[19.9, [30, 66, 4.8, -.44, .07, -.020]], [20.35, [10, 74, 4.15, -.38, .06, -.014]], [23.7, [0, 76, 3.95, -.20, .03, -.006]]])],
  [CUT.wide, curve([[25.9, [470, 600, .50, -.46, .20, -.014]], [29.4, [400, 560, .59, -.20, .12, 0]]])],
  [CUT.sign, curve([[29.3, [0, 492, 1.72, .0, .02, 0]], [30.0, [-14, 494, 1.42, -.09, .02, -.003]], [38, [6, 492, 1.365, .045, .02, .003]]])]];
const HITS = [[CUT.music, 1], [CUT.message, .55], [CUT.focus, .45], [CUT.wide, .25], [CUT.sign, .8]];
const viewAt = t => { const [x, y, s, yaw, pitch, roll] = SHOTS.findLast(s => t >= s[0])[1](t), k = HITS.map(([a, g]) => shake(t, a, 5.5 * g / s)).reduce((a, b) => add(a, b)); return { x: x + k[0], y: y + k[1], s, yaw, pitch, roll: roll + k[2] * .002 }; };

// ───────────── La lumière ───────────── Les bleus de la goutte, puis le petit jour.
const DEEP = [[.006, .011, .026], [.075, .150, .370], [.46, .72, 1.20], [.80, .42, 1.00]], DUSK = [[.012, .010, .030], [.100, .080, .230], [.60, .52, 1.0], [.80, .36, .62]], DAWN = [[.022, .020, .050], [.150, .120, .280], [.86, .66, .86], [1.10, .56, .40]];
const palette = curve([[0, DEEP.flat()], [19.8, DEEP.flat()], [19.95, DUSK.flat()], [25.8, DUSK.flat()], [25.95, DAWN.flat()], [38, DAWN.flat()]]);
const bright = curve([[12.3, 1.9], [12.9, 1.10], [16.0, 1], [16.1, 1.6], [16.7, 1.05], [19.8, 1], [19.9, 1.3], [20.5, .9], [21.6, .30], [23.7, .26], [25.8, .3], [25.9, 1.9], [26.9, 1.45], [29.2, 1.35], [29.3, 2.6], [30.2, 1.30], [38, 1.15]]);
const lamp = curve([[12.3, [-250, 40, 60]], [13.4, [-60, 150, 60]], [16.0, [240, 130, 60]], [16.1, [240, 60, 60]], [17.4, [120, 160, 60]], [19.8, [-220, 140, 60]], [19.9, [-230, 60, 60]], [21.2, [-60, 165, 60]], [23.7, [190, 130, 60]], [25.9, [-460, 560, 90]], [29.3, [-560, 470, 90]], [31.6, [60, 440, 90]], [38, [560, 430, 90]]]);
const shine = curve([[12.3, 2.2], [13.2, 1.1], [16, 1], [16.1, 1.9], [17, 1], [19.8, 1], [19.9, 1.6], [21.4, .75], [23.7, .8], [25.9, 1], [29.3, 3.2], [30.6, 2.0], [38, 1.9]]);
const wallZoom = curve([[0, 1.7], [25.8, 1.7], [25.9, .8], [29.2, .8], [29.3, .95], [38, .9]]);

// ───────────── Le verre ─────────────
const boxTrack = new Track([179, 32, 10]), inkOn = new Track(.0), wobble = [], rings = [];
const openTo = (t, box, hit) => { boxTrack.to(t, box, .62, .34); wobble.push([t, hit]); rings.push([t, hit]); };
openTo(CUT.music + .02, [372, 104, 30], 1); inkOn.to(CUT.music + .2, .9, .6, 0);
boxTrack.to(CUT.message - .10, [214, 46, 20], .10, 0); openTo(CUT.message, [392, 116, 32], .6);
boxTrack.to(CUT.focus - .10, [214, 46, 20], .10, 0); openTo(CUT.focus, [340, 112, 34], .5);
boxTrack.to(CUT.back, [179, 32, 10], .2, 0); inkOn.to(CUT.back, 0, .2, 0);
openTo(CUT.wide + .25, [372, 104, 30], .8); inkOn.to(CUT.wide + .3, .9, .5, 0);
const tint = new Track([.85, .36, .46]).to(CUT.message - .05, [.20, .62, .46], .1, 0).to(CUT.focus - .05, [.46, .40, .86], .1, 0).to(CUT.back, [.85, .36, .46], .1, 0);
const liquidAt = t => wobble.reduce((s, [a, g]) => t < a ? s : s + 4.6 * g * ease(t, a, a + .06) * Math.exp(-(t - a) * 1.9), 0) + .22;
const ringAt = t => { const r = rings.findLast(([a]) => t >= a); if (!r) return [0, 20, 0, 0]; const x = t - r[0]; return [0, 30, 20 + 430 * x, 70 * r[1] * Math.exp(-x * 1.1) * ease(x, 0, .05)]; };

// ───────────── Les trois moments ─────────────
const soft = (t, a, b, d = .55) => glide(t, a, a + d);
const music = (from, to) => layer(from + .1, to - .3, 'announce', `<div class="abs" id="cov" style="left:20px;top:42px;width:48px;height:48px;border-radius:11.500px;overflow:hidden;box-shadow:0 4px 12px rgba(0,0,0,.4)">${coverSvg(0)}<div class="abs" style="inset:0;border-radius:inherit;box-shadow:inset 0 0 0 .6px rgba(255,255,255,.2)"></div></div><div class="abs n" style="left:83px;top:47px">${names(COVERS[0].title, COVERS[0].artist)}</div><div class="abs w" style="right:22px;top:56px">${waveHtml(25, 20, rgb(brightOf(COVERS[0].rgb)))}</div>`,
  (_, l, t) => { const a = soft(t, from + .22, 0), b = soft(t, from + .42, 0), c = soft(t, from + .62, 0); const c0 = l.q('#cov'); c0.style.opacity = a; c0.style.transform = `translateY(${(1 - a) * -10}px) scale(${.86 + .14 * a})`; l.q('.n').style.opacity = b; l.q('.n').style.filter = b < .995 ? `blur(${(1 - b) * 5}px)` : 'none'; l.q('.w').style.opacity = c; drawWave(l.q('.wave'), t * .62, c); }, { enter: 'none' });
music(CUT.music, CUT.message); { const again = music(CUT.wide + .3, CUT.sign + .3).el; again.innerHTML = again.innerHTML.replace(/(id="|url\((?:&quot;|")?#)(?!cov")/g, '$1b'); }
const bubble = `<svg viewBox="0 0 60 60" width="40" height="40" style="display:block"><defs><linearGradient id="gm" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#7cf07a"/><stop offset="1" stop-color="#23b53c"/></linearGradient></defs><rect width="60" height="60" rx="14.500" fill="url(#gm)"/><path d="M30 12c-11.600 0-21 7.300-21 16.300 0 5.300 3.200 9.900 8.200 12.900-.3 2.200-1.500 4.200-3.400 5.800 3.800-.2 7-1.500 9.300-3.500 2.200.6 4.500.9 6.900.9 11.600 0 21-7.200 21-16.100S41.600 12 30 12Z" fill="#fff"/></svg>`;
layer(CUT.message + .1, CUT.focus - .3, 'message', `<div class="abs m" style="left:23px;top:49px">${bubble}</div><div class="abs n" style="left:79px;right:22px;top:48px;text-shadow:0 1px 3px rgba(0,0,0,.3)"><div class="row t" style="justify-content:space-between"><span style="font-size:15px;font-weight:600">Camille</span><span style="font-size:11px;font-weight:500;color:rgba(255,255,255,.6)">Messages</span></div><div class="t" style="font-size:13px;font-weight:500;color:rgba(255,255,255,.84);margin-top:3px">Tu regardes la lune, toi aussi ?</div></div>`,
  (_, l, t) => { const a = soft(t, CUT.message + .2, 0), b = soft(t, CUT.message + .42, 0); l.q('.m').style.opacity = a; l.q('.m').style.transform = `scale(${.8 + .2 * a})`; l.q('.n').style.opacity = b; l.q('.n').style.filter = b < .995 ? `blur(${(1 - b) * 5}px)` : 'none'; }, { enter: 'none' });
layer(CUT.focus + .1, CUT.back - .3, [340, 112], `<div class="abs m" style="left:26px;top:43px">${ring(50, 4, rgb(TONE.focus), icon('moon', 21, rgb(TONE.focus)))}</div><div class="abs n" style="left:94px;top:42px"><div class="num c" style="font-size:31px;font-weight:400;line-height:1.1"></div><div class="t" style="font-size:12px;font-weight:500;color:rgba(255,255,255,.66);margin-top:1px">Rien ne vous dérange</div></div>`,
  (_, l, t) => { const a = soft(t, CUT.focus + .2, 0), b = soft(t, CUT.focus + .42, 0); l.q('.m').style.opacity = a; setRing(l.q('.ring'), .96 * glide(t, CUT.focus + .3, CUT.focus + 1.7)); l.q('.n').style.opacity = b; l.q('.n').style.filter = b < .995 ? `blur(${(1 - b) * 5}px)` : 'none'; l.q('.c').textContent = clock(1500 - Math.max(0, Math.floor(t - CUT.focus - .6))); }, { enter: 'none' });
// ───────────── Les mots ─────────────
const words = [];
function say(from, to, text, { x = null, y = 672, size = 50, color = 'rgba(255,255,255,.95)', weight = 500, spacing = -.022, quick = .55 } = {}) { const el = document.createElement('div'); el.className = 'cap'; el.style.cssText = `top:${y - size / 2}px;font-size:${size}px;font-weight:${weight};color:${color};${x === null ? '' : `left:${x}px;width:auto;text-align:left;white-space:pre;line-height:1.16;`}`; el.textContent = text; $('#text').append(el); words.push({ from, to, el, spacing, quick }); }
say(1.35, 3.95, 'Vous ne la\nregardiez plus.', { x: 214, y: 392, size: 58 }); say(6.55, 8.0, 'Regardez.', { x: 214, y: 392, size: 58 });
say(12.75, 16.05, 'La musique.'); say(16.55, 19.85, 'Un message.'); say(20.6, 23.65, 'Le silence.');
say(26.5, 29.15, 'Du verre.\nDe la lumière.', { x: 1300, y: 392, size: 58 });
say(31.6, 37.4, 'Votre encoche prend vie.', { y: 610, size: 42, color: 'rgba(255,255,255,.92)', quick: .9 });
say(32.4, 37.4, 'Projet indépendant, sans lien avec Apple. Images recréées d’après l’app.', { y: 752, size: 16, weight: 400, color: 'rgba(255,255,255,.45)', spacing: 0, quick: .9 });
function drawWords(t) { for (const w of words) { const on = t > w.from && t < w.to; w.el.style.display = on ? 'block' : 'none'; if (!on) continue; const a = glide(t, w.from, w.from + w.quick), z = glide(t, w.to - .28, w.to); w.el.style.opacity = a * (1 - z); const b = (1 - a) * 10 + z * 5; w.el.style.filter = b > .05 ? `blur(${b.toFixed(2)}px)` : 'none'; w.el.style.letterSpacing = (w.spacing + (1 - a) * .04 + .010 * clamp((t - w.from) / (w.to - w.from))).toFixed(4) + 'em'; } }

// ───────────── L'image ─────────────
const veil = curve([[0, 1], [.45, 1], [1.5, 0], [25.35, 0], [25.62, 1], [25.88, 1], [25.93, 0], [36.4, 0], [37.6, 1], [38, 1]]);
const OPT = { ...LOGO, weight: 25 }, world = new Verre($('#gl'), OPT); let lens, prog;
const motion = (T, open) => [0, open];   // Le flou de mouvement est dans l'image elle-même : plusieurs prises par obturateur.
function screenAt(t, target, jit) {
  const v = viewAt(t), c = camera(v, W, H), [w, h, r] = boxTrack.at(t), p = palette(t), wide = v.s < 1, last = t >= CUT.sign, focus = H * 1.9 / v.s;
  world.into(target, { R: [target.w, target.h], jit, C: c.C, X: c.X, Y: c.Y, Z: c.Z, F: c.F * target.w / W, T: t * 1.7 + 8, tilt: c.tilt, 'P[0]': [0, 1, 2, 3, 1, 0, 1].map(i => p.slice(i * 3, i * 3 + 3)), bright: Math.max(0, bright(t)), dusk: last ? .25 : wide ? 0 : .55, wz: wallZoom(t), aura: wide ? 1.5 : 0, sweep: 0,
    box: [w, h, r, 0], glassOn: last ? 0 : 1, tint: tint.at(t), halo: [0, 0, 0, 0], finger: [0, 0, 0, 0], keys: wide ? .9 : 0, deckOn: wide ? 1 : 0, focus, lens: wide ? 2.6 : 1.9,
    ring: last ? [0, 480, 330 + 900 * (t - CUT.sign), 46 * Math.exp(-(t - CUT.sign) * 1.3)] : ringAt(t), drop: [0, 14, 0, 30], lamp: lamp(t), liquid: liquidAt(t), inkOn: clamp(inkOn.at(t)), bevel: 19, shine: shine(t), signOn: last ? .25 + .75 * ease(t, CUT.sign - .1, CUT.sign + .9) : 0, sign: [0, 480, .66, OPT.weight], signSize: world.sign.size });
}
function seek(t) {
  const plan = planAt(t), cut = Object.values(CUT).findLast(c => t >= c - 1e-6), next = Object.values(CUT).find(c => c > t + 1e-6) ?? DURATION, open = Math.min(SHUTTER, next - t - 1e-3), frame = Math.round(t * FPS); let dev = { blur: 11, streak: .55, bloom: 1 };
  if (plan) { dev = { soft: 1.25, ...plan[2] }; const n = plan[3], from = PLANS.findLast(p => t >= p[0] - 1e-6); lens.expose(n, lens.small, (i, to, jit) => { const at = t + open * i / Math.max(1, n - 1), [u, cam] = from[1](at - from[0]); lens.run(prog, to, { hang: GONE, ball: NONE, s: -1, ...u, R: [to.w, to.h], ...eye(...cam, to.h), jit, ior: n > 1 ? .034 * ((i * .618 + .5) % 1 - .5) : 0, T: 5 + at * .8 }); }); }
  else { const hot = t - cut < .9, n = hot ? 8 : 3; lens.expose(n, lens.sharp, (i, to, jit) => screenAt(t + open * i / Math.max(1, n - 1), to, jit)); if (t >= CUT.wide && t < CUT.sign) dev = { blur: 13, streak: .7, bloom: 1.5 }; if (t >= CUT.sign) dev = { blur: 6, streak: .5, bloom: 1 }; }
  lens.develop(lens.scene, { fade: 1 - veil(t), frame, ...dev });
  const flat = !plan && t < CUT.sign, v = flat && viewAt(t + open / 2); $('#ui').style.display = flat ? 'block' : 'none';
  if (flat) { const [w, h, r] = boxTrack.at(t); $('#ui').style.transform = camera(v, W, H).css(1); $('#clip').style.cssText = `left:${-w / 2}px;width:${w}px;height:${Math.max(h, 0)}px;border-radius:0 0 ${r}px ${r}px`; }
  drawLayers(t); drawWords(t); $('#veil').style.display = 'none'; for (const e of ['#text', '#ui']) $(e).style.opacity = 1 - veil(t);
}
function ready(scale) { const c = $('#gl'); c.width = Math.round(W * scale); c.height = Math.round(H * scale); lens = new Optique(world.g, c.width, c.height); prog = lens.program(GOUTTE); return document.fonts.ready.then(() => { seek(14); seek(0); return { duration: DURATION, cues: CUES.sort((a, b) => a.t - b.t) }; }); }
