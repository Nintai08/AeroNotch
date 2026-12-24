// Le nom « aero notch », dessiné d'un seul trait : chaque lettre est une encoche, retournée, couchée ou ouverte.
// Les coins suivent une courbe continue, comme ceux de l'écran, et non un arc de cercle.
const LOGO = { width: 118, radius: 48.5, weight: 19, gap: 47, space: 92, tension: .66 };
/// Les lettres, par la ligne qui passe au milieu du trait : hauteur 100, l'origine en haut à gauche.
function glyphs({ width: w, radius: r, weight, tension: k } = LOGO) {
  const e = weight / 2, c = r * (1 - k), n = v => +v.toFixed(2);
  // Un coin : on arrive en (x, y) après avoir tourné, en passant près de l'angle (ax, ay).
  const turn = (x0, y0, ax, ay, x, y) => `C${n(mix(ax, x0, 1 - k))} ${n(mix(ay, y0, 1 - k))} ${n(mix(ax, x, 1 - k))} ${n(mix(ay, y, 1 - k))} ${n(x)} ${n(y)}`;
  const TL = turn(r, 0, 0, 0, 0, r), BL = turn(0, 100 - r, 0, 100, r, 100), up = turn(0, r, 0, 0, r, 0), TR = turn(w - r, 0, w, 0, w, r), BR = turn(w - r, 100, w, 100, w, 100 - r), over = turn(w, r, w, 0, w - r, 0);
  const lip = w - 7, foot = 100 + e, rw = 66, tx = 0, tr = 40;
  return {
    a: { w, d: [`M${w} ${foot}L${w} ${r}${over}L${r} 0${TL}L0 ${100 - r}${BL}L${w} 100`] },
    e: { w, d: [`M0 51L${w} 51L${w} ${r}${over}L${r} 0${TL}L0 ${100 - r}${BL}L${lip} 100`] },
    r: { w: rw, d: [`M0 ${foot}L0 ${r}${up}L${rw + 2} 0`] },
    o: { w, d: [`M${w / 2} 0L${r} 0${TL}L0 ${100 - r}${BL}L${w - r} 100${BR}L${w} ${r}${over}Z`] },
    n: { w, d: [`M0 ${foot}L0 ${r}${up}L${w - r} 0${TR}L${w} ${foot}`] },
    t: { w: 62, d: [`M${tx} -40L${tx} ${100 - tr}${turn(tx, 100 - tr, tx, 100, tx + tr, 100)}L62 100`, `M${tx - 24} 0L58 0`], left: 24 },
    c: { w: w - 6, d: [`M${lip} 0L${r} 0${TL}L0 ${100 - r}${BL}L${lip} 100`] },
    h: { w, d: [`M0 -44L0 ${foot}`, `M0 ${foot}L0 ${r}${up}L${w - r} 0${TR}L${w} ${foot}`] },
  };
}
/// Le logotype en SVG, à la hauteur demandée (celle des petites lettres).
function logotype(size, { color = '#fff', style = '', opt = LOGO, light } = {}) {
  const G = glyphs(opt), e = opt.weight / 2; let x = e, i = 0; const letters = [];
  for (const ch of 'aero notch') {
    if (ch === ' ') { x += opt.space - opt.gap; continue; }
    const g = G[ch]; x += (g.left ?? 0) * .55;
    letters.push(g.d.map((d, j) => `<path data-i="${i}" data-j="${j}" pathLength="1" d="${d.replace(/(-?[\d.]+) (-?[\d.]+)/g, (_, a, b) => `${(+a + x).toFixed(2)} ${b}`)}"/>`).join('')); x += g.w + opt.gap * (ch === 'r' || ch === 't' ? .72 : 1); i++;
  }
  const width = x - opt.gap + e, top = -44 - 2, high = 100 + e + 2 - top, u = size / (100 + opt.weight);
  return `<svg class="logotype" viewBox="0 ${top} ${width.toFixed(1)} ${high.toFixed(1)}" width="${(width * u).toFixed(1)}" height="${(high * u).toFixed(1)}" fill="none" stroke="${color}" stroke-width="${opt.weight}" stroke-linejoin="miter" style="display:block;overflow:visible;${style}">${light ? `<defs><linearGradient id="encre${size}" gradientUnits="userSpaceOnUse" x1="0" x2="${width.toFixed(0)}" y1="0" y2="60">${light.map((c, k) => `<stop offset="${k / (light.length - 1)}" stop-color="${c}"/>`).join('')}</linearGradient></defs><g class="lueur" stroke="url(#encre${size})" style="filter:blur(9px)">${letters.join('')}</g><g class="encre" stroke="url(#encre${size})">${letters.join('')}</g>` : ''}<g class="trait">${letters.join('')}</g></svg>`;
}
/// Le nom s'écrit : la couleur court devant, le blanc la rattrape. `t` compte depuis le premier trait.
function writeLogo(svg, t, { each = .055, last = .62, late = .16 } = {}) {
  const pen = (e, t) => 1 - Math.pow(1 - clamp((t - e.dataset.i * each - e.dataset.j * .12) / last), 3), show = (e, a, b) => { e.style.strokeDasharray = `0 ${a.toFixed(4)} ${Math.max(0, b - a).toFixed(4)} 3`; e.style.visibility = b - a > .001 ? 'visible' : 'hidden'; };
  svg.querySelectorAll('.trait path').forEach(e => { const k = pen(e, t - (svg.querySelector('.encre') ? late : 0)); if (k >= 1) { e.style.strokeDasharray = 'none'; e.style.visibility = 'visible'; } else show(e, 0, k); });
  svg.querySelectorAll('.encre path').forEach(e => { const k = pen(e, t), w = pen(e, t - late); show(e, w >= 1 ? 1 : 0, w >= 1 ? 1 : k); });
  svg.querySelectorAll('.lueur path').forEach(e => { const k = pen(e, t), w = pen(e, t - late * 2.6); show(e, w, k); });
}
