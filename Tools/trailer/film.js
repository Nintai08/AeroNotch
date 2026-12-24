// Le film : 152 temps à 136 battements par minute, soit 67 secondes. Tout tombe sur la musique.
// Les scènes sont écrites sur leur propre horloge ; MONTAGE dit à quel temps de la musique chaque instant est joué.
// Entre deux repères, la vitesse varie en douceur : la scène accélère ou se pose sans à-coup.
const W = 1920, H = 1080, BEAT = 60 / 136, DURATION = 152 * BEAT;
const MONTAGE = [[0, 0], [1, 1], [5, 3.4], [9, 5.9], [12, 8], [20, 12], [22, 13.5], [24, 15], [26, 16.3], [27, 17.1], [30, 18.5], [32, 20], [35, 22], [37, 24], [40, 26], [42, 27.25], [44, 28.6], [45, 29.3], [47, 30.35], [48, 31], [49.5, 31.95], [54, 34], [55, 34.25], [55.5, 34.5], [56, 34.75],
  [60, 37], [61, 37.8], [62, 38.4], [63, 39], [64, 40], [65, 40.85], [67, 41.75], [68, 42.6], [70, 43.85], [72, 44.95], [74, 46], [76, 48], [80, 50], [82, 52], [84, 54], [86, 56], [88, 58], [91, 59.5], [93, 61], [95, 62.5], [98, 64.5], [101, 66.5], [104, 68], [108, 71.5], [112, 74],
  [113, 74.5], [115, 76.25], [117, 78], [120, 80], [121, 80.5], [124.25, 83.75], [125, 84.5], [130.5, 86.75], [132, 87.4], [133, 88], [136, 89.75], [140, 92], [152, 98]];
const slopes = (() => { const d = MONTAGE.slice(1).map((p, i) => (p[1] - MONTAGE[i][1]) / (p[0] - MONTAGE[i][0])), h = MONTAGE.slice(1).map((p, i) => p[0] - MONTAGE[i][0]); return MONTAGE.map((_, i) => { if (!i) return d[0]; if (i === d.length) return d[i - 1]; const a = 2 * h[i] + h[i - 1], b = h[i] + 2 * h[i - 1]; return (a + b) / (a / d[i - 1] + b / d[i]); }); })();
/// L'instant de la scène montré à la seconde T du film.
function scene(T) {
  const b = clamp(T / BEAT, 0, 152), i = Math.max(0, Math.min(MONTAGE.length - 2, MONTAGE.findLastIndex(p => p[0] <= b))), [x0, y0] = MONTAGE[i], [x1, y1] = MONTAGE[i + 1], h = x1 - x0, k = (b - x0) / h, k2 = k * k, k3 = k2 * k;
  return (2 * k3 - 3 * k2 + 1) * y0 + (k3 - 2 * k2 + k) * h * slopes[i] + (3 * k2 - 2 * k3) * y1 + (k3 - k2) * h * slopes[i + 1];
}
/// L'inverse : à quelle seconde du film un instant de la scène est joué.
function played(t) { let a = 0, b = DURATION; for (let i = 0; i < 40; i++) { const m = (a + b) / 2; if (scene(m) < t) a = m; else b = m; } return (a + b) / 2; }
/// Les bruitages, dans l'ordre du film. La bande-son (musique.js) les relit.
const CUES = [];
const cue = (t, name, more = {}) => CUES.push({ t: +t.toFixed(3), name, ...more });

// ───────────── La caméra ─────────────
const MACRO = { x: 0, y: 140, s: 3 };
const shots = [];   // [instant, vue, façon d'y arriver]
const cam = (t, view, how = 'io') => shots.push([t, { z: 0, yaw: 0, pitch: 0, roll: 0, ...view }, how]);
const EASE = { io: inOut, lin: clamp, out: x => 1 - Math.pow(1 - clamp(x), 4), soft: x => ease(x, 0, 1), cut: x => (x >= 1 ? 1 : 0) };
function viewAt(t) {
  let i = shots.findIndex(s => s[0] > t); if (i < 0) return shots.at(-1)[1]; if (i === 0) return shots[0][1];
  const [ta, a] = shots[i - 1], [tb, b, how] = shots[i], k = EASE[how]((t - ta) / (tb - ta)), v = {};
  v.s = Math.exp(mix(Math.log(a.s), Math.log(b.s), k));
  // Pendant un grand zoom, le point visé se déplace comme le champ s'élargit : rien ne sort de l'image.
  const far = Math.abs(Math.log(a.s / b.s)) > .25 ? (1 / v.s - 1 / a.s) / (1 / b.s - 1 / a.s) : k;
  for (const n of ['x', 'y', 'z']) v[n] = mix(a[n], b[n], far);
  for (const n of ['yaw', 'pitch', 'roll']) v[n] = mix(a[n], b[n], k);
  return v;
}
// Introduction : au plus près de l'encoche, dans le noir.
cam(0, { x: -26, y: 66, s: 5.4, yaw: -.10, pitch: .05 }); cam(7.6, { x: 6, y: 74, s: 4.5, yaw: .03, pitch: .02 }, 'lin'); cam(8, { x: 0, y: 60, s: 5.6 }, 'soft');
// Le titre : tout le MacBook.
cam(9.9, { x: 0, y: 640, s: .70, yaw: -.10, pitch: .20 }, 'out'); cam(11.2, { x: 0, y: 632, s: .73, yaw: -.03, pitch: .19 }, 'lin'); cam(12.1, { ...MACRO, s: 3.05, yaw: -.10, pitch: .03 });
// Musique.
cam(16.3, { ...MACRO, s: 3.25, yaw: .06, pitch: .02 }, 'lin'); cam(17.1, { ...MACRO, s: 2.95, yaw: .10, pitch: .03 }); cam(19.8, { ...MACRO, s: 3.08, yaw: .02 }, 'lin');
// Notifications, concentration, réglages.
cam(20.2, { ...MACRO, s: 3.1, yaw: .02 }, 'soft'); cam(25.8, { ...MACRO, s: 3.3, yaw: -.09, pitch: .02 }, 'lin'); cam(26.2, { ...MACRO, y: 136, s: 3.4, yaw: -.09, pitch: .02 }, 'soft'); cam(28.3, { ...MACRO, y: 136, s: 3.55, yaw: -.03 }, 'lin');
// Le clavier s'allume, puis le doigt au bord du trackpad.
cam(29.3, { x: 0, y: 900, s: .53, yaw: .10, pitch: .52 }); cam(30.8, { x: 0, y: 905, s: .55, yaw: .04, pitch: .52 }, 'lin'); cam(31.8, { x: 190, y: 1040, s: .655, yaw: -.17, pitch: .62 }); cam(34, { x: 200, y: 1036, s: .68, yaw: -.11, pitch: .61 }, 'lin');
// La double touche, vue de près, puis l'écran qui répond.
cam(34.001, { x: -120, y: 1000, z: 800, s: 1.9, yaw: .14, pitch: .85 }, 'cut'); cam(34.75, { x: -128, y: 1000, z: 795, s: 2.05, yaw: .09, pitch: .85 }, 'lin'); cam(34.751, { x: -470, y: 160, s: 2.7, yaw: .16, pitch: .04 }, 'cut'); cam(37, { x: -450, y: 160, s: 2.55, yaw: .08, pitch: .04 }, 'lin');
cam(37.001, { ...MACRO, y: 150, s: 2.95, yaw: -.12, pitch: .03 }, 'cut'); cam(40, { ...MACRO, y: 146, s: 3.05, yaw: -.03 }, 'lin');
// Fichiers.
cam(48, { ...MACRO, s: 3.0, yaw: .06 }, 'lin');
// Outils.
cam(48.001, { ...MACRO, y: 132, s: 3.35, yaw: .10, pitch: .02 }, 'cut'); cam(50, { ...MACRO, y: 134, s: 3.45, yaw: .05 }, 'lin'); cam(58, { ...MACRO, y: 138, s: 3.2, yaw: -.08, pitch: .02 }, 'lin');
// Branchements et alertes.
cam(58.001, { ...MACRO, y: 130, s: 3.5, yaw: -.10, pitch: .03 }, 'cut'); cam(64.5, { ...MACRO, y: 130, s: 3.6, yaw: .06 }, 'lin'); cam(68, { ...MACRO, y: 132, s: 3.4, yaw: .11, pitch: .02 }, 'lin');
// Claude.
cam(68.001, { ...MACRO, y: 163, s: 2.78, yaw: .08, pitch: .03 }, 'cut'); cam(74, { ...MACRO, y: 163, s: 2.9, yaw: -.05 }, 'lin');
// La fin répond au début.
cam(87.4, { x: 0, y: 120, s: 3.6, yaw: .06, pitch: .03 }, 'cut'); cam(92.2, { x: 0, y: 84, s: 4.4, yaw: -.02, pitch: .02 }, 'lin'); cam(98, { x: 0, y: 84, s: 4.6 }, 'lin');

// ───────────── La lumière ─────────────
const PALETTES = {
  aube: [[.16, .28, .62], [.47, .32, .68], [.93, .51, .52], [.98, .74, .48], [.35, .66, .95], [.98, .45, .62], [1, .86, .56]],
  lagon: [[.05, .22, .48], [.10, .42, .68], [.22, .70, .72], [.72, .90, .68], [.20, .55, .95], [.18, .80, .74], [.80, .96, .70]],
  braise: [[.34, .08, .30], [.72, .18, .34], [.97, .44, .28], [1, .76, .40], [.52, .20, .62], [1, .38, .34], [1, .80, .42]],
  lilas: [[.17, .14, .48], [.42, .26, .74], [.80, .46, .84], [.98, .72, .82], [.32, .42, .95], [.92, .46, .82], [1, .78, .74]],
  nuit: [[.05, .08, .26], [.12, .18, .50], [.30, .30, .74], [.60, .52, .90], [.12, .42, .86], [.44, .32, .84], [.56, .70, .98]],
};
const palette = new Track(PALETTES.aube.flat());
const paint = (t, name, d = 1.2) => palette.to(t, PALETTES[name].flat(), d, 0);
paint(20, 'lagon', .01); paint(24, 'nuit', 1.4); paint(26, 'aube', .01); paint(34.75, 'lilas', .01); paint(40, 'aube', .01); paint(48, 'braise', .01); paint(52, 'lagon', .9); paint(56, 'nuit', .9); paint(58, 'lilas', .01); paint(64.5, 'braise', .3); paint(68, 'nuit', .01); paint(74, 'aube', .01);

