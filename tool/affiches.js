// Les images de la fiche App Store : une capture de tool/captures.sh dans un
// cadre, sous un titre. Il faut Playwright.
//   node tool/affiches.js <captures> <sortie> <largeur> <hauteur> [tablette]
// Tailles d'Apple : 1320 2868 et 1206 2622 (iPhone), 2064 2752 (iPad).
const { chromium } = require('playwright'); const fs = require('fs'); const path = require('path');
const [,, src, out, L, H, genre] = process.argv; const W = +L, Ht = +H;
const N = '\u00a0';
const polices = path.join(__dirname, '../assets/fonts/');
const b64 = f => fs.readFileSync(f).toString('base64');
const police = (nom, f, poids) => `@font-face{font-family:${nom};font-weight:${poids};src:url(data:font/ttf;base64,${b64(polices + f)})}`;
const vues = [
  ['01-pause', 'Un journal taillé pour votre pause', '2, 5 ou 10 minutes, et puis c’est fini.'],
  ['03-article', 'La tech, vue de Belgique', 'Expliquée simplement, avec un œil amusé.'],
  ['05-loupe', `Arnaque ou pas${N}?`, 'La loupe examine le message sur votre appareil. Rien n’en sort.'],
  ['04-ecouter', 'Julie vous le lit', 'Un article ou toute l’édition, même écran éteint.'],
  ['08-secours', 'Les bons gestes, tout de suite', `Arnaque, vol, piratage${N}: quoi faire, même sans réseau.`],
  ['07-a-faire', 'Les dates à ne pas rater', 'Selon les appareils que vous avez à la maison.'],
  ['02-journal', 'Tout le journal, à la suite', 'Un jour après l’autre, jusqu’au premier numéro.'],
  ['09-grand-confort', 'En grand, et à voix haute', 'Grands caractères, gros boutons, l’écoute en premier.'],
];
// Sur l'iPad, seulement les écrans qui le remplissent.
const pourTablette = ['01-pause', '02-journal', '05-loupe', '03-article', '08-secours'];
(async () => {
  fs.mkdirSync(out, { recursive: true });
  const nav = await chromium.launch(); const page = await nav.newPage({ viewport: { width: W, height: Ht }, deviceScaleFactor: 1 });
  const u = W / 100, tab = genre === 'tablette';
  const choix = tab ? pourTablette.map(n => vues.find(v => v[0] === n)) : vues;
  for (const [i, [nom, titre, sous]] of choix.entries()) {
    const f = path.join(src, nom + '.png'); if (!fs.existsSync(f)) { console.log('absent', nom); continue; }
    const rouge = i % 4 === 2;
    await page.setContent(`<style>${police('B', 'Baskervville-Regular.ttf', 400)}${police('C', 'CrimsonText-Regular.ttf', 400)}
      *{margin:0;box-sizing:border-box} body{width:${W}px;height:${Ht}px;overflow:hidden;background:${rouge ? '#A70003' : '#F1ECE0'};color:${rouge ? '#FAF8F3' : '#1B1815'};text-align:center}
      .haut{padding:${(tab ? 5 : 8) * u}px ${7 * u}px 0;height:${(tab ? 25 : 44) * u}px;display:flex;flex-direction:column;justify-content:center}
      h1{font:400 ${(tab ? 6 : 9.6) * u}px/1.06 B;letter-spacing:-.01em;text-wrap:balance}
      p{font:400 ${(tab ? 3 : 4.7) * u}px/1.25 C;margin-top:${(tab ? 1.6 : 2.6) * u}px;text-wrap:balance;opacity:.88}
      .f{width:${(tab ? 17 : 26) * u}px;margin:0 auto ${(tab ? 2 : 3.2) * u}px;border-top:${.45 * u}px solid;border-bottom:${.15 * u}px solid;height:${1.1 * u}px;opacity:.9}
      .t{width:${(tab ? 80 : 82) * u}px;margin:${(tab ? 2 : 3) * u}px auto 0;padding:${(tab ? 1.5 : 1.7) * u}px;background:#14110F;border-radius:${(tab ? 6.4 : 12.2) * u}px;box-shadow:0 ${2 * u}px ${6 * u}px rgba(40,25,10,.28)}
      .t img{display:block;width:100%;border-radius:${(tab ? 5.2 : 10.6) * u}px}</style>
      <div class="haut"><div class="f"></div><h1>${titre}</h1><p>${sous}</p></div><div class="t"><img src="data:image/png;base64,${b64(f)}"></div>`);
    await page.evaluate(() => Promise.all([document.fonts.ready, ...[...document.images].map(i => i.decode())]));
    await page.screenshot({ path: path.join(out, `${String(i + 1).padStart(2, '0')}-${nom.slice(3)}.png`), omitBackground: false });
  }
  await nav.close();
})();
