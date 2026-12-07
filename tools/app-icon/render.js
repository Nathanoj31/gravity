// Erzeugt die App-Icon-PNGs (Standard, Dunkel, Getönt) ins Asset-Katalog.
// Aufruf: node tools/app-icon/render.js [entwurf]   (Standard: orbitLine, weitere siehe icons.js)
// Braucht Playwright (npm i -g playwright). Danach: python3 tools/app-icon/flatten.py
const path = require('path');
const { chromium } = require('playwright');
const I = require('./icons.js');

const design = process.argv[2] || 'orbitLine';
const out = path.join(__dirname, '../../App/Assets.xcassets/AppIcon.appiconset');
const variants = {
  // Standard: dunkler Hintergrund, roter Planet.
  'AppIcon.png': {},
  // Dunkel: transparenter Hintergrund, iOS legt seinen eigenen dunklen Verlauf darunter.
  'AppIcon-Dark.png': { bg: 'none' },
  // Getönt: Graustufen auf transparentem Grund, iOS färbt nach Wahl des Nutzers.
  'AppIcon-Tinted.png': { bg: 'none', planet: '#FFFFFF', ring: '#FFFFFF', gap: 'none' },
};

(async () => {
  const browser = await chromium.launch();
  const page = await browser.newPage({ viewport: { width: 1024, height: 1024 } });
  for (const [file, options] of Object.entries(variants)) {
    await page.setContent(`<body style="margin:0;background:transparent">${I[design](options)}</body>`);
    await page.screenshot({ path: path.join(out, file), omitBackground: true });
    console.log('geschrieben:', file);
  }
  await browser.close();
})();
