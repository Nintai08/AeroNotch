// L'encoche : les mêmes tailles, couleurs, textes et ressorts que l'app (IslandView, Pages, ToolPages, Arrival, ClaudePage).
const NOTCH = 179, BAR = 32, $ = s => document.querySelector(s);
const clamp = (x, a = 0, b = 1) => Math.min(b, Math.max(a, x)), mix = (a, b, k) => a + (b - a) * k;
const ease = (t, a, b) => { const x = clamp((t - a) / (b - a)); return x * x * (3 - 2 * x); };
const outCubic = x => 1 - Math.pow(1 - clamp(x), 3), inCubic = x => Math.pow(clamp(x), 3), inOut = x => { x = clamp(x); return x < .5 ? 4 * x * x * x : 1 - Math.pow(-2 * x + 2, 3) / 2; };
const bell = (t, a, b) => { const x = clamp((t - a) / (b - a)); return Math.pow(Math.sin(Math.PI * x), 2); };
/// Le ressort de SwiftUI : .spring(duration:bounce:).
function spring(t, duration = .5, bounce = .26) {
  if (t <= 0) return 0;
  const w = 2 * Math.PI / duration, z = 1 - bounce;
  if (z >= 1) return 1 - Math.exp(-w * t) * (1 + w * t);
  const d = w * Math.sqrt(1 - z * z);
  return 1 - Math.exp(-z * w * t) * (Math.cos(d * t) + z * w / d * Math.sin(d * t));
}
/// Une valeur qui change de cible au fil du temps. Les ressorts s'ajoutent, comme dans l'app : jamais d'à-coup.
class Track {
  constructor(v) { this.keys = [[-1e9, v, .5, 0]]; }
  to(t, v, duration = .5, bounce = .26) { this.keys.push([t, v, duration, bounce]); return this; }
  at(t) { let v = this.keys[0][1]; const list = Array.isArray(v); if (list) v = [...v];
    for (let i = 1; i < this.keys.length; i++) { const [when, to, d, b] = this.keys[i], from = this.keys[i - 1][1]; if (t <= when) break; const k = spring(t - when, d, b); if (list) for (let j = 0; j < v.length; j++) v[j] += (to[j] - from[j]) * k; else v += (to - from) * k; }
    return v; }
}
const rgb = (c, a = 1) => `rgba(${c.map(v => Math.round(clamp(v) * 255)).join(',')},${a})`;
const hsb = ([r, g, b]) => { const hi = Math.max(r, g, b), lo = Math.min(r, g, b), d = hi - lo; if (d < 1e-4) return [0, 0, hi]; let h = hi === r ? (g - b) / d : hi === g ? 2 + (b - r) / d : 4 + (r - g) / d; h /= 6; return [h < 0 ? h + 1 : h, d / hi, hi]; };
const ofHsb = (h, s, v) => { const i = Math.floor(h * 6), f = h * 6 - i, p = v * (1 - s), q = v * (1 - f * s), t = v * (1 - (1 - f) * s); return [[v, t, p], [q, v, p], [p, v, t], [p, q, v], [t, p, v], [v, p, q]][i % 6]; };
const deep = c => { const [h, s, v] = hsb(c); return ofHsb(h, Math.min(1, s * 1.1), Math.min(v, .34)); }, brightOf = c => { const [h, s, v] = hsb(c); return ofHsb(h, Math.min(s, .62), Math.max(v, .95)); };
const glassTint = c => { const [h, s, v] = hsb(c); return ofHsb(h, s * .88, v); };

const TONE = { timer: [1, .66, .28], stopwatch: [.42, .90, .80], batteries: [.50, .90, .55], memory: [.48, .74, 1], focus: [.76, .67, 1], shortcuts: [.98, .56, .80], claude: [.93, .55, .42], white: [1, 1, 1], blue: [.45, .72, 1], yellow: [1, .84, .42], ice: [.60, .88, 1], green: [.50, .90, .55] };
const GLOW = { timer: [.32, .17, .04], stopwatch: [.03, .23, .20], batteries: [.06, .23, .10], memory: [.05, .16, .33], focus: [.19, .13, .36], shortcuts: [.28, .10, .21], claude: [.33, .16, .11], volume: [.12, .12, .14], brightness: [.30, .22, .07], keyboard: [.06, .20, .27], none: [.13, .13, .15] };
const BOX = { idle: [179, 32, 10], compact: [259, 34, 14], timing: [295, 34, 14], claude: [255, 34, 14], level: [303, 63, 21], announce: [372, 104, 30], notice: [330, 94, 28], alert: [388, 94, 28], message: [392, 116, 32], drop: [404, 144, 34], music: [404, 204, 34], files: [404, 194, 34], tools: [404, 118, 34], dial: [404, 170, 34], watch: [404, 120, 34], laps: [404, 154, 34], batteries: [404, 148, 34], memory: [404, 160, 34], focus: [404, 128, 34], shortcuts: [404, 208, 34], sessions: [404, 240, 34] };
const SMALL = ['idle', 'compact', 'timing', 'claude'], DENSE = ['announce', 'level', 'notice', 'alert', 'message'];