const bright = new Track(.0).to(6.7, .10, 1.4, 0).to(7.9, 1.0, .45, 0).to(27.25, .40, .5, 0).to(28.6, .26, .9, 0).to(30.9, .92, .9, 0).to(34.0, .8, .01, 0).to(34.75, 1, .01, 0).to(90.2, .0, 1.9, 0);
const lightKeys = [[27.30, .34], [27.45, .46], [27.62, .60], [27.80, .74], [27.98, .88], [28.15, 1]];   // la luminosité monte pour de vrai
lightKeys.forEach(([t, v]) => bright.keys.push([t, v, .26, 0])); bright.keys.sort((a, b) => a[0] - b[0]);
const dusk = new Track(1).to(8, 0, .5, 0).to(11.5, 1, .9, 0).to(28.4, 0, .9, 0).to(34.75, .85, .01, 0).to(37, 1, .01, 0);
const zoomWall = new Track(1.9).to(8, 1, 1.6, 0).to(11.3, 1.9, 1.4, 0).to(28.4, 1, 1.4, 0).to(34.75, 1.55, .01, 0).to(37, 1.9, .01, 0);
const keyLight = new Track(0).to(29.3, .1, .4, 0).to(29.562, .3, .3, 0).to(29.825, .55, .3, 0).to(30.087, .8, .3, 0).to(30.35, 1, .3, 0).to(31.2, .35, 1, 0);

// ───────────── L'encoche ─────────────
const boxTrack = new Track(BOX.idle), tintTrack = new Track(GLOW.none), glassTrack = new Track(0), faces = [[-1, 'idle']];
function face(t, name, tint = GLOW.none, soft) {
  const quiet = soft ?? SMALL.includes(name);
  boxTrack.to(t, BOX[name], quiet ? .42 : .5, quiet ? .14 : .26);
  tintTrack.to(t, glassTint(tint), .5, 0);
  glassTrack.to(t, name === 'idle' ? 0 : 1, name === 'idle' ? .4 : .12, 0);
  faces.push([t, name]);
}
const page = (t, name, tint) => { boxTrack.to(t, BOX[name], .42, .18); tintTrack.to(t, glassTint(tint), .5, 0); faces.push([t, name]); };
const faceAt = t => faces.findLast(f => f[0] <= t)[1];

// Musique : trois morceaux, trois couleurs, puis le lecteur.
const D = COVERS.map(c => deep(c.rgb));
face(8.05, 'announce', D[0]); face(10.9, 'compact', D[0]);
face(12, 'announce', D[0]); cue(8, 'impact'); cue(12, 'pop');
page(13.5, 'announce', D[1]); page(15, 'announce', D[2]); cue(13.5, 'pop', { p: 3 }); cue(15, 'pop', { p: 5 });
face(16.3, 'compact', D[2]); cue(16.3, 'close');
face(17.1, 'music', D[2], false); cue(17.1, 'open');
page(18.5, 'music', D[0]); cue(18.5, 'click'); cue(18.55, 'pop', { p: 7 });
// Notifications.
face(20, 'message', deep([.30, .80, .38]), false); cue(20, 'ding'); page(22, 'message', deep([.98, .55, .20])); cue(22, 'ding', { p: 4 });
page(24, 'focus', GLOW.focus); cue(24, 'open'); [24.9, 25.25, 25.6].forEach(t => cue(t, 'mute'));
// Volume, luminosité, clavier.
face(26, 'level', GLOW.volume); page(27.25, 'level', GLOW.brightness); page(28.6, 'level', GLOW.keyboard);
[26.05, 26.2, 26.35, 26.5, 26.65, 26.8].forEach((t, i) => cue(t, 'tick', { p: i * 2 })); lightKeys.forEach(([t], i) => cue(t, 'tick', { p: 4 + i * 2 })); [29.3, 29.562, 29.825, 30.087, 30.35].forEach((t, i) => cue(t, 'glow', { p: i * 2 }));
face(31.1, 'idle');
cue(34.25, 'tap'); cue(34.5, 'tap', { p: 2 }); cue(34.75, 'halo');
face(37, 'shortcuts', GLOW.shortcuts); cue(37, 'open'); [37.8, 38.4, 39.0].forEach((t, i) => cue(t, 'click', { p: i }));
// Fichiers.
face(39.95, 'idle'); face(40.85, 'drop', D[0], false); cue(40.85, 'open'); page(41.75, 'files', D[0]); cue(41.75, 'drop'); cue(42.6, 'click'); cue(43.85, 'click'); cue(44.95, 'done'); cue(46.0, 'click'); cue(46.1, 'waves');
// Outils.
face(47.8, 'idle'); face(48, 'tools', GLOW.none, false); cue(48, 'open'); page(50, 'dial', GLOW.timer); cue(49.9, 'click');
page(52, 'watch', GLOW.stopwatch); page(52.75, 'laps', GLOW.stopwatch); cue(52, 'click'); cue(52.75, 'click', { p: 2 }); cue(53.35, 'click', { p: 4 });
page(54, 'batteries', GLOW.batteries); cue(54, 'fill'); page(56, 'memory', GLOW.memory); cue(56, 'fill', { p: 3 });
// Branchements, alertes.
const CHARGE = [.36, .90, .48], SKY = [.45, .70, 1], VIOLET = [.70, .60, 1], HOT = [1, .42, .30], AMBER = [1, .66, .28];
face(58, 'notice', deep(CHARGE)); cue(58, 'power'); page(59.5, 'notice', deep(SKY)); cue(59.5, 'pop', { p: 2 }); page(61, 'notice', deep(VIOLET)); cue(61, 'pop', { p: 5 }); page(62.5, 'alert', deep([.40, .80, 1])); cue(62.5, 'rise');
page(64.5, 'alert', deep(HOT)); cue(64.5, 'alert'); cue(65.95, 'click'); page(66.5, 'alert', deep(AMBER)); cue(66.5, 'alert', { p: 2 }); cue(67.6, 'click');
face(68, 'sessions', GLOW.claude, false); cue(68, 'open'); cue(71.5, 'ding', { p: 2 });
face(74, 'idle');
face(87.3, 'compact', D[0]); face(89.6, 'idle'); cue(89.6, 'close');

// La pochette glisse et grandit d'un visage à l'autre.
const coverBox = new Track([-75, 16, 21]), coverOn = new Track(0), coverShift = new Track(0), waveBox = new Track([75, 16, 17]), waveOn = new Track(0), waveColor = new Track(brightOf(COVERS[0].rgb));
const BIGCOVER = [-146, 66, 48], PLAYCOVER = [-154, 72, 60], TINY = [-108.5, 17, 21];
const cover = (t, at, w, on, d = .5, b = .26) => { coverBox.to(t, at, d, b); waveBox.to(t, w, d, b); coverOn.to(t, on, .3, 0); waveOn.to(t, on, .3, 0); };
cover(8.05, BIGCOVER, [152, 66, 25], 1); cover(10.9, TINY, [108.5, 17, 17], 1, .42, .14); cover(12, BIGCOVER, [152, 66, 25], 1); cover(16.3, TINY, [108.5, 17, 17], 1, .42, .14); cover(17.1, PLAYCOVER, [168, 72, 25], 1); cover(19.95, [-75, 16, 21], [75, 16, 17], 0, .42, .14);
cover(87.0, TINY, [108.5, 17, 17], 1, .01, 0); cover(89.6, [-75, 16, 21], [75, 16, 17], 0, .42, .14);
coverShift.to(13.5, 1, .5, .1).to(15, 2, .5, .1).to(18.5, 3, .5, .1).to(86.9, 0, .01, 0);
waveColor.to(13.5, brightOf(COVERS[1].rgb), .5, 0).to(15, brightOf(COVERS[2].rgb), .5, 0).to(18.5, brightOf(COVERS[0].rgb), .5, 0);
const persist = document.createElement('div'); $('#mid').append(persist);
persist.innerHTML = `<div class="abs" id="cover" style="overflow:hidden"><div id="reel" class="abs" style="left:0;top:0;width:100%;height:100%">${[0, 1, 2, 0].map((c, i) => `<div class="abs" style="left:0;top:${i * 100}%;width:100%;height:100%">${coverSvg(c).replaceAll('g1', 'g1' + i).replaceAll('g2', 'g2' + i).replaceAll('g3', 'g3' + i)}</div>`).join('')}</div><div class="abs" style="inset:0;border-radius:inherit;box-shadow:inset 0 0 0 .6px rgba(255,255,255,.16)"></div></div><div class="abs" id="wave" style="width:25px;height:20px;left:-12.500px;top:-10px;transform-origin:50% 50%">${waveHtml(25, 20, '#fff')}</div>`;
function drawCover(t) {
  const [x, y, s] = coverBox.at(t), c = $('#cover'), w = $('#wave'), [wx, wy, ww] = waveBox.at(t), o = clamp(coverOn.at(t));
  c.style.cssText += `;left:${x - s / 2}px;top:${y - s / 2}px;width:${s}px;height:${s}px;border-radius:${s * .24}px;opacity:${o};display:${o > .01 ? 'block' : 'none'};box-shadow:0 3px 8px rgba(0,0,0,${.35 * clamp((s - 21) / 27)})`;
  $('#reel').style.top = -coverShift.at(t) * 100 + '%';
  w.style.opacity = o; w.style.display = o > .01 ? 'block' : 'none'; w.style.transform = `translate(${wx}px,${wy}px) scale(${ww / 25})`; const col = rgb(waveColor.at(t)); w.querySelectorAll('.bar').forEach(b => b.style.background = col); drawWave(w, t);
}
const announce = (a, b, i) => layer(a, b, 'announce', `<div class="abs" style="left:78px;top:46px">${names(COVERS[i].title, COVERS[i].artist)}</div>`, null, { enter: 'fade' });
announce(8.1, 10.9, 0); announce(12.05, 13.5, 0); announce(13.55, 15, 1); announce(15.05, 16.3, 2);

tabs(17.12, 20, new Track(0)); tabs(24.05, 26, new Track(2)); tabs(37.05, 39.9, new Track(2)); tabs(41.8, 47.8, new Track(1)); tabs(48.05, 57.95, new Track(2)); tabs(68.05, 73.95, new Track(3));

