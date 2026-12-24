// Filme la page image par image.
//   node filmer.js <dossier de sortie> [--taille 1440] [--ips 60] [--de 0] [--a 98] [--images 12.5,20]
// Sans --images : écrit image.mp4 (muet) et reperes.json (les instants des bruitages, pour musique.js).
const { chromium } = require('playwright'), { spawn, execFileSync } = require('child_process'), fs = require('fs'), path = require('path');
const out = process.argv[2], opt = (n, d) => { const i = process.argv.indexOf('--' + n); return i < 0 ? d : process.argv[i + 1]; };
const height = +opt('taille', 1440), fps = +opt('ips', 60), from = +opt('de', 0), to = +opt('a', 98), stills = opt('images', ''), scale = height / 1080, hands = +opt('mains', 4);
async function open(browser) {
  const page = await browser.newPage({ viewport: { width: 1920, height: 1080 }, deviceScaleFactor: scale });
  page.on('pageerror', e => { console.error('PAGE', e.message); process.exitCode = 1; });
  await page.goto('file://' + path.join(__dirname, 'index.html')); const cues = await page.evaluate(s => ready(s), scale);
  const cdp = await page.context().newCDPSession(page);
  return { cues, shot: async (t, format = 'png') => { await page.evaluate(t => new Promise(r => { seek(t); requestAnimationFrame(() => r()); }), t); return Buffer.from((await cdp.send('Page.captureScreenshot', { format, optimizeForSpeed: true, clip: { x: 0, y: 0, width: 1920, height: 1080, scale }, ...(format === 'jpeg' ? { quality: 92 } : {}) })).data, 'base64'); } };
}
(async () => {
  fs.mkdirSync(out, { recursive: true });
  const browsers = await Promise.all(Array.from({ length: stills ? 1 : hands }, () => chromium.launch({ args: ['--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--ignore-gpu-blocklist', '--allow-file-access-from-files', '--force-color-profile=srgb'] })));
  const pages = await Promise.all(browsers.map(open));
  fs.writeFileSync(path.join(out, 'reperes.json'), JSON.stringify(pages[0].cues));
  if (stills) { for (const s of stills.split(',')) fs.writeFileSync(path.join(out, `t${(+s).toFixed(2).padStart(5, '0')}.jpg`), await pages[0].shot(+s, 'jpeg')); }
  else {
    // Chaque navigateur filme un morceau ; les morceaux sont ensuite collés.
    const total = Math.round((to - from) * fps), part = 120, jobs = Array.from({ length: Math.ceil(total / part) }, (_, i) => i), start = Date.now(); let done = 0;
    fs.mkdirSync(path.join(out, 'morceaux'), { recursive: true });
    await Promise.all(pages.map(async p => { for (let j; (j = jobs.shift()) !== undefined;) {
      const name = path.join(out, 'morceaux', String(j).padStart(4, '0') + '.mp4'), n = Math.min(part, total - j * part);
      const ff = spawn('ffmpeg', ['-y', '-v', 'error', '-f', 'image2pipe', '-c:v', 'png', '-r', fps, '-i', '-', '-c:v', 'libx264', '-preset', 'veryfast', '-qp', '10', '-pix_fmt', 'yuv420p', '-vf', 'scale=out_color_matrix=bt709:out_range=tv', '-colorspace', 'bt709', '-color_primaries', 'bt709', '-color_trc', 'bt709', '-threads', '1', name], { stdio: ['pipe', 'inherit', 'inherit'] });
      for (let i = 0; i < n; i++) { const png = await p.shot(from + (j * part + i) / fps); if (!ff.stdin.write(png)) await new Promise(r => ff.stdin.once('drain', r)); done++; }
      ff.stdin.end(); await new Promise(r => ff.on('close', r)); console.log(`${done}/${total}  ${((Date.now() - start) / 1000).toFixed(0)} s`);
    } }));
    fs.writeFileSync(path.join(out, 'liste.txt'), fs.readdirSync(path.join(out, 'morceaux')).sort().map(f => `file 'morceaux/${f}'`).join('\n'));
    execFileSync('ffmpeg', ['-y', '-v', 'error', '-f', 'concat', '-i', path.join(out, 'liste.txt'), '-c', 'copy', path.join(out, 'image.mp4')], { stdio: 'inherit' });
  }
  await Promise.all(browsers.map(b => b.close()));
})();