/// Les couches de l'interface. Chacune entre et sort comme dans l'app : un fondu, un peu de flou, une échelle de 0,94.
const layers = [];
function layer(from, to, box, html, update, { enter = 'page', host = '#mid', delay = 0 } = {}) {
  const el = document.createElement('div'), [w, h] = typeof box === 'string' ? BOX[box] : box;
  el.className = 'lay'; el.style.cssText = `left:${-w / 2}px;width:${w}px;height:${h}px;display:none`; el.innerHTML = html;
  $(host).append(el);
  layers.push({ from: from + delay, to, el, update, enter, q: s => el.querySelector(s), all: s => [...el.querySelectorAll(s)] });
  return layers.at(-1);
}
function drawLayers(t) {
  for (const l of layers) {
    const on = t >= l.from && t < l.to + .24;
    l.el.style.display = on ? 'block' : 'none';
    if (!on) continue;
    const a = l.enter === 'none' ? 1 : clamp(spring(t - l.from, .42, 0)), z = 1 - ease(t, l.to, l.to + .2);
    l.el.style.opacity = a * z;
    if (l.enter !== 'none') {
      const blur = (1 - a) * 7 + (1 - z) * 6;
      l.el.style.filter = blur > .05 ? `blur(${blur.toFixed(2)}px)` : 'none';
      l.el.style.transform = l.enter === 'page' ? `scale(${mix(.94, 1, spring(t - l.from, .42, .18))})` : 'none';
    }
    l.update?.(t - l.from, l, t);
  }
}

const ring = (size, width, color, icon_ = '', id = 'ring') => { const r = (size - width) / 2, c = 2 * Math.PI * r; return `<div style="position:relative;width:${size}px;height:${size}px;flex:none"><svg width="${size}" height="${size}" style="position:absolute;left:0;top:0;overflow:visible"><circle cx="${size / 2}" cy="${size / 2}" r="${r}" fill="none" stroke="rgba(255,255,255,.2)" stroke-width="${width}"/><circle class="${id}" data-c="${c}" cx="${size / 2}" cy="${size / 2}" r="${r}" fill="none" stroke="${color}" stroke-width="${width}" stroke-linecap="round" stroke-dasharray="0 ${c}" transform="rotate(-90 ${size / 2} ${size / 2})"/></svg><div class="abs row" style="inset:0;justify-content:center">${icon_}</div></div>`; };
const setRing = (el, part) => { const c = +el.dataset.c; el.setAttribute('stroke-dasharray', `${Math.max(.01, c * clamp(part))} ${c}`); };
const clock = s => { s = Math.max(0, Math.floor(s)); const h = Math.floor(s / 3600), m = Math.floor(s / 60) % 60, x = String(s % 60).padStart(2, '0'); return h ? `${h}:${String(m).padStart(2, '0')}:${x}` : `${m}:${x}`; };
const pill = (text, ic, strong, cls = '') => `<div class="pill ${strong ? 'strong' : ''} ${cls}">${ic ? icon(ic, 14) : ''}${text}</div>`;
const tap = (ic, side, size, veil = true, cls = '', bg) => `<div class="tap ${cls}" style="width:${side}px;height:${side}px;${bg ? `background:${bg}` : veil ? '' : 'background:none'}">${icon(ic, size)}</div>`;
const press = (el, t, at) => { if (el) el.style.transform = `scale(${1 - .14 * ease(t, at - .07, at) * (1 - spring(t - at, .28, .45))})`; };

