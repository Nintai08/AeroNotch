// L'affiche du film : une image, et un bouton de lecture en verre. node affiche.js <image> <sortie.png> <largeur> <hauteur> <rayon>
const { chromium } = require('playwright'), fs = require('fs'), [image, out, w, h, r] = process.argv.slice(2);
(async () => {
  const browser = await chromium.launch(), page = await browser.newPage({ viewport: { width: +w, height: +h } });
  await page.setContent(`<style>body{margin:0;background:transparent;font-family:'Inter Display',Inter,sans-serif;color:#fff}
    #a{position:relative;width:${w}px;height:${h}px;border-radius:${r}px;overflow:hidden;background:url(data:image/png;base64,${fs.readFileSync(image).toString('base64')}) center/cover}
    #a:after{content:'';position:absolute;inset:0;background:linear-gradient(90deg,rgba(0,0,0,.55),transparent 46%)}
    #b{position:absolute;z-index:1;left:72px;bottom:64px;display:flex;align-items:center;gap:30px}
    #p{width:116px;height:116px;border-radius:50%;display:grid;place-items:center;background:rgba(255,255,255,.14);backdrop-filter:blur(16px) saturate(1.6);box-shadow:inset 0 0 0 1.5px rgba(255,255,255,.42),inset 0 14px 24px -12px rgba(255,255,255,.6),0 18px 44px rgba(0,0,0,.45)}
    b{display:block;font-size:50px;font-weight:600;letter-spacing:-.022em;line-height:1.1}span{font-size:25px;font-weight:500;color:rgba(255,255,255,.72)}</style>
    <div id="a"><div id="b"><div id="p"><svg width="46" height="46" viewBox="0 0 24 24"><path d="M7 4.200v15.600L20 12Z" fill="#fff" stroke="#fff" stroke-width="2.400" stroke-linejoin="round"/></svg></div><div><b>Voir le film</b><span>27 secondes, avec le son</span></div></div></div>`);
  await page.evaluate(() => document.fonts.ready); await page.screenshot({ path: out, omitBackground: true }); await browser.close();
})();