// Le lecteur.
layer(17.12, 19.95, 'music', `<div class="abs n0" style="left:92px;top:52px">${names(COVERS[2].title, COVERS[2].artist)}</div><div class="abs n1" style="left:92px;top:52px">${names(COVERS[0].title, COVERS[0].artist)}</div>
  <div class="abs row num" style="left:20px;right:20px;top:114px;height:16px;gap:9px;font-size:11px;font-weight:500;color:rgba(255,255,255,.7)"><span class="a" style="width:40px"></span><div style="position:relative;flex:1;height:5px;border-radius:3px;background:rgba(255,255,255,.2)"><div class="abs f" style="left:0;top:0;height:5px;border-radius:3px"></div></div><span class="b" style="width:40px;text-align:right"></span></div>
  <div class="abs row" style="left:18px;right:18px;top:143px;height:46px;justify-content:space-between"><div class="row" style="gap:8px">${tap('note', 32, 17)}${tap('capture', 32, 17)}</div><div class="row" style="gap:10px">${tap('back', 38, 24, false)}${tap('pause', 46, 27, false)}${tap('forward', 38, 24, false, 'next')}</div><div class="row" style="gap:8px">${tap('mic', 32, 17)}${tap('moon', 32, 16)}</div></div>`,
  (t, l, now) => { const k = ease(now, 18.5, 18.8), i = k < .5 ? 2 : 0, at = i === 2 ? 72 + t * 14 : (now - 18.65) * 14 + 1, len = COVERS[i].length; l.q('.n0').style.opacity = 1 - clamp(k * 2); l.q('.n1').style.opacity = clamp(k * 2 - 1); for (const [q, v] of [['.n0', clamp(k * 2)], ['.n1', 1 - clamp(k * 2 - 1)]]) l.q(q).style.filter = v > .01 ? `blur(${v * 6}px)` : 'none';
    l.q('.a').textContent = clock(at); l.q('.b').textContent = '-' + clock(len - at); l.q('.f').style.width = clamp(at / len) * 100 + '%'; l.q('.f').style.background = rgb(waveColor.at(now)); press(l.q('.next'), now, 18.5); });

// Les notifications.
const bubble = `<svg viewBox="0 0 60 60" width="38" height="38" style="display:block"><defs><linearGradient id="gm" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#7cf07a"/><stop offset="1" stop-color="#23b53c"/></linearGradient></defs><rect width="60" height="60" rx="14.500" fill="url(#gm)"/><path d="M30 12c-11.600 0-21 7.300-21 16.300 0 5.300 3.200 9.900 8.200 12.900-.3 2.200-1.500 4.200-3.400 5.800 3.800-.2 7-1.500 9.300-3.500 2.200.6 4.500.9 6.900.9 11.600 0 21-7.200 21-16.100S41.600 12 30 12Z" fill="#fff"/></svg>`;
const shop = `<svg viewBox="0 0 60 60" width="38" height="38" style="display:block"><defs><linearGradient id="gs" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="#ffb04d"/><stop offset="1" stop-color="#f0562c"/></linearGradient></defs><rect width="60" height="60" rx="14.500" fill="url(#gs)"/><path d="M16 42V18l14 15 14-15v24" fill="none" stroke="#fff" stroke-width="5.500" stroke-linecap="round" stroke-linejoin="round"/></svg>`;
const message = (a, b, art, who, from, text, phone) => layer(a, b, 'message', `<div class="abs row" style="left:20px;right:20px;top:30px;height:80px;gap:13px;text-shadow:0 1px 3px rgba(0,0,0,.3)"><div class="row art" style="position:relative;width:46px;height:46px;justify-content:center;flex:none">${art}${phone ? `<div class="abs row" style="right:-3px;bottom:-2px;width:19px;height:19px;border-radius:50%;background:#292929;justify-content:center;box-shadow:inset 0 0 0 .6px rgba(255,255,255,.25)">${icon('phone', 12)}</div>` : ''}</div><div style="flex:1"><div class="row t" style="justify-content:space-between"><span style="font-size:14px;font-weight:600">${who}</span><span style="font-size:11px;font-weight:500;color:rgba(255,255,255,.6)">${from}</span></div><div class="t" style="font-size:12.500px;font-weight:500;color:rgba(255,255,255,.82);margin-top:2.500px;letter-spacing:-.02em">${text}</div></div></div>`,
  (t, l) => { l.q('.art').style.transform = `scale(${mix(.5, 1, spring(t - .04, .5, .4))})`; }, { enter: 'fade' });
message(20.03, 22, bubble, 'Camille', 'Messages', 'Tu viens ce soir ? On mange vers 20 h.', true); message(22.03, 24, shop, 'Votre commande est en route', 'Maison Nova', 'Livraison prévue demain matin.');
layer(24.03, 25.95, 'focus', `<div class="abs row" style="left:22px;right:22px;top:32px;height:90px;gap:16px">${ring(50, 5, rgb(TONE.focus), icon('moon', 21, rgb(TONE.focus)))}<div><div class="num c" style="font-size:33px;font-weight:500;line-height:1.08"></div><div class="t h" style="font-size:11.500px;font-weight:500;color:rgba(255,255,255,.7)"></div></div><div class="row" style="margin-left:auto;gap:8px">${pill('+5')}${tap('x', 36, 16)}</div></div>`,
  (t, l, now) => { const left = 25 * 60 - t * 1.0 - 1; l.q('.c').textContent = clock(left); setRing(l.q('.ring'), ease(t, 0, .7) * left / 1500); const n = [24.9, 25.25, 25.6].filter(x => now >= x).length; l.q('.h').textContent = n === 0 ? 'Rien ne vous dérange' : n === 1 ? '1 notification en attente' : `${n} notifications en attente`; });

// Les barres.
const volume = new Track(.31); [26.05, 26.2, 26.35, 26.5, 26.65, 26.8].forEach((t, i) => volume.to(t, .3125 + (i + 1) * .0625, .26, .12)); levelLayer(26.03, 27.25, 'volume', volume);
const light = new Track(.34); lightKeys.forEach(([t, v]) => light.to(t, v, .26, .12)); levelLayer(27.27, 28.6, 'brightness', light);
const keysLevel = new Track(0).to(29.3, .1, .3, 0).to(29.562, .3, .3, 0).to(29.825, .55, .3, 0).to(30.087, .8, .3, 0).to(30.35, 1, .3, 0); levelLayer(28.62, 31.1, 'keyboard', keysLevel);

// Les gestes du trackpad.
const fingerAt = t => {
  const pad = (x, z, on, pulse = 0) => [x, z, on, pulse];
  if (t > 28.9 && t < 31.2) return pad(mix(-210, 210, ease(t, 29.25, 30.4)), 706, ease(t, 28.95, 29.2) * (1 - ease(t, 30.6, 30.9)));
  if (t > 31.6 && t < 34) return pad(288, mix(985, 725, ease(t, 32.0, 33.1)), ease(t, 31.65, 31.95) * (1 - ease(t, 33.4, 33.7)));
  if (t >= 34 && t < 34.75) { const a = t > 34.22 && t < 34.36 ? 1 : 0, b = t > 34.47 && t < 34.62 ? 1 : 0; return pad(-272, 722, Math.max(bell(t, 34.17, 34.42), bell(t, 34.42, 34.68)) * 1.1, Math.max(t > 34.25 ? 1 - ease(t, 34.25, 34.5) : 0, t > 34.5 ? 1 - ease(t, 34.5, 34.74) : 0) * (t > 34.25 ? 1 : 0)); }
  return [0, 0, 0, 0];
};
const sideShown = new Track(0).to(31.95, 1, .46, .28).to(33.85, 0, .3, 0), cornerShown = new Track(0).to(34.76, 1, .46, .28).to(36.75, 0, .3, 0);
const sideValue = t => mix(.30, .82, ease(t, 32.0, 33.1));
[32.1, 32.3, 32.5, 32.7, 32.9, 33.05].forEach((t, i) => cue(t, 'tick', { p: i * 2 }));
function gestureAt(t) {
  const off = { halo: [0, 0, 0, 0], haloBox: [0, 0, 1, 1], haloCol: [1, 1, 1], haloDeep: [0, 0, 0] };
  if (t > 31.95 && t < 34) { const on = sideShown.at(t), v = sideValue(t), side = 735 - 9 + (1 - on) * 62; return { halo: [1, clamp(on), 956 * (1 - mix(.2, .8, v)), (.45 + .55 * v)], haloBox: [side, 478, 106, 236], haloCol: [1, 1, 1], haloDeep: [.10, .10, .11] }; }
  if (t > 34.76 && t < 37) { const on = cornerShown.at(t), w = 190, h = 62; return { halo: [3, clamp(on), 0, 1], haloBox: [735 - (w - 44) / 2 + (1 - on) * w, (h - 44) / 2 - (1 - on) * h, w + 44, h + 44], haloCol: TONE.blue, haloDeep: deep(TONE.blue) }; }
  return off;
}
// La barre debout et le nom du geste, posés sur ces verres.
layer(31.97, 34, [62, 236], `<div class="abs col" style="inset:18px 0;align-items:center;gap:10px;text-shadow:0 0 4px rgba(0,0,0,.4)"><div class="num v" style="font-size:14px;font-weight:600"></div><div style="position:relative;flex:1;width:10px;border-radius:5px;background:rgba(255,255,255,.18)"><div class="abs f" style="left:0;bottom:0;width:10px;border-radius:5px;background:#fff;box-shadow:0 0 14px rgba(255,255,255,.6)"></div></div>${speaker(18)}</div>`,
  (t, l, now) => { const on = sideShown.at(now), v = sideValue(now); l.el.style.left = 735 - 62 + (1 - on) * 62 + 'px'; l.el.style.top = 478 - 118 + 'px'; l.el.style.opacity = clamp((on - .6) / .35); l.q('.v').textContent = Math.round(v * 100); l.q('.f').style.height = v * 100 + '%'; l.all('[data-w]').forEach(e => e.style.opacity = v > +e.dataset.w / 3 ? 1 : .3); }, { host: '#free', enter: 'none' });
