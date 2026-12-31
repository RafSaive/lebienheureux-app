/* La page dans un vrai navigateur : copier-coller réel depuis une fausse messagerie, réseau surveillé, largeur de téléphone. */
var pw = require('playwright'), fs = require('fs');
(async function () {
  var b = await pw.chromium.launch();
  var cadre = fs.readFileSync('cadre.html', 'utf8').replace(/<link[^>]*>/, '');
  fs.writeFileSync('/tmp/wp.html', cadre.replace('<!--OUTIL-->', function () { return fs.readFileSync('dist/loupe-wordpress.html', 'utf8'); }));
  var srv = require('http').createServer(function (q, r) { r.setHeader('content-type', 'text/html; charset=utf-8'); r.end(fs.readFileSync('/tmp/wp.html')); }).listen(8123);
  var ctx = await b.newContext({ viewport: { width: 390, height: 844 }, deviceScaleFactor: 1 });
  await ctx.grantPermissions(['clipboard-read', 'clipboard-write'], { origin: 'http://localhost:8123' });
  var p = await ctx.newPage(), req = [], err = [];
  function avis() { return p.textContent('.lp-avis strong'); }
  p.on('pageerror', function (e) { err.push(e.message); });
  p.on('console', function (m) { if (m.type() === 'error') err.push(m.text()); });
  await p.goto('http://localhost:8123/'); await p.waitForTimeout(200); err.length = 0;
  p.on('request', function (r) { req.push(r.url()); });
  await p.screenshot({ path: '/tmp/s1.png' });
  console.log('bouton vide :', await p.textContent('#lp-go'));
  var mail = await ctx.newPage();
  await mail.setContent('<div id="m"><p>De : Belfius &lt;info@client-acces.example&gt;</p><p>Bonjour,</p><p>Votre document est sur <a href="https://client-acces.example/b">www.belfius.be</a>.</p><p><a href="https://belfius-login.web.app/x"><b>Ouvrir</b></a></p><script>window.pirate=1<\/script><img src="https://mouchard.example/pixel.gif" width="1"></div>');
  await mail.bringToFront(); await mail.evaluate(function () { var s = getSelection(), r = document.createRange(); r.selectNodeContents(document.getElementById('m')); s.removeAllRanges(); s.addRange(r); });
  await mail.keyboard.press('Control+C');
  /* 1. un seul bouton : coller et examiner */
  await p.bringToFront(); await p.click('#lp-go'); await p.waitForTimeout(900);
  console.log('un geste :', await p.textContent('#lp-liens'), await avis(), '|', (await p.$$eval('#lp-resultat summary', function (x) { return x.map(function (y) { return y.textContent; }); })).join(' / '));
  await p.locator('#lp-resultat').screenshot({ path: '/tmp/s5.png' });
  await p.click('#lp-resultat .lp-plis summary'); await p.click('.lp-msg .lp-no'); await p.waitForTimeout(500); console.log('numéro ouvre le signe :', await p.$$eval('#lp-resultat details[open]', function (x) { return x.length; }));
  console.log('à Safeonweb :', decodeURIComponent(await p.getAttribute('#lp-signaler', 'href')));
  console.log('mailto :', decodeURIComponent(await p.getAttribute('#lp-mail', 'href'))); await p.click('#lp-copier'); await p.waitForTimeout(100);
  console.log('--- copié ---\n' + await p.evaluate(function () { return navigator.clipboard.readText(); }) + '\n---');
  /* 2. collage à la main */
  await mail.bringToFront(); await mail.keyboard.press('Control+C');
  await p.bringToFront(); await p.click('#lp-efface'); await p.keyboard.press('Control+V'); await p.waitForTimeout(150); await p.click('#lp-go'); await p.waitForTimeout(200);
  console.log('à la main :', await p.textContent('#lp-liens'), await avis());
  for (var ex of ['colis', 'maman', 'facture', 'vrai']) {
    await p.click('[data-ex=' + ex + ']'); await p.waitForTimeout(900);
    console.log(ex, ':', await avis(), '| largeur', await p.evaluate(function () { return document.documentElement.scrollWidth; }));
    await p.locator('#lp-resultat').screenshot({ path: '/tmp/r-' + ex + '.png' });
  }
  /* 3. la question au lecteur */
  await p.fill('#lp-texte', 'De : Info <info@journee-decouverte.example>\nLes inscriptions sont ouvertes, à bientôt.'); await p.click('#lp-go'); await p.waitForTimeout(900);
  await p.locator('#lp-resultat').screenshot({ path: '/tmp/r-question.png' });
  console.log('question :', await avis(), await p.textContent('.lp-q')); await p.click('#lp-oui'); console.log('  oui :', await avis());
  await p.fill('#lp-texte', 'De : Info <info@journee-decouverte.example>\nLes inscriptions sont ouvertes, à bientôt !'); await p.click('#lp-go'); await p.click('#lp-non'); console.log('  non :', await avis());
  /* 4. injection */
  await p.fill('#lp-texte', 'De : <img src=x onerror=window.pirate=1>@bpost.example\nconfirmez votre code pin <script>window.pirate=1</script> https://bpost.be.a.example/"><img src=x onerror=window.pirate=1>');
  await p.click('#lp-go'); await p.waitForTimeout(200);
  console.log('injection :', await p.evaluate(function () { return window.pirate; }), '| images dans le résultat :', await p.$$eval('#lp-resultat img', function (x) { return x.length; }));
  await p.click('#lp-efface');
  await p.check('#lp-c-qr', { force: true }); console.log('une case :', await avis()); await p.check('#lp-c-presse', { force: true }); await p.check('#lp-c-compte', { force: true }); console.log('trois cases :', await avis());
  await p.waitForTimeout(800); await p.screenshot({ path: '/tmp/s2.png' });
  await p.fill('#lp-texte', 'Une très longue lettre. '.repeat(120) + 'Payez dans les 24 heures sur https://bpost.be.colis.example/x ' + 'Encore du texte. '.repeat(120)); await p.click('#lp-go'); console.log('long message, longueur affichée :', (await p.textContent('.lp-msg')).length);
  for (var w of [320, 1000]) { await p.setViewportSize({ width: w, height: 900 }); await p.click('[data-ex=colis]'); await p.waitForTimeout(900); console.log('largeur', w, ':', await p.evaluate(function () { return document.documentElement.scrollWidth; })); await p.evaluate(function () { scrollTo(0, 0); }); await p.screenshot({ path: '/tmp/p' + w + '.png', fullPage: true }); }
  console.log('requêtes pendant l\'essai :', req.length, req.slice(0, 3), '| erreurs :', err);
  await b.close(); srv.close();
})();