// Les barres du son.
const SHAPES = [[.30, .75, .45, .90, .30], [.55, .95, .40, .70, .55], [.90, .45, 1, .55, .90], [.45, .85, .60, .95, .45], [.35, .60, .30, .80, .35]], TIMES = [1.05, .86, .97, .79, 1.13];
const waveHtml = (w, h, color) => `<div class="wave" style="position:relative;width:${w}px;height:${h}px">${SHAPES.map((_, i) => `<div class="abs bar" style="left:${w / 9 * i * 2}px;top:0;width:${w / 9}px;height:${h}px;border-radius:${w / 18}px;background:${color}"></div>`).join('')}</div>`;
const drawWave = (el, t, on = 1) => el.querySelectorAll('.bar').forEach((b, i) => { const x = ((t / TIMES[i]) % 1 + 1) % 1 * 4, k = Math.floor(x), f = (1 - Math.cos(Math.PI * (x - k))) / 2, v = mix(SHAPES[i][k], SHAPES[i][k + 1], f), h = parseFloat(b.parentNode.style.height), s = mix(.2, v, on) * h; b.style.height = s + 'px'; b.style.top = (h - s) / 2 + 'px'; });

// Trois pochettes inventées. La première est celle des images de la documentation.
const COVERS = [
  { title: 'Dernières lueurs', artist: 'Les Rivages', rgb: [.93, .36, .47], length: 214, art: `<defs><linearGradient id="g1" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#542e75"/><stop offset=".5" stop-color="#ed5c78"/><stop offset="1" stop-color="#fca85c"/></linearGradient></defs><rect width="300" height="300" fill="url(#g1)"/><circle cx="150" cy="153" r="55" fill="#ffe6b3"/><path d="M0 182C90 138 200 230 300 194V300H0Z" fill="rgb(115,46,122)"/><path d="M0 218C90 264 200 168 300 230V300H0Z" fill="rgb(77,31,82)"/><path d="M0 254C90 210 200 302 300 266V300H0Z" fill="rgb(46,18,49)"/>` },
  { title: 'Pleine lune', artist: 'Ada Marée', rgb: [.20, .52, .98], length: 187, art: `<defs><linearGradient id="g2" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#07123f"/><stop offset=".62" stop-color="#1f6fe0"/><stop offset="1" stop-color="#7fd4ff"/></linearGradient></defs><rect width="300" height="300" fill="url(#g2)"/><circle cx="150" cy="112" r="50" fill="#eaf6ff"/><circle cx="168" cy="100" r="46" fill="#0f2f86" opacity=".92"/><path d="M0 200Q75 186 150 200T300 200V300H0Z" fill="#0b2a7a"/>${[0, 1, 2, 3, 4].map(i => `<rect x="${118 - i * 9}" y="${212 + i * 17}" width="${64 + i * 18}" height="5" rx="2.500" fill="#bfe6ff" opacity="${.85 - i * .15}"/>`).join('')}` },
  { title: 'Jardin d’hiver', artist: 'Petite Serre', rgb: [.22, .80, .48], length: 241, art: `<defs><linearGradient id="g3" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="#0d4f3c"/><stop offset="1" stop-color="#43d17c"/></linearGradient></defs><rect width="300" height="300" fill="url(#g3)"/><circle cx="150" cy="150" r="104" fill="#f6e9a8"/>${[0, 1, 2, 3, 4, 5].map(i => `<path d="M150 262C104 212 104 150 150 78C196 150 196 212 150 262Z" fill="${['#0c5a43', '#128a5c', '#1fae6b'][i % 3]}" opacity=".94" transform="rotate(${[-62, 62, -36, 36, -12, 12][i]} 150 262) scale(${i > 3 ? 1 : .96})"/>`).join('')}` }];
const coverSvg = i => `<svg viewBox="0 0 300 300" style="display:block;width:100%;height:100%" preserveAspectRatio="xMidYMid slice">${COVERS[i].art}</svg>`;