layer(34.78, 37, [190, 62], `<div class="abs row t" style="inset:0;padding:0 18px;gap:10px;font-size:14px;font-weight:600;text-shadow:0 0 5px rgba(0,0,0,.5)"><div style="width:28px">${icon('mission', 26, rgb(TONE.blue))}</div>Mission Control</div>`,
  (t, l, now) => { const on = cornerShown.at(now); l.el.style.left = -735 - (1 - on) * 190 + 'px'; l.el.style.top = -(1 - on) * 62 + 'px'; l.el.style.opacity = clamp((on - .86) / .12); }, { host: '#free', enter: 'none' });

// La page des raccourcis : chaque coin, son action.
const ZONES = [['En haut à gauche', 'mission', TONE.blue, 7, 7, 38, 34, 15], ['En haut à droite', 'capture', TONE.yellow, 151, 7, 38, 34, 16], ['En bas à droite', 'apps', TONE.blue, 151, 80, 38, 34, 15], ['En bas à gauche', 'desktop', TONE.blue, 7, 80, 38, 34, 16], ['', 'sun', TONE.yellow, 5, 42, 20, 37, 12], ['', 'vol', [.92, .94, 1], 171, 42, 20, 37, 11], ['', 'keylight', TONE.ice, 65, 5, 66, 20, 13], ['', '', [1, 1, 1], 65, 96, 66, 20, 0]];
const CHOICES = [['mission', 'Mission Control', TONE.blue], ['windows', 'Fenêtres de l’app', TONE.blue], ['desktop', 'Voir le bureau', TONE.blue], ['apps', 'Apps', TONE.blue], ['search', 'Spotlight', [.92, .94, 1]], ['capture', 'Capture d’écran', TONE.yellow], ['play', 'Lecture / pause', [1, .5, .66]], ['note', 'Nouvelle note', TONE.yellow], ['moon', 'Concentration', TONE.focus], ['lock', 'Verrouiller', [1, .56, .46]]];
const zonePick = [[37, 0, 0], [37.8, 1, 5], [38.4, 2, 3], [39.0, 3, 2]], listAt = new Track(0).to(37.8, 82, .4, 0).to(38.4, 52, .4, 0).to(39.0, 26, .4, 0);
layer(37.03, 39.95, 'shortcuts', `<div class="abs" style="left:17px;top:42px;width:196px;height:121px;border-radius:17px;background:linear-gradient(rgba(255,255,255,.13),rgba(255,255,255,.06));box-shadow:inset 0 0 0 .8px rgba(255,255,255,.2)">${ZONES.map(([, ic, c, x, y, w, h, s], i) => `<div class="abs row z" style="left:${x}px;top:${y}px;width:${w}px;height:${h}px;border-radius:${i < 4 ? 11 : 9}px;justify-content:center">${ic === 'vol' ? speaker(s, rgb(c)) : ic ? icon(ic, s * 1.2, rgb(c)) : '<div style="width:9px;height:2px;border-radius:1px;background:rgba(255,255,255,.35)"></div>'}</div>`).join('')}</div><div class="abs t" style="left:17px;width:196px;top:171px;text-align:center;font-size:11px;font-weight:500;color:rgba(255,255,255,.68)">Touchez deux fois un coin</div>
  <div class="abs t ti" style="left:233px;top:42px;font-size:13px;font-weight:600"></div><div class="abs" style="left:225px;top:64px;width:169px;height:144px;overflow:hidden;-webkit-mask:linear-gradient(#000 80%,transparent)"><div class="abs li" style="left:0;top:0;width:169px"><div class="abs sel" style="left:0;width:169px;height:25px;border-radius:8px"></div>${CHOICES.map(([ic, n, c]) => `<div class="row" style="position:relative;height:25px;margin-bottom:1px;padding:0 7px;gap:7px;font-size:12.500px;font-weight:500;letter-spacing:-.02em"><div class="row" style="width:20px;justify-content:center">${icon(ic, 15, rgb(c))}</div><span>${n}</span></div>`).join('')}</div></div>`,
  (t, l, now) => { const i = zonePick.findLastIndex(z => now >= z[0]), [when, zone, row] = zonePick[Math.max(0, i)]; l.all('.z').forEach((e, k) => { const c = ZONES[k][2], here = k === zone, flash = here && i > 0 ? 1 - ease(now, when, when + .5) : 0; e.style.background = rgb(c, k === 7 ? .05 : here ? .42 + .4 * flash : .15); e.style.boxShadow = here ? `inset 0 0 0 1.400px ${rgb(c, .95)}, 0 0 ${18 * flash}px ${rgb(c, .9 * flash)}` : 'none'; }); l.q('.ti').textContent = ZONES[zone][0]; l.q('.li').style.top = -listAt.at(now) + 'px'; const s = l.q('.sel'); s.style.top = row * 26 + 'px'; s.style.background = rgb(CHOICES[row][2], .22); });

// Les fichiers.
const logo = '../../docs/images/logo.png';
const file = (name, size = 50, bg = '') => `<div class="col" style="align-items:center;gap:4px"><div class="row" style="width:${size}px;height:${size}px;justify-content:center;${bg}"><img src="${logo}" style="width:${size}px;height:${size}px;display:block"></div><div class="t" style="font-size:10px;font-weight:500;color:rgba(255,255,255,.92)">${name}</div></div>`;
layer(40.87, 41.75, 'drop', `<div class="abs row" style="left:16px;right:16px;top:38px;bottom:16px;gap:10px">${[['drop', 'Garder ici', 'flex:1'], ['waves', 'AirDrop', 'width:122px']].map(([ic, n, w], i) => `<div class="col d${i}" style="${w};height:100%;align-items:center;justify-content:center;gap:7px;border-radius:22px;font-size:12.500px;font-weight:600">${icon(ic, 28)}<span class="t">${n}</span></div>`).join('')}</div>`,
  (t, l) => { const c = rgb(brightOf(COVERS[0].rgb), .95); l.q('.d0').style.cssText += `;background:rgba(255,255,255,.2);border:1.500px solid ${c}`; l.q('.d1').style.cssText += ';background:rgba(255,255,255,.08);border:1.500px dashed rgba(255,255,255,.28);opacity:.7'; l.q('.d0 svg').style.transform = `translateY(${-5 * bell(t, .1, .5)}px)`; });
const FORMATS = ['JPEG', 'HEIC', 'PDF', 'AVIF', 'Détourer', 'Lire le texte', 'TIFF', 'GIF', 'ZIP'], fileColor = rgb(brightOf(COVERS[0].rgb));
layer(41.78, 47.75, 'files', `<div class="abs row" style="left:16px;top:36px;height:82px;gap:6px"><div class="new" style="width:72px;padding:5px 3px;border-radius:13px;overflow:visible">${file('Affiche.heic')}</div><div class="old" style="width:72px;padding:5px 3px">${file('Affiche.png')}</div></div>
  <div class="abs row acts" style="left:0;right:0;top:133px;height:30px;justify-content:center;gap:8px">${pill('Convertir', 'convert', true, 'cv')}${pill('AirDrop', 'waves', false, 'ad')}${pill('Finder', 'folder')}${pill('Retirer', 'x')}</div>
  <div class="abs fm" style="left:0;right:0;top:133px;height:30px;overflow:visible"><div class="abs" style="left:18px;top:0">${tap('left', 30, 14)}</div><div class="abs" style="left:56px;right:0;top:-6px;height:42px;overflow:hidden;-webkit-mask:linear-gradient(90deg,transparent,#000 14px)"><div class="abs row strip" style="left:0;top:6px;gap:6px">${FORMATS.map((f, i) => pill(f, '', false, 'f' + i)).join('')}</div></div></div>
  <div class="abs row pg" style="left:24px;right:24px;top:133px;height:30px"><div style="position:relative;flex:1;height:6px;border-radius:3px;background:rgba(255,255,255,.2)"><div class="abs b" style="left:0;top:0;height:6px;border-radius:3px;background:${fileColor}"></div></div></div>
  <div class="abs t st" style="left:0;right:0;top:170px;text-align:center;font-size:11px;font-weight:500;color:rgba(255,255,255,.68)"></div>`,
  (t, l, now) => {
    const born = spring(now - 41.8, .5, .3), done = spring(now - 44.95, .45, .25), o = l.q('.old'), n = l.q('.new');
    n.style.width = 72 * clamp(done, 0, 1.1) + 'px'; n.style.opacity = clamp(done); n.style.marginRight = -6 * (1 - clamp(done)) + 'px'; n.style.transform = `scale(${mix(.7, 1, done)})`; n.style.background = `rgba(255,255,255,${.2 * clamp(done)})`; n.style.boxShadow = `inset 0 0 0 1.500px ${fileColor}`; n.style.padding = done > .02 ? '5px 3px' : '0';
    o.style.transform = `scale(${mix(1.25, 1, born)})`;
    const choose = ease(now, 42.62, 42.85) * (1 - ease(now, 43.87, 44.0)), work = ease(now, 43.95, 44.1) * (1 - ease(now, 44.9, 45.05)), acts = Math.max(1 - ease(now, 42.62, 42.8), ease(now, 45.0, 45.2));
    for (const [q, v] of [['.acts', acts], ['.fm', choose], ['.pg', work]]) { l.q(q).style.opacity = v; l.q(q).style.display = v < .01 ? 'none' : ''; }
    l.q('.strip').style.left = -34 * ease(now, 43.0, 43.6) + 'px'; l.q('.f1').style.background = `rgba(255,255,255,${.13 + .2 * ease(now, 43.6, 43.8)})`; press(l.q('.f1'), now, 43.85); press(l.q('.cv'), now, 42.6); press(l.q('.ad'), now, 46.0);
    l.q('.ad').style.background = `rgba(255,255,255,${.13 + .22 * ease(now, 45.85, 46) * (1 - ease(now, 47, 47.4))})`;
    l.q('.b').style.width = ease(now, 44.0, 44.9) * 100 + '%';
    l.q('.st').textContent = now < 43.9 ? '1 fichier' : now < 44.95 ? 'Conversion en HEIC…' : '« Affiche.heic » est prêt, à côté de l’original';
  });
