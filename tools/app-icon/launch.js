// Erzeugt das Logo für den Startbildschirm (UILaunchScreen in Config/Info.plist) ins Asset-Katalog.
// Gleiche Bildmarke wie `GravityLogo` in SwiftUI (orbitLine, transparent), 112 pt groß, @1x bis @3x.
// Der SwiftUI-Startbildschirm (`GravitySplash`) zeichnet das Logo in derselben Größe an derselben Stelle,
// damit der Wechsel vom System-Startbild nicht springt. Größe ändern = hier und `GravitySplash.logoSize`.
// Aufruf: node tools/app-icon/launch.js
const fs = require('fs');
const path = require('path');
const { chromium } = require('playwright');
const I = require('./icons.js');

const points = 112;
const out = path.join(__dirname, '../../App/Assets.xcassets/LaunchLogo.imageset');

(async () => {
  fs.mkdirSync(out, { recursive: true });
  const browser = await chromium.launch();
  for (const scale of [1, 2, 3]) {
    const size = points * scale;
    const page = await browser.newPage({ viewport: { width: size, height: size } });
    const svg = I.orbitLine({ bg: 'none', planet: '#FF3030' });
    await page.setContent(`<body style="margin:0;background:transparent"><style>svg{width:${size}px;height:${size}px;display:block}</style>${svg}</body>`);
    const file = scale === 1 ? 'LaunchLogo.png' : `LaunchLogo@${scale}x.png`;
    await page.screenshot({ path: path.join(out, file), omitBackground: true });
    console.log('geschrieben:', file);
    await page.close();
  }
  await browser.close();
})();