// Les pages du panneau ouvert.
const TAB_X = [30, 63, 96];
function tabs(from, to, active, claude = '3', { badge = false } = {}) {
  const l = layer(from, to, [404, 32], `<div class="abs on" style="top:4.500px;width:30px;height:23px;border-radius:12px;background:rgba(255,255,255,.17)"></div>` + ['play.circle', 'tray', 'grid'].map((n, i) => `<div class="abs tab" style="left:${TAB_X[i] - 2 - 7.200 + 0}px;top:8.800px">${icon(n, 14.400)}</div>`).join('')
    + `<div class="abs row claude" style="right:47px;top:4.500px;width:42px;height:23px;border-radius:12px;background:rgba(255,255,255,.1);justify-content:center;gap:5px;font-size:12px;font-weight:600"><span class="star">${icon('asterisk', 11.500, rgb(TONE.claude))}</span><span class="num">${claude}</span></div><div class="abs" style="right:20px;top:9px;opacity:.5">${icon('eye', 15)}</div>`,
    (t, l, now) => { const k = active.at(now); l.q('.on').style.left = mix(TAB_X[0], TAB_X[2], Math.min(k, 2) / 2) - 17 + 'px'; l.q('.on').style.opacity = clamp(3 - k); l.all('.tab').forEach((e, i) => e.style.opacity = mix(.5, 1, clamp(1 - Math.abs(k - i)))); l.q('.star').style.transform = `rotate(${-now * 72}deg)`; l.q('.claude').style.background = k > 2 ? rgb(TONE.claude, .1 + .28 * clamp(k - 2)) : 'rgba(255,255,255,.1)'; }, { enter: 'fade' });
  return l;
}
const names = (title, artist, size = 15) => `<div class="t" style="font-size:${size}px;font-weight:600;text-shadow:0 1px 3px rgba(0,0,0,.3)">${title}</div><div class="t" style="font-size:13px;font-weight:500;color:rgba(255,255,255,.72);margin-top:2.500px;text-shadow:0 1px 3px rgba(0,0,0,.3)">${artist}</div>`;

function levelLayer(from, to, kind, value) {
  const color = kind === 'brightness' ? [1, .86, .46] : kind === 'keyboard' ? [.60, .88, 1] : [1, 1, 1];
  return layer(from, to, 'level', `<div class="abs row" style="left:15px;top:32px;width:270px;height:26px;gap:11px"><div class="ic row" style="width:24px;justify-content:center">${kind === 'volume' ? speaker(17) : icon(kind === 'brightness' ? 'sun' : 'keylight', 18, rgb(color))}</div><div style="position:relative;flex:1;height:7px;border-radius:4px;background:rgba(255,255,255,.17)"><div class="abs glow" style="left:0;top:0;height:7px;border-radius:4px;background:${rgb(color, .75)};filter:blur(7px)"></div><div class="abs fill" style="left:0;top:0;height:7px;border-radius:4px;background:${rgb(color)}"></div></div><div class="num v" style="width:27px;text-align:right;font-size:13px;font-weight:600"></div></div>`,
    (t, l, now) => { const v = value.at(now); l.q('.fill').style.width = l.q('.glow').style.width = clamp(v) * 100 + '%'; l.q('.glow').style.opacity = .35 + .5 * v; l.q('.v').textContent = Math.round(clamp(v) * 100);
      if (kind === 'volume') l.all('[data-w]').forEach(e => e.style.opacity = v > +e.dataset.w / 3 ? 1 : .3); else l.q('.ic svg').style.transform = `scale(${.78 + .34 * v}) rotate(${kind === 'brightness' ? 120 * v : 0}deg)`; });
}

