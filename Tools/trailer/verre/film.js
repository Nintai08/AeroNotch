// « Du verre et de la lumière » : le film lent. Une encoche, une goutte, trois moments, un nom.
// Le temps est celui de la montre, en secondes. Rien ne se presse, et presque tout reste dans l'ombre.
const DURATION = 67, W = 1920, H = 1080, CUES = [], cue = (t, name, p) => CUES.push({ t, name, p });
const slow = x => { x = clamp(x); return x * x * x * (x * (6 * x - 15) + 10); }, glide = (t, a, b) => slow((t - a) / (b - a));
/// Des valeurs clés reliées sans jamais s'arrêter net : [instant, valeur], pente continue (cubique monotone).
function curve(keys) {
  const n = keys.length, x = keys.map(k => k[0]), many = Array.isArray(keys[0][1]), Y = (many ? keys[0][1] : [0]).map((_, j) => keys.map(k => many ? k[1][j] : k[1]));
  const M = Y.map(y => { const d = y.slice(1).map((v, i) => (v - y[i]) / (x[i + 1] - x[i])); return y.map((_, i) => i === 0 || i === n - 1 ? 0 : d[i - 1] * d[i] <= 0 ? 0 : 2 / (1 / d[i - 1] + 1 / d[i])); });
  return t => { const i = clamp(x.findIndex(v => v > t) - 1, 0, n - 2), at = t >= x[n - 1] ? n - 2 : t <= x[0] ? 0 : i, h = x[at + 1] - x[at], u = clamp((t - x[at]) / h), v = Y.map((y, j) => (1 + 2 * u) * (1 - u) ** 2 * y[at] + u * (1 - u) ** 2 * h * M[j][at] + u * u * (3 - 2 * u) * y[at + 1] + u * u * (u - 1) * h * M[j][at + 1]); return many ? v : v[0]; };
}

// ───────────── La caméra ───────────── x, y visés, grossissement, lacet, tangage, roulis
const SHOTS = [
  [0, curve([[0, [-26, 40, 6.2, -.16, .05, -.012]], [9, [6, 48, 5.3, -.04, .03, 0]], [16.9, [0, 66, 4.5, .03, .02, .004]], [23, [22, 74, 3.95, .12, .02, .008]], [33, [-20, 76, 3.75, -.08, .03, -.006]], [43, [14, 78, 3.55, .07, .02, .005]], [51.5, [0, 70, 3.35, 0, .02, 0]]])],
  [51.4, curve([[51.4, [30, 800, .50, -.30, .20, -.01]], [58.6, [0, 760, .56, -.12, .16, 0]]])],
  [58.2, curve([[58.2, [-24, 498, 1.50, -.10, .02, -.004]], [67, [10, 490, 1.40, .05, .02, .003]]])]];
const viewAt = t => { const [x, y, s, yaw, pitch, roll] = SHOTS.findLast(s => t >= s[0])[1](t); return { x, y, s, yaw, pitch, roll }; };

// ───────────── La lumière ───────────── de la nuit au petit jour
const NIGHT = [[.005, .008, .018], [.040, .068, .150], [.42, .60, 1.02], [.22, .30, .68]], BLUE = [[.007, .014, .034], [.056, .125, .255], [.54, .80, 1.15], [.40, .34, .78]], DUSK = [[.012, .010, .030], [.090, .070, .190], [.62, .52, .92], [.74, .34, .44]], DAWN = [[.022, .020, .050], [.150, .120, .260], [.86, .66, .80], [1.05, .58, .36]];
const palette = curve([[0, NIGHT.flat()], [17, NIGHT.flat()], [24, BLUE.flat()], [43, BLUE.flat()], [51, DUSK.flat()], [60, DAWN.flat()], [67, DAWN.flat()]]);
const bright = curve([[0, 0], [7.5, 0], [13.5, .80], [17, .85], [19, 1], [43.6, 1], [46.5, .34], [50.2, .34], [51.4, .9], [67, 1.05]]);
const thread = curve([[0, 0], [1.4, 0], [3, 1], [8.5, .9], [13, .12], [16, 0], [67, 0]]);
const lamp = curve([[0, [-190, 60, 40]], [1.4, [-175, 60, 40]], [9, [120, 60, 40]], [13, [70, 20, 60]], [16.6, [-60, 30, 60]], [18.6, [-250, 120, 60]], [23.6, [230, 150, 60]], [29, [120, 160, 60]], [33.4, [-210, 140, 60]], [38, [-120, 170, 60]], [43.4, [215, 140, 60]], [50, [40, 150, 60]], [58.2, [-460, 560, 90]], [65, [470, 430, 90]], [67, [520, 430, 90]]]);
const shine = curve([[0, 0], [9, 0], [12, .9], [17, 1], [43.5, 1], [46, .7], [50, .7], [51, 1], [67, 1.25]]);
const wallZoom = curve([[0, 2.1], [51.3, 1.9], [51.4, .8], [58.1, .8], [58.2, .95], [67, .9]]);

