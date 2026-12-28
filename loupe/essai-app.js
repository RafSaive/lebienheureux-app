/* La page de l'app dans un navigateur, ouverte comme un fichier : une fausse app répond à sa place, et Tesseract lit les captures.
   node essai-app.js capture-arnaque.png capture-honnete.png capture-mail.png */
var pw = require('playwright'), fs = require('fs'), path = require('path');
(async function () {
  var b = await pw.chromium.launch(), p = await (await b.newContext({ viewport: { width: 390, height: 844 }, deviceScaleFactor: 2 })).newPage(), req = [], err = [], dit = [];
  p.on('pageerror', function (e) { err.push(e.message); }); p.on('console', function (m) { if (m.type() === 'error') err.push(m.text()); });
  p.on('request', function (r) { if (/^https?:/.test(r.url())) req.push(r.url()); });
  await p.exposeFunction('versApp', function (m) { dit.push(m); });
  await p.addInitScript(function (l) { window.Loupe = { postMessage: function (m) { window.versApp(m); } }; window.LOUPE_LECTEUR = l; }, 'file://' + path.resolve(__dirname, '../android/app/src/main/assets/lecteur/lecteur.js'));
  await p.goto('file://' + path.resolve(__dirname, '../assets/loupe/loupe.html')); await p.waitForTimeout(200);
  console.log('prête :', dit.join(' '), '| bouton', await p.textContent('#lp-go'), '+', await p.textContent('#lp-capture'));
  function avis() { return p.evaluate(function () { var a = document.querySelector('.lp-avis'); return a ? Array.from(a.querySelectorAll('strong,p,.lp-q')).map(function (x) { return x.textContent; }).join(' | ') : ''; }); }
  await p.screenshot({ path: '/tmp/a0.png' });
  for (var i = 2; i < process.argv.length; i++) {
    var t = Date.now(); await p.evaluate(function (u) { window.loupeApp.recevoir({ image: u }); }, 'data:image/png;base64,' + fs.readFileSync(process.argv[i]).toString('base64'));
    await p.waitForFunction(function () { return !/Je lis/.test(document.querySelector('.lp-avis').textContent); }, null, { timeout: 60000 }); await p.waitForTimeout(800);
    console.log(path.basename(process.argv[i]), Date.now() - t - 800, 'ms :', await avis(), '| image agrandie', await p.$$eval('.lp-vue', function (x) { return x.map(function (c) { return c.width + 'x' + c.height; }).join(); }));
    await p.locator('#lp-resultat').screenshot({ path: '/tmp/a' + (i - 1) + '.png' });
    if (await p.$('#lp-oui')) {
      await p.click('#lp-oui'); await p.waitForTimeout(100); console.log('   oui :', await avis());
      await p.evaluate(function (u) { window.loupeApp.recevoir({ image: u }); }, 'data:image/png;base64,' + fs.readFileSync(process.argv[i]).toString('base64')); await p.waitForSelector('#lp-non'); await p.click('#lp-non'); await p.waitForTimeout(100); console.log('   non :', await avis());
    }
  }
  /* un message copié avec ses liens cachés, tendu par l'app */
  await p.evaluate(function () { window.loupeApp.recevoir({ texte: 'De : Belfius\nVotre document est prêt.\nOuvrir', html: '<p>Votre document est prêt.</p><a href="https://belfius-login.web.app/x">Ouvrir</a>' }); }); await p.waitForTimeout(300); console.log('texte et liens cachés :', await avis());
  dit.length = 0; await p.click('#lp-mail'); await p.waitForTimeout(50); console.log('partager :', dit.join(' ').slice(0, 160)); dit.length = 0; await p.click('.lp-urgence'); await p.waitForTimeout(50); console.log('appeler :', dit.join(' '));
  await p.evaluate(function () { window.loupeApp.recevoir({ codes: ['https://parking-amende.example/p'], lignes: [{ t: 'Scannez ce QR code pour payer votre amende', x0: 0.1, x1: 0.9, y0: 0.3, y1: 0.33 }], image: 'data:image/gif;base64,R0lGODlhAQABAIAAAAAAAP///yH5BAEAAAAALAAAAAABAAEAAAIBRAA7' }); }); await p.waitForTimeout(400); console.log('QR code :', await avis());
  await p.evaluate(function () { window.loupeApp.theme({ nuit: true, echelle: 1.3, encres: { papier: '#1b1916', carte: '#2a2722', encre: '#efe8da', doux: '#ddd4c3', pale: '#ada595', rouge: '#f0a08f', ocre: '#e0a526', filet: '#454037' } }); });
  await p.waitForTimeout(300); await p.evaluate(function () { scrollTo(0, 0); }); await p.screenshot({ path: '/tmp/a9.png' }); await p.locator('#lp-resultat').screenshot({ path: '/tmp/a8.png' }); console.log('nuit, grands caractères, largeur :', await p.evaluate(function () { return document.documentElement.scrollWidth + '/' + innerWidth; }));
  console.log('appels au réseau :', req.length, '| erreurs :', err); await b.close();
})();