/// Un branchement ou une alerte. Une seule horloge conduit toute l'animation, comme dans Arrival.swift (2,1 s dans l'app, un peu moins ici).
const PLAYED = 1.75;
const springy = (t, a, b) => { const x = Math.max(0, (t - a) / (b - a)); return x >= 1.6 ? 1 : 1 - Math.exp(-5.2 * x) * Math.cos(7.5 * x); };
const arrivals = [];
function arrival(from, to, { title, value, ic, color, way = 'out', level, charger, net, action, press: pressed, check = true }) {
  const box = action || net ? 'alert' : 'notice', c = rgb(color);
  arrivals.push({ from, to, color, way: charger ? 'in' : way });
  const right = charger ? `<div class="num lev" style="font-size:23px;font-weight:600;color:${c}"></div>` : level != null ? `<div class="row side" style="gap:7px"><div class="num" style="font-size:15px;font-weight:600">${Math.round(level * 100)} %</div>${ring(17, 3, rgb([.36, .86, .48]))}</div>`
    : net ? `<div class="side" style="text-align:right"><div class="num" style="color:${c};font-weight:600;font-size:21px;line-height:1.100"><span class="mb"></span><span style="font-size:11.500px;opacity:.85;margin-left:3px">Mb/s</span></div><div class="num ping" style="font-size:11px;font-weight:500;color:rgba(255,255,255,.62);margin-top:1px">6 ms</div></div>` : action ? `<div class="act">${pill(action, '', true)}</div>` : '';
  const art = charger ? ring(46, 4.500, c, icon('bolt', 24, c, ''), 'chg') : `<div style="position:relative;width:46px;height:46px">${[0, 1, 2].map(() => `<div class="abs echo" style="inset:0;border-radius:50%;border:5px solid ${c}"></div>`).join('')}<div class="abs row" style="inset:0;border-radius:50%;background:${rgb(color, .30)};justify-content:center">${net ? wifi(25) : icon(ic, 26, '#fff')}</div></div>`;
  layer(from, to, box, `<div class="abs row" style="left:17px;right:${action ? 15 : 20}px;top:32px;height:58px;gap:13px"><div class="art" style="position:relative;width:46px;height:46px;flex:none">${art}${check && !charger && !action ? `<div class="abs ok row" style="right:-3px;bottom:-2px;width:18px;height:18px;border-radius:50%;background:#33bd61;justify-content:center">${icon('check', 11)}</div>` : ''}</div><div style="flex:1"><div class="t l1" style="font-size:14.500px;font-weight:600">${title}</div><div class="t l2 row" style="gap:4px;font-size:12.500px;font-weight:500;color:rgba(255,255,255,.72);margin-top:2px">${net ? icon('lock', 11.500, 'rgba(255,255,255,.72)') : ''}<span class="val">${value}</span></div></div>${right}</div>`,
    (s, l, now) => {
      const t = clamp(s / PLAYED), drop = springy(t, .05, .3), a = l.q('.art'); a.style.transform = `translateY(${-34 * (1 - drop)}px) scale(${.35 + .65 * drop})`; a.style.opacity = ease(t, .05, .17);
      for (const [q, at] of [['.l1', .17], ['.l2', .23]]) { const k = ease(t, at, at + .16), e = l.q(q); e.style.opacity = k; e.style.filter = k < .99 ? `blur(${5 * (1 - k)}px)` : 'none'; e.style.transform = `translateX(${-9 * (1 - k)}px)`; }
      l.all('.echo').forEach((e, i) => { const st = .2 + i * .12, w = ease(t, st, st + .5); e.style.opacity = .75 * (1 - w) * ease(t, st, st + .06); e.style.transform = `scale(${.8 + 1.9 * w})`; e.style.filter = `blur(${2.5 + 4 * w}px)`; });
      const ok = l.q('.ok'); if (ok) { ok.style.transform = `scale(${Math.max(.01, springy(t, .42, .62))})`; ok.style.opacity = ease(t, .42, .48); }
      if (charger) { const k = level * ease(t, .16, .6); setRing(l.q('.chg'), k); l.q('.lev').textContent = Math.round(k * 100) + ' %'; l.q('.lev').style.opacity = ease(t, .12, .3); l.q('.art .row svg').style.transform = `scale(${1 + .24 * bell(t, .52, .76)})`; }
      else if (level != null) setRing(l.q('.ring'), level * ease(t, .2, .6));
      if (level != null && !charger || net) l.q('.side').style.opacity = ease(t, .17, .33);
      if (net) { const k = ease(s, .35, 1.35); l.q('.mb').textContent = Math.round(net * (k + .04 * Math.sin(s * 23) * k * (1 - k) * 4)); l.q('.ping').style.opacity = ease(s, .3, .5); l.q('.val').textContent = s < 1.35 ? 'Test en cours…' : value; l.all('[data-w]').forEach(e => e.style.opacity = s > 1.35 || ((s - .25) * 2.7 % 1) > +e.dataset.w / 3.2 ? 1 : .3); if (ok) { ok.style.transform = `scale(${Math.max(.01, spring(s - 1.4, .4, .4))})`; ok.style.opacity = ease(s, 1.4, 1.5); } }
      if (action) { const k = ease(t, .3, .46), e = l.q('.act'); e.style.opacity = k; e.style.transform = `scale(${.8 + .2 * k})`; if (pressed) press(l.q('.pill'), now, pressed); }
    }, { enter: 'none' });
}
/// Ce que le décor doit éclairer pendant un branchement (vue Current).
function arrivalLight(now) {
  const a = arrivals.find(a => now >= a.from && now < a.to + .2); if (!a) return { lit: [0, 0, 0, 0], burst: [0, 0, 0, 0], burstCol: [0, 0, 0] };
  const t = (now - a.from) / PLAYED, inward = a.way === 'in', run = ease(t, .10, .56), u = run * 1.45, th = inward ? [Math.max(0, u - .45), Math.min(1, u)] : [1 - Math.min(1, u), 1 - Math.max(0, u - .45)];
  return { lit: [...th, ...th], burst: [(1 - ease(t, .5, .72)) * ease(t, .06, .12), bell(t, inward ? .42 : .06, inward ? .95 : .5), .35 + .55 * ease(t, .42, .95), 0], burstCol: a.color };
}