// ───────────── Le verre ─────────────
const boxTrack = new Track([179, 32, 10]), drop = curve([[0, [0, 14, 0, 30]], [9.4, [0, 14, 2, 30]], [12.4, [0, 34, 15, 38]], [15.4, [0, 53, 22, 34]], [16.55, [0, 61, 24.5, 26]], [16.95, [0, 58, 25, 26]], [17.5, [0, 48, 14, 40]], [17.9, [0, 34, 0, 40]], [67, [0, 14, 0, 30]]]);
const inkOn = new Track(.0), wobble = [], rings = [];
const openTo = (t, box, hit) => { boxTrack.to(t, box, 1.15, .30); wobble.push([t, hit]); rings.push([t, hit]); cue(t, 'open', hit); };
const gather = t => { boxTrack.to(t, [214, 46, 20], .95, .06); wobble.push([t + .1, .35]); cue(t, 'gather'); };
cue(1.4, 'thread'); cue(9.4, 'swell');
openTo(17, [372, 104, 30], 1);
inkOn.to(23.6, .9, 1.2, 0);
gather(33.0); openTo(34.0, [392, 116, 32], .5);
gather(43.0); openTo(44.0, [340, 112, 34], .42);
boxTrack.to(50.1, [179, 32, 10], 1.3, 0); inkOn.to(50.0, 0, 1, 0); cue(50.1, 'close');
const tint = new Track([.10, .13, .20]).to(23.6, [.85, .36, .46], 1.6, 0).to(33.2, [.20, .62, .46], 1.2, 0).to(43.2, [.46, .40, .86], 1.2, 0);
const liquidAt = t => wobble.reduce((s, [a, g]) => t < a ? s : s + 3.4 * g * ease(t, a, a + .12) * Math.exp(-(t - a) * 1.15), 0) + .22;
const ringAt = t => { const r = rings.findLast(([a]) => t >= a); if (!r) return [0, 20, 0, 0]; const x = t - r[0]; return [0, 30, 20 + 250 * x, 46 * r[1] * Math.exp(-x * .75) * ease(x, 0, .12)]; };

// ───────────── Les trois moments ─────────────
const soft = (t, a, b, d = .9) => glide(t, a, a + d) * (1 - glide(t, b - .5, b));
layer(23.4, 33.2, 'announce', `<div class="abs" id="cov" style="left:20px;top:42px;width:48px;height:48px;border-radius:11.500px;overflow:hidden;box-shadow:0 4px 12px rgba(0,0,0,.4)">${coverSvg(0)}<div class="abs" style="inset:0;border-radius:inherit;box-shadow:inset 0 0 0 .6px rgba(255,255,255,.2)"></div></div><div class="abs n" style="left:83px;top:47px">${names(COVERS[0].title, COVERS[0].artist)}</div><div class="abs w" style="right:22px;top:56px">${waveHtml(25, 20, rgb(brightOf(COVERS[0].rgb)))}</div>`,
  (_, l, t) => { const a = soft(t, 23.7, 33.2, 1.3), b = soft(t, 24.4, 33.1, 1.3), c = soft(t, 25.1, 33.0, 1.3); const c0 = l.q('#cov'); c0.style.opacity = a; c0.style.transform = `translateY(${(1 - a) * -10}px) scale(${.86 + .14 * a})`; l.q('.n').style.opacity = b; l.q('.n').style.filter = b < .995 ? `blur(${(1 - b) * 5}px)` : 'none'; l.q('.w').style.opacity = c; drawWave(l.q('.wave'), t * .42, c); }, { enter: 'none' });