// La souris, et le fichier qu'elle porte.
const pointer = document.createElement('div'); pointer.className = 'abs'; pointer.style.zIndex = 5; $('#free').append(pointer);
pointer.innerHTML = `<div class="abs carried" style="left:-30px;top:-34px;filter:drop-shadow(0 6px 10px rgba(0,0,0,.35))">${file('Affiche.png', 52)}</div><svg class="abs arrow" viewBox="0 0 20 28" width="15" height="21" style="left:-1px;top:-1px;overflow:visible;filter:drop-shadow(0 1.500px 1.500px rgba(0,0,0,.4))"><path d="M1.500 1.500v20.500l4.900-4.700 3.100 7.500 3.800-1.600-3.100-7.300h6.900Z" fill="#000" stroke="#fff" stroke-width="1.500" stroke-linejoin="round"/></svg>`;
const paths = [   // [instant, x, y] ; la souris va de l'un à l'autre
  [[16.6, 190, 210], [17.05, 40, 26], [17.6, 60, 60], [18.35, 48, 166], [18.9, 48, 167], [19.7, 150, 250]],
  [[40.0, 300, 330], [40.8, 60, 92], [41.6, 12, 116], [42.0, -20, 124], [42.5, -116, 150], [42.75, -112, 152], [43.65, -96, 150], [44.0, -94, 152], [44.9, -60, 214], [45.8, -40, 150], [46.3, -38, 151], [47.3, 120, 262]],
  [[65.1, 190, 190], [65.85, 147, 62], [66.3, 148, 64], [67.4, 148, 64], [67.7, 149, 65], [68, 200, 160]]];
const pathAt = t => paths.find(p => t >= p[0][0] && t <= p.at(-1)[0]);
function pointerAt(t) {
  const p = pathAt(t); if (!p) return null; const i = Math.max(1, p.findIndex(k => k[0] >= t)), [ta, ax, ay] = p[i - 1], [tb, bx, by] = p[i], k = inOut((t - ta) / (tb - ta));
  return [mix(ax, bx, k), mix(ay, by, k) - 14 * Math.sin(Math.PI * k) * (Math.hypot(bx - ax, by - ay) > 90 ? 1 : 0)];
}
function drawPointer(t) {
  const p = pathAt(t); pointer.style.display = p ? 'block' : 'none'; if (!p) return; const [x, y] = pointerAt(t);
  pointer.style.left = x + 'px'; pointer.style.top = y + 'px'; pointer.style.opacity = ease(t, p[0][0], p[0][0] + .2) * (1 - ease(t, p.at(-1)[0] - .25, p.at(-1)[0]));
  const hold = pointer.querySelector('.carried'), g = p === paths[1] ? 1 - ease(t, 41.68, 41.8) : 0; hold.style.opacity = g; hold.style.display = g > .01 ? '' : 'none'; hold.style.transform = `rotate(${mix(-7, 0, ease(t, 40.2, 41.3))}deg)`;
  const click = Math.max(...[18.5, 42.6, 43.85, 46.0, 65.95, 67.6].map(c => ease(t, c - .07, c) * (1 - ease(t, c + .02, c + .16)))); pointer.querySelector('.arrow').style.transform = `scale(${1 - .16 * click})`;
}

// Les outils.
const TOOLS = [['timer', 'Minuteur', TONE.timer, 19], ['stopwatch', 'Chrono', TONE.stopwatch, 20], ['battery', 'Batteries', TONE.batteries, 21, .82], ['chip', 'Mémoire', TONE.memory, 21, .74], ['moon', 'Concentration', TONE.focus, 18.5], ['tap', 'Raccourcis', TONE.shortcuts, 21]];
layer(48.03, 50, 'tools', `<div class="abs row" style="left:7px;right:7px;top:34px;height:72px">${TOOLS.map(([ic, n, c, s, r]) => `<div class="col tl" style="flex:1;align-items:center;gap:6px"><div style="position:relative;width:42px;height:42px;border-radius:50%;background:${rgb(c, .15)}">${r ? ring(42, 2.6, rgb(c), icon(ic, s, rgb(c))) : `<div class="abs row" style="inset:0;justify-content:center">${icon(ic, s, rgb(c))}</div>`}</div><div class="t" style="font-size:10px;font-weight:500;color:rgba(255,255,255,.82);letter-spacing:-.02em">${n}</div></div>`).join('')}</div>`,
  (t, l, now) => { l.all('.tl').forEach((e, i) => { const k = spring(now - 48.05 - i * .125, .5, .38); e.style.transform = `translateY(${(1 - k) * -16}px) scale(${mix(.5, 1, k)})`; e.style.opacity = clamp(k * 1.4); }); l.all('.ring').forEach((e, i) => setRing(e, ease(now, 48.4 + i * .1, 49.3 + i * .1) * [.82, .74][i])); press(l.all('.tl')[0], now, 49.9); }, { enter: 'fade' });
[0, 1, 2, 3, 4, 5].forEach(i => cue(48.05 + i * .125, 'pluck', { p: i }));

const minutes = t => 15 + 10 * ease(t, 50.25, 51.15);
{ let last = 15; for (let t = 50.2; t < 51.3; t += 1 / 240) { const m = Math.round(minutes(t)); if (m !== last) { cue(t, 'ratchet'); last = m; } } cue(51.55, 'click'); }
layer(50.03, 52, 'dial', `<svg class="abs dl" style="left:0;top:38px;-webkit-mask:linear-gradient(90deg,transparent,#000 12%,#000 84%,transparent)" width="404" height="50"></svg><svg class="abs" style="left:197px;top:91px" width="10" height="9"><path d="M5 .8 9.300 8.200H.7Z" fill="${rgb(TONE.timer)}" stroke="${rgb(TONE.timer)}" stroke-linejoin="round"/></svg><div class="abs go row t" style="left:20px;top:116px;height:36px;padding:0 18px;border-radius:18px;font-size:14px;font-weight:600;color:${rgb(TONE.timer)};background:${rgb(TONE.timer, .24)}">Démarrer</div><div class="abs num ct" style="right:20px;top:111px;font-size:38px;font-weight:300;line-height:46px;color:${rgb(TONE.timer)};letter-spacing:-.03em"></div>`,
  (t, l, now) => { const v = minutes(now), c = i => rgb(TONE.timer, i <= v + .01 ? 1 : .38); let s = ''; for (let i = Math.max(0, Math.floor(v - 20)); i <= v + 21; i++) { const x = 202 + (i - v) * 10.5, major = i % 5 === 0, h = major ? 27 : 22; s += `<rect x="${x - 1.3}" y="${50 - h}" width="2.600" height="${h}" rx="1.300" fill="${c(i)}"/>` + (major ? `<text x="${x}" y="13.500" text-anchor="middle" font-family="Inter" font-size="12.500" font-weight="600" fill="${c(i)}">${i}</text>` : ''); } l.q('.dl').innerHTML = s; const run = now > 51.55 ? (now - 51.55) : 0; l.q('.ct').textContent = clock(Math.ceil(Math.round(v) * 60 - run)); press(l.q('.go'), now, 51.55); });

const watchTime = t => (t - 52) * 1.0 + 61.2, lapsAt = [52.75, 53.35], hundredths = s => [clock(s), ',' + String(Math.floor(s * 100 + 1e-6) % 100).padStart(2, '0')];
layer(52.03, 54, 'laps', `<div class="abs row" style="left:24px;right:20px;top:32px;height:88px;gap:8px"><div class="num" style="font-size:40px;font-weight:500"><span class="m"></span><span class="c" style="font-size:23px;color:${rgb(TONE.stopwatch)}"></span></div><div class="row" style="margin-left:auto;gap:8px">${pill('Tour', 'flag', false, 'tr')}${tap('pause', 44, 19, true, '', rgb(TONE.stopwatch, .42))}</div></div><div class="abs row" style="left:20px;top:114px;height:24px;gap:6px">${[2, 1].map(n => `<div class="row num lp" style="height:24px;padding:0 10px;border-radius:12px;background:rgba(255,255,255,.1);gap:5px;font-size:11.500px;font-weight:600"><span style="color:${rgb(TONE.stopwatch)}">${n}</span><span>${n === 1 ? '0:32,41' : '0:29,18'}</span></div>`).join('')}</div>`,
  (t, l, now) => { const [m, c] = hundredths(watchTime(now)); l.q('.m').textContent = m; l.q('.c').textContent = c; const [b, a] = l.all('.lp'); for (const [e, at] of [[a, lapsAt[0]], [b, lapsAt[1]]]) { const k = spring(now - at, .38, .2); e.style.opacity = clamp(k); e.style.transform = `scale(${mix(.6, 1, k)})`; e.style.display = now < at ? 'none' : 'flex'; } lapsAt.forEach(at => { if (Math.abs(now - at) < .3) press(l.q('.tr'), now, at); }); });

const CELLS = [['laptop', 64, 'MacBook', true], ['airpods', 71, 'G 71&ensp;D 88'], ['mouse', 45, 'Souris'], ['keyboard', 12, 'Clavier']], RED = [1, .45, .38];
layer(54.03, 56, 'batteries', `<div class="abs row" style="left:14px;right:14px;top:38px;gap:4px;justify-content:center;align-items:flex-start">${CELLS.map(([ic, v, n, ch]) => `<div class="col" style="width:88px;align-items:center;gap:5px"><div style="position:relative">${ring(52, 4.5, rgb(v <= 20 ? RED : TONE.batteries), icon(ic, 25, 'rgba(255,255,255,.95)'))}${ch ? `<div class="abs" style="left:19px;top:-6px;filter:drop-shadow(0 0 1.500px #000) drop-shadow(0 0 1px #000)">${icon('bolt', 14, rgb(TONE.batteries))}</div>` : ''}</div><div style="text-align:center"><div class="num p" style="font-size:13px;font-weight:600"></div><div class="t" style="font-size:10.500px;font-weight:500;color:rgba(255,255,255,.68);margin-top:1px">${n}</div></div></div>`).join('')}</div>`,
  (t, l, now) => { l.all('.ring').forEach((e, i) => setRing(e, CELLS[i][1] / 100 * outCubic((now - 54.05 - i * .1) / .9))); l.all('.p').forEach((e, i) => e.textContent = Math.round(CELLS[i][1] * outCubic((now - 54.05 - i * .1) / .9)) + ' %'); });

