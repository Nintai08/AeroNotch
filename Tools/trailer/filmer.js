// Filme la page image par image.
//   node filmer.js <dossier de sortie> [--taille 1440] [--cadre 1080 : la hauteur de la page, 804 pour du cinémascope] [--ips 60] [--de 0] [--a 67] [--images 12.5,20] [--net] [--bouge] [--page verre/index.html]
// Quand la caméra bouge vite, chaque image est la moyenne de plusieurs prises : c'est le flou d'un vrai obturateur (--net s'en passe).
// --bouge ne refait que les morceaux qui contiennent un mouvement rapide ; --morceaux 0,1,2 ne refait que ceux-là (40 images chacun).
// Sans --images : écrit image.mp4 (muet) et reperes.json (les instants des bruitages, pour musique.js).
const { chromium } = require('playwright'), { spawn, execFileSync } = require('child_process'), fs = require('fs'), path = require('path'), zlib = require('zlib');
const out = process.argv[2], opt = (n, d) => { const i = process.argv.indexOf('--' + n); return i < 0 ? d : process.argv[i + 1]; };
const height = +opt('taille', 1440), tall = +opt('cadre', 1080), fps = +opt('ips', 60), from = +opt('de', 0), stills = opt('images', ''), scale = height / 1080, hands = +opt('mains', 4), sharp = process.argv.includes('--net'), OPEN = .55 / fps;
// La moyenne se fait sur la lumière, pas sur les valeurs codées : un point brillant laisse une vraie traînée.
const LIGHT = Float32Array.from({ length: 256 }, (_, i) => Math.pow(i / 255, 2.2)), CODE = Uint8Array.from({ length: 4096 }, (_, i) => Math.round(255 * Math.pow(i / 4095, 1 / 2.2)));
function pixels(file) {
  let at = 8, w, h, n; const parts = [];
  while (at < file.length) { const len = file.readUInt32BE(at), kind = file.toString('latin1', at + 4, at + 8), body = file.subarray(at + 8, at + 8 + len); if (kind === 'IHDR') { w = body.readUInt32BE(0); h = body.readUInt32BE(4); n = body[9] === 6 ? 4 : 3; } else if (kind === 'IDAT') parts.push(body); at += 12 + len; }
  const raw = zlib.inflateSync(Buffer.concat(parts)), row = w * n, out = Buffer.allocUnsafe(row * h);
  for (let y = 0; y < h; y++) { const f = raw[y * (row + 1)], from = y * (row + 1) + 1, to = y * row, up = to - row;
    if (f === 0) raw.copy(out, to, from, from + row);
    else for (let x = 0; x < row; x++) { const a = x >= n ? out[to + x - n] : 0, b = y ? out[up + x] : 0; let p = 0; if (f === 1) p = a; else if (f === 2) p = b; else if (f === 3) p = (a + b) >> 1; else { const c = x >= n && y ? out[up + x - n] : 0, q = a + b - c, da = Math.abs(q - a), db = Math.abs(q - b), dc = Math.abs(q - c); p = da <= db && da <= dc ? a : db <= dc ? b : c; } out[to + x] = raw[from + x] + p; } }
  if (n === 3) return { w, h, rgb: out }; const rgb = Buffer.allocUnsafe(w * h * 3); for (let i = 0, j = 0; i < out.length; i += 4) { rgb[j++] = out[i]; rgb[j++] = out[i + 1]; rgb[j++] = out[i + 2]; } return { w, h, rgb };
}
function png(w, h, rgb) {
  const raw = Buffer.alloc((w * 3 + 1) * h); for (let y = 0; y < h; y++) rgb.copy(raw, y * (w * 3 + 1) + 1, y * w * 3, (y + 1) * w * 3);
  const chunk = (kind, body) => { const b = Buffer.alloc(12 + body.length); b.writeUInt32BE(body.length, 0); b.write(kind, 4, 'latin1'); body.copy(b, 8); b.writeUInt32BE(zlib.crc32(b.subarray(4, 8 + body.length)), 8 + body.length); return b; };
  const head = Buffer.alloc(13); head.writeUInt32BE(w, 0); head.writeUInt32BE(h, 4); head[8] = 8; head[9] = 2; return Buffer.concat([Buffer.from([137, 80, 78, 71, 13, 10, 26, 10]), chunk('IHDR', head), chunk('IDAT', zlib.deflateSync(raw, { level: 1 })), chunk('IEND', Buffer.alloc(0))]);
}
async function open(browser) {
  const page = await browser.newPage({ viewport: { width: 1920, height: tall }, deviceScaleFactor: scale });
  page.on('pageerror', e => { console.error('PAGE', e.message); process.exitCode = 1; });
  await page.goto('file://' + path.resolve(__dirname, opt('page', 'index.html'))); const { cues, duration } = await page.evaluate(s => ready(s), scale);
  const cdp = await page.context().newCDPSession(page);
  const take = async (t, format = 'png') => { await page.evaluate(t => new Promise(r => { seek(t); requestAnimationFrame(() => r()); }), t); return Buffer.from((await cdp.send('Page.captureScreenshot', { format, optimizeForSpeed: true, clip: { x: 0, y: 0, width: 1920, height: tall, scale }, ...(format === 'jpeg' ? { quality: 92 } : {}) })).data, 'base64'); };
  const shot = async t => {
    const [moved, open] = sharp ? [0, 0] : await page.evaluate(([t, o]) => motion(t, o), [t, OPEN]), n = moved < 3 ? 1 : Math.min(36, Math.max(5, Math.ceil(moved / 3)));
    if (n === 1) return take(t);
    let sum, size; for (let i = 0; i < n; i++) { const p = pixels(await take(t + open * i / (n - 1))); sum ??= new Float32Array(p.rgb.length); size = p; for (let j = 0; j < sum.length; j++) sum[j] += LIGHT[p.rgb[j]]; }
    const rgb = Buffer.allocUnsafe(sum.length); for (let j = 0; j < sum.length; j++) rgb[j] = CODE[(sum[j] / n * 4095 + .5) | 0]; return png(size.w, size.h, rgb);
  };
  return { page, cues, duration, take, shot };
}
(async () => {
  fs.mkdirSync(out, { recursive: true });
  const browsers = await Promise.all(Array.from({ length: stills ? 1 : hands }, () => chromium.launch({ args: ['--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--ignore-gpu-blocklist', '--allow-file-access-from-files', '--force-color-profile=srgb'] })));
  const pages = await Promise.all(browsers.map(open));
  fs.writeFileSync(path.join(out, 'reperes.json'), JSON.stringify(pages[0].cues));
  if (stills) { for (const s of stills.split(',')) fs.writeFileSync(path.join(out, `t${(+s).toFixed(2).padStart(5, '0')}.jpg`), await pages[0].take(+s, 'jpeg')); }
  else {
    // Chaque navigateur filme un morceau ; les morceaux sont ensuite collés.
    const to = +opt('a', pages[0].duration), total = Math.round((to - from) * fps), part = 40, moving = opt('morceaux', '') ? opt('morceaux').split(',').map(Number) : process.argv.includes('--bouge') && await pages[0].page.evaluate(([from, fps, total, part, o]) => { const s = new Set(); for (let i = 0; i < total; i++) if (motion(from + i / fps, o)[0] >= 3) s.add(Math.floor(i / part)); return [...s]; }, [from, fps, total, part, OPEN]), jobs = moving || Array.from({ length: Math.ceil(total / part) }, (_, i) => i), start = Date.now(); let done = 0;
    fs.mkdirSync(path.join(out, 'morceaux'), { recursive: true });
    await Promise.all(pages.map(async p => { for (let j; (j = jobs.shift()) !== undefined;) {
      const name = path.join(out, 'morceaux', String(j).padStart(4, '0') + '.mp4'), n = Math.min(part, total - j * part);
      const ff = spawn('ffmpeg', ['-y', '-v', 'error', '-f', 'image2pipe', '-c:v', 'png', '-r', fps, '-i', '-', '-c:v', 'libx264', '-preset', 'veryfast', '-qp', '10', '-pix_fmt', 'yuv420p', '-vf', 'scale=out_color_matrix=bt709:out_range=tv', '-colorspace', 'bt709', '-color_primaries', 'bt709', '-color_trc', 'bt709', '-threads', '1', name], { stdio: ['pipe', 'inherit', 'inherit'] });
      for (let i = 0; i < n; i++) { const png = await p.shot(from + (j * part + i) / fps); if (!ff.stdin.write(png)) await new Promise(r => ff.stdin.once('drain', r)); done++; }
      ff.stdin.end(); await new Promise(r => ff.on('close', r)); if (!(j % 6) || done === total) console.log(`${done}/${total}  ${((Date.now() - start) / 1000).toFixed(0)} s`);
    } }));
    if (moving) { await Promise.all(browsers.map(b => b.close())); return; }
    fs.writeFileSync(path.join(out, 'liste.txt'), fs.readdirSync(path.join(out, 'morceaux')).sort().map(f => `file 'morceaux/${f}'`).join('\n'));
    execFileSync('ffmpeg', ['-y', '-v', 'error', '-f', 'concat', '-i', path.join(out, 'liste.txt'), '-c', 'copy', path.join(out, 'image.mp4')], { stdio: 'inherit' });
  }
  await Promise.all(browsers.map(b => b.close()));
})();