const bubble = `<svg viewBox="0 0 60 60" width="40" height="40" style="display:block"><defs><linearGradient id="gm" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#7cf07a"/><stop offset="1" stop-color="#23b53c"/></linearGradient></defs><rect width="60" height="60" rx="14.500" fill="url(#gm)"/><path d="M30 12c-11.600 0-21 7.300-21 16.300 0 5.300 3.200 9.900 8.200 12.900-.3 2.200-1.500 4.200-3.400 5.800 3.800-.2 7-1.500 9.300-3.500 2.200.6 4.500.9 6.900.9 11.600 0 21-7.200 21-16.100S41.600 12 30 12Z" fill="#fff"/></svg>`;
layer(34.1, 43.2, 'message', `<div class="abs m" style="left:23px;top:49px">${bubble}</div><div class="abs n" style="left:79px;right:22px;top:48px;text-shadow:0 1px 3px rgba(0,0,0,.3)"><div class="row t" style="justify-content:space-between"><span style="font-size:15px;font-weight:600">Camille</span><span style="font-size:11px;font-weight:500;color:rgba(255,255,255,.6)">Messages</span></div><div class="t" style="font-size:13px;font-weight:500;color:rgba(255,255,255,.84);margin-top:3px">Tu regardes la lune, toi aussi ?</div></div>`,
  (_, l, t) => { const a = soft(t, 34.4, 43.2, 1.1), b = soft(t, 35.1, 43.1, 1.2); l.q('.m').style.opacity = a; l.q('.m').style.transform = `scale(${.8 + .2 * a})`; l.q('.n').style.opacity = b; l.q('.n').style.filter = b < .995 ? `blur(${(1 - b) * 5}px)` : 'none'; }, { enter: 'none' });
layer(44.1, 50.3, [340, 112], `<div class="abs m" style="left:26px;top:43px">${ring(50, 4, rgb(TONE.focus), icon('moon', 21, rgb(TONE.focus)))}</div><div class="abs n" style="left:94px;top:42px"><div class="num c" style="font-size:31px;font-weight:400;line-height:1.1"></div><div class="t" style="font-size:12px;font-weight:500;color:rgba(255,255,255,.66);margin-top:1px">Rien ne vous dérange</div></div>`,
  (_, l, t) => { const a = soft(t, 44.4, 50.3, 1.2), b = soft(t, 45.0, 50.2, 1.3); l.q('.m').style.opacity = a; setRing(l.q('.ring'), .96 * glide(t, 44.5, 47.5)); l.q('.n').style.opacity = b; l.q('.n').style.filter = b < .995 ? `blur(${(1 - b) * 5}px)` : 'none'; l.q('.c').textContent = clock(1500 - Math.max(0, Math.floor(t - 45))); }, { enter: 'none' });
cue(23.9, 'music'); cue(34.4, 'ding'); cue(45.2, 'silence'); cue(51.5, 'wide'); cue(59.4, 'sign');