const HEAVY = [['Montage vidéo', '4,1 Go', .26, 'play', '#8a5cff'], ['Navigateur', '2,8 Go', .175, 'search', '#2f8bff'], ['Photos', '1,3 Go', .08, 'grid', '#ff8a3c']];
layer(56.03, 57.95, 'memory', `<div class="abs row" style="left:20px;right:24px;top:32px;height:118px;gap:20px"><div class="col" style="width:100px;align-items:center;gap:6px">${ring(66, 6, rgb(TONE.memory), '<span class="num pc" style="font-size:22px;font-weight:600"></span>')}<div style="text-align:center"><div class="t" style="font-size:12px;font-weight:600;color:${rgb(TONE.memory)}">Tout va bien</div><div class="t" style="font-size:10.500px;font-weight:500;color:rgba(255,255,255,.68);margin-top:1px">9,3 Go sur 16</div></div></div><div class="col" style="flex:1;gap:9px">${HEAVY.map(([n, v, , ic, c]) => `<div class="row hv" style="gap:9px"><div class="row" style="width:22px;height:22px;border-radius:6px;background:${c};justify-content:center">${icon(ic, 12)}</div><div style="flex:1"><div class="row t" style="justify-content:space-between;font-size:12px;font-weight:600"><span>${n}</span><span class="num" style="font-size:11.500px;font-weight:500;color:rgba(255,255,255,.75)">${v}</span></div><div style="position:relative;height:4px;border-radius:2px;background:rgba(255,255,255,.13);margin-top:4px"><div class="abs hb" style="left:0;top:0;height:4px;border-radius:2px;background:${rgb(TONE.memory, .9)}"></div></div></div></div>`).join('')}</div></div>`,
  (t, l, now) => { const k = outCubic((now - 56.05) / .9); setRing(l.q('.ring'), .58 * k); l.q('.pc').textContent = Math.round(58 * k); l.all('.hb').forEach((e, i) => e.style.width = HEAVY[i][2] * 100 * outCubic((now - 56.2 - i * .1) / .8) + '%'); l.all('.hv').forEach((e, i) => { const q = spring(now - 56.1 - i * .09, .45, .1); e.style.opacity = clamp(q); e.style.transform = `translateX(${14 * (1 - q)}px)`; }); });

// Ce qui se branche, ce qui ne va pas.
arrival(58, 59.5, { title: 'En charge', value: 'Chargeur 30 W', color: CHARGE, charger: true, level: .73 });
arrival(59.5, 61, { title: 'AirPods Pro', value: 'Connecté', ic: 'airpods', color: SKY, level: .78 });
arrival(61, 62.5, { title: 'Photos de vacances', value: '12 Go libres', ic: 'drive', color: VIOLET });
arrival(62.5, 64.5, { title: 'Maison', value: 'Privé, très rapide', color: [.40, .80, 1], net: 624 });
arrival(64.5, 66.5, { title: 'Le Mac chauffe', value: '97 °C, surtout Montage', ic: 'thermo', color: HOT, action: 'Quitter', press: 65.95 });
arrival(66.5, 68, { title: 'Son trop fort', value: '90 %, pensez à vos oreilles', ic: 'ear', color: AMBER, action: 'Baisser', press: 67.6 });

// Claude Code.
const SESSIONS = [['Refonte du site', 'travaille depuis 4 min', '1,2 Go', '1,8 W', .38, .39], ['Moteur du jeu', 'travaille depuis 25 min', '3,2 Go', '4,6 W', 1, 1], ['Notes de version', 'attend votre réponse', '412 Mo', '0,05 W', .13, .05]];
layer(68.03, 73.95, 'sessions', `<div class="abs row" style="left:24px;right:26px;top:32px;height:54px;gap:11px"><div class="num" style="font-size:34px;font-weight:600">3</div><div><div class="t" style="font-size:14px;font-weight:600">Claude ouverts</div><div class="t su" style="font-size:11.500px;font-weight:500;color:rgba(255,255,255,.68);margin-top:1px"></div></div>${[['4,8 Go', 'mémoire', 62], ['6,4 W', 'énergie', 52]].map(([v, n, w], i) => `<div style="width:${w}px;text-align:right;${i ? '' : 'margin-left:auto'}"><div class="num" style="font-size:14px;font-weight:600">${v}</div><div class="t" style="font-size:10.500px;font-weight:500;color:rgba(255,255,255,.6);margin-top:1px">${n}</div></div>`).join('')}</div>
  <div class="abs col" style="left:14px;right:14px;top:86px;gap:4px">${SESSIONS.map(([n, s, m, w]) => `<div class="row ss" style="height:42px;padding:0 12px 0 9px;gap:10px;border-radius:15px;background:rgba(255,255,255,.12)"><div class="row sp" style="width:22px;justify-content:center"></div><div style="flex:1"><div class="t" style="font-size:13px;font-weight:600">${n}</div><div class="t sx" style="font-size:11px;font-weight:500;color:${rgb(TONE.claude)};margin-top:1px">${s}</div></div>${[[m, 'rgba(255,255,255,.75)', 62, 'gm'], [w, rgb(TONE.claude), 52, 'gw']].map(([v, c, wd, k]) => `<div class="col" style="width:${wd}px;align-items:flex-end;gap:4px"><div class="num" style="font-size:12px;font-weight:600;color:rgba(255,255,255,.92)">${v}</div><div style="position:relative;width:42px;height:3px;border-radius:2px;background:rgba(255,255,255,.16)"><div class="abs ${k}" style="left:0;top:0;height:3px;border-radius:2px;background:${c}"></div></div></div>`).join('')}</div>`).join('')}</div>`,
  (t, l, now) => { const ask = now >= 71.5; l.q('.su').textContent = ask ? '2 travaillent, 1 attend' : '3 travaillent'; l.all('.sp').forEach((e, i) => { const q = i === 2 && ask, k = q ? 'q' : 'a'; if (e.dataset.k !== k) { e.dataset.k = k; e.innerHTML = q ? icon('question', 18, '#ffd60a') : icon('asterisk', 17, rgb(TONE.claude)); } e.firstChild.style.transform = q ? `scale(${mix(.4, 1, spring(now - 71.5, .5, .5))})` : `rotate(${-now * 72 - i * 20}deg)`; });
    l.all('.sx')[2].textContent = ask ? 'attend votre réponse' : 'travaille depuis 2 min'; l.all('.ss').forEach((e, i) => { const q = spring(now - 68.12 - i * .125, .5, .22), f = i === 2 && ask ? 1 - ease(now, 71.5, 72.6) : 0; e.style.opacity = clamp(q * 1.2); e.style.transform = `translateY(${18 * (1 - q)}px)`; e.style.background = `rgba(255,255,255,${.12 + .16 * f})`; }); for (const [c, j] of [['.gm', 4], ['.gw', 5]]) l.all(c).forEach((e, i) => e.style.width = Math.max(.07, SESSIONS[i][j] * outCubic((now - 68.4 - i * .12) / .8)) * 100 + '%'); });

// ───────────── Les mots ─────────────
const words = [];
function say(from, to, text, { y = 868, size = 82, color, weight, step = .055, blur = 16, rise = 34, spacing, out = .3, onScreen, drift = 0 } = {}) {
  const el = document.createElement('div'); el.className = 'cap'; el.style.cssText = `top:${y}px;font-size:${size}px;transform:translateY(-50%);${weight ? `font-weight:${weight};` : ''}${spacing ? `letter-spacing:${spacing}em;` : ''}`;
  el.innerHTML = text.split('\n').map(line => line.split(' ').map((w, i, a) => `<span class="w"${color ? ` style="color:${color}"` : ''}>${w}${i < a.length - 1 ? ' ' : ''}</span>`).join('')).join('<br>');
  if (onScreen) { el.style.cssText += ';left:-735px;width:1470px;position:absolute !important'; $('#free').append(el); } else $('#text').append(el);
  words.push({ from, to, drift, el, w: [...el.querySelectorAll('.w')], step, blur, rise, out });
}
function drawWords(t) {
  for (const s of words) {
    const on = t >= s.from && t < s.to + s.out; s.el.style.display = on ? 'block' : 'none'; if (!on) continue;
    const z = inCubic((t - s.to) / s.out); if (s.drift) { s.el.style.willChange = 'transform'; s.el.style.transform = `translateY(-50%) scale(${(1 + s.drift * (t - s.from) + (s.drift ? .10 * Math.exp(-(t - s.from) * 7) : 0)).toFixed(5)})`; }
    s.w.forEach((w, i) => { const k = 1 - Math.pow(1 - clamp((t - s.from - i * s.step) / .62), 4), b = (1 - k) * s.blur + z * 12; w.style.opacity = clamp(k * 1.15) * (1 - z); w.style.filter = b > .06 ? `blur(${b.toFixed(2)}px)` : 'none'; w.style.transform = `translateY(${((1 - k) * s.rise - z * 14).toFixed(2)}px)`; });
  }
}
// Le nom s'écrit d'un trait sur l'écran du MacBook.
const title = document.createElement('div'); title.className = 'abs'; title.style.cssText = 'left:-735px;width:1470px;top:362px;display:none'; title.innerHTML = `<div style="display:flex;justify-content:center">${logotype(114)}</div>`; $('#free').append(title);
function drawTitle(t) {
  const on = t >= 8.3 && t < 11.45; title.style.display = on ? 'block' : 'none'; if (!on) return;
  const z = inCubic((t - 11.15) / .3); writeLogo(title.querySelector('svg'), t - 8.35, { each: .06, last: .85 }); title.style.opacity = 1 - z; title.style.filter = `${z > .01 ? `blur(${z * 12}px) ` : ''}drop-shadow(0 6px 26px rgba(20,10,60,.28))`;
}
cue(8.4, 'write');
const soft = c => rgb(c.map(v => mix(v, 1, .12)));
say(1.0, 3.1, 'Une encoche.', { y: 800, size: 92, step: .12, rise: 18, blur: 20 }); say(3.4, 5.5, 'Elle ne sert à rien.', { y: 800, size: 92, step: .1, rise: 18, blur: 20 }); say(5.9, 7.55, 'Enfin, jusqu’ici.', { y: 800, size: 92, step: .12, rise: 18, blur: 20 });
say(9.35, 11.15, 'Votre encoche prend vie.', { y: 648, size: 88, weight: 500, rise: 30, onScreen: true });
say(12.25, 14.35, 'La musique s’annonce.'); say(14.55, 16.35, 'Et donne sa couleur.'); say(17.35, 19.7, 'Tout se pilote d’ici.');
say(20.25, 21.75, 'Vos messages arrivent ici.'); say(22.2, 23.75, 'Les sites aussi.'); say(24.25, 25.7, 'Ou attendent que vous ayez fini.');
say(26.1, 27.1, 'Volume.'); say(27.35, 28.35, 'Luminosité.', { color: soft([1, .86, .46]) }); say(28.95, 30.85, 'Clavier.', { y: 470, size: 150, color: soft(TONE.ice), onScreen: true });
say(31.95, 33.7, 'Un doigt au bord.', { y: 640, size: 112, onScreen: true }); say(35.05, 36.75, 'Deux touches au coin.', { y: 868 }); say(37.3, 39.7, 'Chaque coin, votre raccourci.', { y: 900 });
say(40.35, 42.1, 'Déposez.', { y: 880 }); say(42.75, 45.2, 'Convertissez.', { y: 880 }); say(45.75, 47.6, 'Envoyez.', { y: 880 });
say(48.2, 49.75, 'Six outils. Zéro fenêtre.'); say(50.15, 51.8, 'Minuteur.', { color: soft(TONE.timer) }); say(52.15, 53.8, 'Chrono.', { color: soft(TONE.stopwatch) }); say(54.15, 55.8, 'Batteries.', { color: soft(TONE.batteries) }); say(56.15, 57.75, 'Mémoire.', { color: soft(TONE.memory) });
say(58.2, 62.2, 'Ce qui se branche se voit.'); say(62.65, 64.2, 'Le Wi-Fi se mesure.'); say(64.65, 67.75, 'Et quand ça chauffe, elle vous prévient.');
say(68.3, 73.7, 'Même vos sessions Claude Code.', { y: 930, size: 74 });
say(74.5, 75.95, 'Aucun compte.', { y: 540, size: 128, drift: .022 }); say(76.25, 77.7, 'Aucune statistique.', { y: 540, size: 128, drift: .022 }); say(78, 79.6, 'Aucune donnée collectée.', { y: 540, size: 128, drift: .022 });
say(88.0, 89.5, 'Quand il n’y a rien à dire,', { y: 800, size: 78, rise: 18 }); say(89.75, 91.5, 'elle disparaît.', { y: 800, size: 78, rise: 18 });
[1.0, 3.4, 5.9].forEach((t, i) => cue(t, 'breath', { p: i })); [74.5, 76.25, 78].forEach((t, i) => cue(t, 'word', { p: i }));

// ───────────── Le tableau final ─────────────
const B0 = 80, GX = 60, GY = 60, GAP = 20, CW = (W - 2 * GX - 5 * GAP) / 6, CH = (H - 2 * GY - 3 * GAP) / 4, tiles = [];
function tile(when, c, r, cw, ch, name, tone, html, update) {
  const el = document.createElement('div'), x = GX + c * (CW + GAP), y = GY + r * (CH + GAP), w = cw * CW + (cw - 1) * GAP, h = ch * CH + (ch - 1) * GAP;
  el.className = 'tile'; el.style.cssText = `left:${x}px;top:${y}px;width:${w}px;height:${h}px;background:radial-gradient(120% 130% at 50% 0%, ${rgb(tone.map(v => v * .30))}, #0c0c0f 72%)`; el.innerHTML = `<div class="in">${html}</div>${name ? `<div class="name">${name}</div>` : ''}`; $('#bento').append(el);
  tiles.push({ when: B0 + when, el, update, q: s => el.querySelector(s), all: s => [...el.querySelectorAll(s)] }); cue(B0 + when, 'tile', { p: tiles.length - 1 });
}
const z = (k, html, style = '') => `<div class="abs" style="zoom:${k};${style}">${html}</div>`, center = html => `<div class="abs row" style="left:0;right:0;top:0;bottom:44px;justify-content:center">${html}</div>`;
const RIV = rgb(brightOf(COVERS[0].rgb));
tile(0, 2, 1, 2, 2, '', [.55, .40, .85], `<div class="abs col" style="inset:0;align-items:center;justify-content:center;gap:20px"><img src="${logo}" style="width:210px;height:210px">${logotype(38)}</div>`, (t, l) => { l.q('img').style.transform = `scale(${mix(.7, 1, spring(t, .7, .35))})`; });
tile(.5, 0, 0, 2, 2, 'Musique et vidéo', COVERS[0].rgb, `<div class="abs" style="left:28px;top:28px;width:284px;height:284px;border-radius:62px;overflow:hidden;box-shadow:0 14px 40px rgba(0,0,0,.4)">${coverSvg(0).replaceAll('g1', 'g1b')}</div><div class="abs" style="right:44px;top:112px">${waveHtml(156, 116, RIV)}</div><div class="abs" style="left:28px;right:28px;top:352px;height:10px;border-radius:5px;background:rgba(255,255,255,.18)"><div class="f" style="height:10px;border-radius:5px;background:${RIV}"></div></div>`, (t, l, now) => { drawWave(l.q('.wave'), now); l.q('.f').style.width = 38 + t * 2.2 + '%'; });
tile(.75, 4, 0, 2, 1, 'Volume, luminosité, clavier', [.55, .55, .62], `<div class="abs col" style="left:28px;right:28px;top:32px;gap:17px">${[[speaker(27), '#fff', .7], [icon('sun', 29, '#ffdb75'), '#ffdb75', .88], [icon('keylight', 29, '#99e0ff'), '#99e0ff', .5]].map(([i, c]) => `<div class="row" style="gap:18px"><div class="row" style="width:36px;justify-content:center">${i}</div><div style="flex:1;height:11px;border-radius:6px;background:rgba(255,255,255,.16)"><div class="f" style="height:11px;border-radius:6px;background:${c}"></div></div></div>`).join('')}</div>`, (t, l) => l.all('.f').forEach((e, i) => e.style.width = [70, 88, 52][i] * spring(t - .1 - i * .1, .7, .15) + '%'));
tile(1, 2, 0, 2, 1, 'Notifications', [.30, .80, .40], `<div class="abs row" style="left:28px;top:32px;gap:22px"><div style="zoom:2">${bubble.replaceAll('gm', 'gmb')}</div><div><div style="font-size:29px;font-weight:600;letter-spacing:-.02em">Camille</div><div style="font-size:24px;font-weight:500;color:rgba(255,255,255,.75);letter-spacing:-.02em;margin-top:5px">Tu viens ce soir ?</div></div></div>`, (t, l) => { l.q('svg').style.transform = `scale(${mix(.4, 1, spring(t, .55, .4))})`; });
tile(1.25, 0, 2, 2, 1, 'Fichiers', [.95, .45, .50], `<div class="abs row" style="left:28px;top:30px;gap:16px"><div style="font-family:'Inter Display';font-weight:600;font-size:92px;letter-spacing:-.05em;line-height:1" class="n num"></div><div style="font-size:28px;font-weight:600;letter-spacing:-.02em;line-height:1.200;color:rgba(255,255,255,.75)">formats,<br>sur le Mac</div></div><div class="abs row" style="right:28px;bottom:24px;gap:9px">${['HEIC', 'PDF', 'MP4', 'ZIP'].map(f => `<div style="font-size:18px;font-weight:600;padding:7px 13px;border-radius:20px;background:rgba(255,255,255,.14)">${f}</div>`).join('')}</div>`, (t, l) => { l.q('.n').textContent = Math.round(21 * outCubic(t / .8)); });
tile(1.5, 4, 1, 2, 1, 'Raccourcis du trackpad', TONE.shortcuts, `<div class="abs" style="left:28px;right:28px;top:28px;height:112px;border-radius:24px;background:rgba(255,255,255,.08);box-shadow:inset 0 0 0 1.500px rgba(255,255,255,.2)">${[['mission', TONE.blue, 'left:12px;top:12px'], ['capture', TONE.yellow, 'right:12px;top:12px'], ['desktop', TONE.blue, 'left:12px;bottom:12px'], ['apps', TONE.blue, 'right:12px;bottom:12px']].map(([i, c, p]) => `<div class="abs row k" style="${p};width:62px;height:39px;border-radius:13px;background:${rgb(c, .2)};justify-content:center">${icon(i, 23, rgb(c))}</div>`).join('')}<div class="abs fg" style="width:44px;height:44px;border-radius:50%;background:radial-gradient(#fff 20%,rgba(255,255,255,.25) 60%,transparent 72%)"></div></div>`, (t, l) => { const a = t * 1.5, i = Math.floor(a) % 4, P = [[43, 31], [494, 31], [494, 81], [43, 81]], p = P[i], q = P[(i + 1) % 4], k = inOut((a % 1) * 1.8); const f = l.q('.fg'); f.style.left = mix(p[0], q[0], k) - 22 + 'px'; f.style.top = mix(p[1], q[1], k) - 22 + 'px'; });
tile(2, 0, 3, 1, 1, 'Minuteur', TONE.timer, center(`<div style="zoom:2.300">${ring(48, 5, rgb(TONE.timer), icon('timer', 23, rgb(TONE.timer)))}</div>`), (t, l) => setRing(l.q('.ring'), 1 - ease(t, .1, 5) * .6));
tile(2.25, 1, 3, 1, 1, 'Chrono', TONE.stopwatch, center('<div class="num" style="font-size:58px;font-weight:500"><span class="m"></span><span class="c" style="font-size:33px;color:' + rgb(TONE.stopwatch) + '"></span></div>'), (t, l) => { const [m, c] = hundredths(83.4 + t); l.q('.m').textContent = m; l.q('.c').textContent = c; });
tile(2.5, 2, 3, 1, 1, 'Batteries', TONE.batteries, center(`<div class="row" style="zoom:1.750;gap:9px">${[['laptop', .64, TONE.batteries], ['airpods', .78, TONE.batteries], ['mouse', .12, RED]].map(([i, , c]) => ring(42, 4, rgb(c), icon(i, 19, '#fff'))).join('')}</div>`), (t, l) => l.all('.ring').forEach((e, i) => setRing(e, [.64, .78, .12][i] * outCubic((t - i * .1) / .8))));
tile(2.75, 3, 3, 1, 1, 'Mémoire', TONE.memory, center(`<div style="zoom:1.900">${ring(58, 5.5, rgb(TONE.memory), '<span class="num v" style="font-size:20px;font-weight:600"></span>')}</div>`), (t, l) => { const k = outCubic(t / .8); setRing(l.q('.ring'), .58 * k); l.q('.v').textContent = Math.round(58 * k); });
tile(3, 4, 2, 1, 1, 'Wi-Fi', [.40, .80, 1], center(`<div style="text-align:center;color:#66ccff"><span class="num v" style="font-size:68px;font-weight:600;letter-spacing:-.04em"></span><span style="font-size:26px;font-weight:600;margin-left:6px">Mb/s</span></div>`), (t, l) => { l.q('.v').textContent = Math.round(624 * outCubic(t / 1)); });
tile(3.25, 5, 2, 1, 1, 'Alertes', HOT, center(`<div class="row a" style="width:108px;height:108px;border-radius:50%;background:${rgb(HOT, .30)};justify-content:center">${icon('thermo', 60)}</div>`), (t, l) => { l.q('.a').style.boxShadow = `0 0 ${50 + 26 * Math.sin(t * 6.28)}px ${rgb(HOT, .55)}`; });
tile(3.5, 4, 3, 1, 1, 'Concentration', TONE.focus, center(`<div class="mo">${icon('moon', 92, rgb(TONE.focus))}</div>`), (t, l) => { l.q('.mo').style.transform = `rotate(${mix(-40, 0, spring(t, .8, .3))}deg)`; });
tile(3.75, 5, 3, 1, 1, 'Claude Code', TONE.claude, center(`<div class="row" style="gap:16px"><div class="st">${icon('asterisk', 84, rgb(TONE.claude))}</div><div class="num" style="font-size:80px;font-weight:600">3</div></div>`), (t, l) => { l.q('.st').style.transform = `rotate(${-t * 90}deg)`; });
function drawBento(t) {
  const on = t >= B0 && t < 87.45, root = $('#bento'); root.style.display = on ? 'block' : 'none'; if (!on) return;
  const out = inCubic((t - 86.75) / .6); root.style.transform = `scale(${mix(1.055, 1.0, outCubic((t - B0) / 5)) * (1 + .012 * ease(t, 84, 87)) * (1 - .07 * out)})`; root.style.opacity = 1 - out; root.style.filter = out > .01 ? `blur(${out * 14}px)` : 'none';
  for (const l of tiles) { const d = t - l.when, k = spring(d, .55, .30); l.el.style.display = d > 0 ? 'block' : 'none'; if (d <= 0) continue; l.el.style.opacity = clamp(d / .12); l.el.style.transform = `scale(${mix(.72, 1, k)})`; l.update?.(d, l, t); }
}