// ───────────── Les mots ───────────── Très peu, jamais pressés.
const words = [];
function say(from, to, text, { y = 872, size = 58, color = 'rgba(255,255,255,.94)', weight = 500, spacing = -.022 } = {}) { const el = document.createElement('div'); el.className = 'cap'; el.style.cssText = `top:${y - size / 2}px;font-size:${size}px;font-weight:${weight};color:${color}`; el.textContent = text; $('#text').append(el); words.push({ from, to, el, spacing }); }
say(3.4, 7.8, 'Vous ne la regardiez plus.'); say(11.4, 15.6, 'Regardez.'); say(18.9, 22.9, 'Du verre. De la lumière.');
say(26.0, 32.0, 'La musique.'); say(36.4, 42.2, 'Un message.'); say(46.2, 50.0, 'Le silence.');
say(62.2, 66.2, 'Votre encoche prend vie.', { y: 792, size: 46, color: 'rgba(255,255,255,.90)' });
say(62.8, 66.2, 'Projet indépendant, sans lien avec Apple. Images recréées d’après l’app.', { y: 1030, size: 17, weight: 400, color: 'rgba(255,255,255,.42)', spacing: 0 });
function drawWords(t) { for (const w of words) { const on = t > w.from && t < w.to; w.el.style.display = on ? 'block' : 'none'; if (!on) continue; const a = glide(t, w.from, w.from + 1.5), z = glide(t, w.to - 1.1, w.to); w.el.style.opacity = a * (1 - z); const b = (1 - a) * 9 + z * 7; w.el.style.filter = b > .05 ? `blur(${b.toFixed(2)}px)` : 'none'; w.el.style.letterSpacing = (w.spacing + (1 - a) * .035 + .006 * clamp((t - w.from) / (w.to - w.from))).toFixed(4) + 'em'; } }

const veil = curve([[0, 1], [.6, 1], [1.6, 0], [50.5, 0], [51.38, 1], [51.5, 1], [53.2, 0], [57.3, 0], [58.18, 1], [58.35, 1], [59.9, 0], [65.3, 0], [66.7, 1], [67, 1]]);
const OPT = { ...LOGO, weight: 25 }, world = new Verre($('#gl'), OPT);
const motion = (T, open) => [0, open];   // Tout est assez lent pour se passer de flou.
function seek(t) {
  const v = viewAt(t), c = camera(v, W, H), gl = $('#gl'), px = gl.width / W, [w, h, r] = boxTrack.at(t), p = palette(t), wide = v.s < 1.2, last = t >= 58.2;
  world.draw({ R: [gl.width, gl.height], C: c.C, X: c.X, Y: c.Y, Z: c.Z, F: c.F * px, T: t, tilt: c.tilt, 'P[0]': [0, 1, 2, 3, 1, 0, 1].map(i => p.slice(i * 3, i * 3 + 3)), fade: 1 - veil(t), bright: Math.max(0, bright(t)), dusk: last ? .25 : wide ? 0 : .72, wz: wallZoom(t), aura: wide ? .5 : 0, sweep: thread(t),
    box: [w, h, r, 0], glassOn: t > 9.3 && t < 51.4 ? 1 : 0, tint: tint.at(t), halo: [0, 0, 0, 0], finger: [0, 0, 0, 0], keys: wide ? .35 : 0, deckOn: wide ? 1 : 0,
    ring: ringAt(t), drop: drop(t), lamp: lamp(t), liquid: liquidAt(t), inkOn: clamp(inkOn.at(t)), bevel: mix(24, 19, glide(t, 17, 18.4)), shine: shine(t), signOn: last ? glide(t, 58.9, 63.2) : 0, sign: [0, 480, .66, OPT.weight], signSize: world.sign.size });
  $('#ui').style.display = wide || last ? 'none' : 'block'; $('#ui').style.transform = c.css(1); $('#clip').style.cssText = `left:${-w / 2}px;width:${w}px;height:${Math.max(h, 0)}px;border-radius:0 0 ${r}px ${r}px`;
  drawLayers(t); drawWords(t); $('#veil').style.display = 'none'; for (const e of ['#text', '#ui']) $(e).style.opacity = 1 - veil(t);
}
function ready(scale) { const c = $('#gl'); c.width = Math.round(W * scale); c.height = Math.round(H * scale); return document.fonts.ready.then(() => { seek(26); seek(0); return { duration: DURATION, cues: CUES.sort((a, b) => a.t - b.t) }; }); }