// ───────────── La signature ─────────────
const sign = document.createElement('div'); sign.className = 'abs'; sign.style.cssText = 'position:absolute;inset:0'; $('#text').append(sign);
sign.innerHTML = `<img src="${logo}" style="position:absolute;left:${W / 2 - 100}px;top:182px;width:200px;height:200px"><div class="n" style="position:absolute;left:0;right:0;top:432px;display:flex;justify-content:center">${logotype(92, { light: ['#4aa3ff', '#8a6bff', '#ff5fa2', '#ff9a5a', '#ffd27a'] })}</div><div class="cap g" style="top:622px;font-size:46px;font-weight:500;letter-spacing:-.025em;color:rgba(255,255,255,.82)">Gratuite. Code ouvert.</div><div class="cap u" style="top:744px;font-size:34px;font-weight:500;letter-spacing:-.015em;color:#8fb8ff">github.com/Nintai08/AeroNotch</div><div class="cap m" style="top:958px;font-size:19px;font-weight:400;font-family:Inter;letter-spacing:-.005em;line-height:1.500;color:rgba(255,255,255,.42)">MacBook avec encoche, puce Apple, macOS 26 ou plus récent. Images recréées d’après l’app, séquences accélérées.<br>Projet indépendant, sans lien avec Apple ni Anthropic.</div>`;
cue(92, 'final'); cue(92.1, 'write');
function drawSign(t) {
  sign.style.display = t >= 92 ? 'block' : 'none'; if (t < 92) return; sign.style.willChange = 'transform'; sign.style.transform = `scale(${(1 + .005 * (t - 92)).toFixed(5)})`; const img = sign.querySelector('img'), k = spring(t - 92, .8, .28); img.style.transform = `scale(${mix(.55, 1, k) * (1 + .012 * (t - 92) / 6)})`; img.style.opacity = clamp((t - 92) / .18);
  writeLogo(sign.querySelector('.logotype'), t - 92.05, { each: .06, last: .8, late: .2 });
  for (const [q, at] of [['.g', 93.1], ['.u', 93.55], ['.m', 94.1]]) { const e = sign.querySelector(q), v = 1 - Math.pow(1 - clamp((t - at) / .8), 4); e.style.opacity = v; e.style.filter = v < .995 ? `blur(${(1 - v) * 14}px)` : 'none'; e.style.transform = `translateY(${(1 - v) * 22}px)`; }
}

// ───────────── L'image à l'instant t ─────────────
const world = new World($('#gl'));
const veil = new Track(1).to(.15, 0, 1.6, 0), sweep = t => ease(t, .2, 2.2) * (1 - ease(t, 7.2, 7.9)) + ease(t, 90.2, 91.2) * (1 - ease(t, 91.5, 92));
// Les coupes fouettées [temps, sens] et les petits coups de zoom sur la musique [temps, force].
const WHIPS = [[32, 1], [40, -1], [60, 1], [64, -1], [76, 1], [88, -1], [98, 1], [104, 1]], PUNCHES = [[20, .05], [22, .035], [24, .035], [27, .03], [30, .025], [35, .035], [37, .035], [42, .035], [56, .22], [61, .02], [62, .02], [63, .02], [67, .035], [70, .02], [72, .035], [74, .03], [80, .035], [82, .035], [84, .035], [86, .035], [91, .035], [93, .035], [95, .035], [101, .04], [108, .03]];
WHIPS.forEach(([b, way]) => CUES.push({ T: b * BEAT, name: 'whip', p: way }));
function view(T) {
  const v = { ...viewAt(scene(T)) };
  for (const [b, way] of WHIPS) { const d = T - b * BEAT, k = d < 0 ? -Math.pow(clamp((d + .15) / .15), 2.4) : d < .7 ? Math.exp(-d * 12.5) : 0; if (d > -.15 && k) { v.x -= way * k * 350; v.yaw += way * k * .20; v.s *= 1 + .10 * Math.abs(k); } }
  for (const [b, a] of PUNCHES) { const d = T - b * BEAT; if (d >= 0 && d < .8) v.s *= 1 + a * Math.exp(-d * 8.5); }
  return v;
}
/// De combien l'image bouge pendant que l'obturateur est ouvert, en points : au-delà de quelques-uns, filmer.js floute.
const CUTS = [34.001, 34.751, 37.001, 48.001, 58.001, 68.001, 74.25, 87.3, 87.4, 92].map(played).concat([...WHIPS, ...PUNCHES].map(([b]) => b * BEAT));
// L'obturateur se ferme juste avant une coupe : deux plans ne se mélangent jamais. Rend [mouvement, durée d'ouverture].
function motion(T, open) {
  const t = scene(T), cut = Math.min(...CUTS.filter(c => c > T)); if (cut < T + open) open = Math.max(0, cut - T - 1e-5); if (isBlack(t)) return [0, open];
  const a = view(T), b = view(T + open);
  const p = pointerAt(t), q = pointerAt(scene(T + open)), hand = p && q && pathAt(t) === pathAt(scene(T + open)) ? Math.hypot(q[0] - p[0], q[1] - p[1]) * a.s : 0;
  return [hand + Math.hypot((b.x - a.x) * a.s, (b.y - a.y) * a.s) + Math.abs(b.yaw - a.yaw) * 420 + Math.abs(b.pitch - a.pitch) * 420 + Math.abs(Math.log(b.s / a.s)) * 700, open];
}
const isBlack = t => (t >= 74.25 && t < 87.3) || t >= 92;
function seek(T) {
  const t = scene(T), v = view(T), black = isBlack(t), c = camera(v, W, H), [w, h, r] = boxTrack.at(t), f = faceAt(t);
  const gl = $('#gl'), ui = $('#ui'); gl.style.display = ui.style.display = black ? 'none' : 'block';
  if (!black) {
    const px = gl.width / W, p = palette.at(t), g = arrivalLight(t);
    world.draw({ R: [gl.width, gl.height], C: c.C, X: c.X, Y: c.Y, Z: c.Z, F: c.F * px, T: t, tilt: c.tilt, 'P[0]': Array.from({ length: 7 }, (_, i) => p.slice(i * 3, i * 3 + 3)), bright: Math.max(0, bright.at(t)), dusk: clamp(dusk.at(t)), wz: zoomWall.at(t), aura: v.s < 1.6 ? 1 : 0, sweep: sweep(t),
      box: [w, h, r, 0], glassOn: clamp(glassTrack.at(t)), small: SMALL.includes(f) ? 1 : 0, dense: DENSE.includes(f) ? 1 : 0, tint: tintTrack.at(t).map(x => Math.max(0, x)), ...g, finger: fingerAt(t), keys: Math.max(0, keyLight.at(t)), deckOn: v.s < 2.4 ? 1 : 0, ...gestureAt(t) });
    ui.style.transform = c.css(1);
    $('#clip').style.cssText = `left:${-w / 2}px;width:${w}px;height:${Math.max(h, 0)}px;border-radius:0 0 ${r}px ${r}px`;
    drawLayers(t); drawCover(t); drawPointer(t);
  }
  drawWords(t); drawTitle(t); drawBento(t); drawSign(t);
  // Les coupes : un souffle de noir à l'entrée et à la sortie des grands moments.
  $('#veil').style.opacity = Math.max(clamp(veil.at(t)), ease(t, 73.95, 74.25) * (t < 75 ? 1 : 0), t > 87 && t < 88 ? 1 - ease(t, 87.35, 87.9) : 0, t < 92 ? ease(t, 91.6, 92) : 0); $('#veil').style.display = +$('#veil').style.opacity > .002 && !(t >= 74.25 && t < 87.3) && t < 92 ? 'block' : 'none';
  $('#text').style.opacity = 1 - ease(t, 97.1, 97.95);
}
function ready(scale) { const c = $('#gl'); c.width = Math.round(W * scale); c.height = Math.round(H * scale); return Promise.all([document.fonts.ready, ...[...document.images].map(i => i.decode())]).then(() => { seek(20.5); seek(0); return { duration: DURATION, cues: CUES.map(({ T, t, ...c }) => ({ t: +(T ?? played(t)).toFixed(3), ...c })).sort((a, b) => a.t - b.t) }; }); }
