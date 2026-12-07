// App-Icon-Entwürfe für Gravity als SVG (1024 × 1024).
// Jede Funktion nimmt Optionen für die Varianten:
//   bg:     Hintergrund ('none' = transparent, sonst Farbe; Standard = dunkler Verlauf)
//   planet: Füllung des Planeten (Standard = roter Verlauf um #FF3030)
//   ring:   Farbe von Ring/Linien/Hantel
//   gap:    Farbe der Fuge vor dem Planeten (nur Orbit; 'none' = keine)

const DEFS = `<defs>
<radialGradient id="bg" cx="50%" cy="38%" r="75%"><stop offset="0" stop-color="#1C1C20"/><stop offset="1" stop-color="#050506"/></radialGradient>
<radialGradient id="planet" cx="38%" cy="32%" r="75%"><stop offset="0" stop-color="#FF6A5C"/><stop offset="0.55" stop-color="#FF3030"/><stop offset="1" stop-color="#A3121A"/></radialGradient>
<clipPath id="front"><rect x="-600" y="0" width="1200" height="600"/></clipPath>
<clipPath id="back"><rect x="-600" y="-600" width="1200" height="600"/></clipPath>
</defs>`;

function wrap(inner, bg) {
  const background = bg === 'none' ? '' : `<rect width="1024" height="1024" fill="${bg || 'url(#bg)'}"/>`;
  return `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1024 1024" width="1024" height="1024">${DEFS}${background}${inner}</svg>`;
}

const planetFill = (o) => o.planet || 'url(#planet)';
const ringColor = (o) => o.ring || '#F2F2F4';

/** A · Orbit: Planet mit schrägem Ring. */
function orbit(o = {}) {
  const ring = ringColor(o);
  const ellipse = (stroke, width, clip) =>
    `<ellipse rx="390" ry="108" fill="none" stroke="${stroke}" stroke-width="${width}" clip-path="url(#${clip})"/>`;
  const gap = o.gap === 'none' ? '' : ellipse(o.gap || '#0B0B0D', 50, 'front');
  return wrap(`
<g transform="translate(512 512) rotate(-22)">${ellipse(ring, 30, 'back')}</g>
<circle cx="512" cy="512" r="210" fill="${planetFill(o)}"/>
<g transform="translate(512 512) rotate(-22)">${gap}${ellipse(ring, 30, 'front')}</g>`, o.bg);
}

/** B · Raumzeit: Kugel, die drei Linien nach unten krümmt. */
function well(o = {}) {
  const ring = ringColor(o);
  const rows = [
    { y: 500, depth: 210, opacity: 1 },
    { y: 600, depth: 140, opacity: 0.55 },
    { y: 690, depth: 84, opacity: 0.28 },
  ];
  const lines = rows.map(({ y, depth, opacity }) => {
    const bottom = y + depth;
    return `<path d="M 120 ${y} C 340 ${y} 330 ${bottom} 512 ${bottom} C 694 ${bottom} 684 ${y} 904 ${y}" fill="none" stroke="${ring}" stroke-width="22" stroke-linecap="round" opacity="${opacity}"/>`;
  });
  return wrap(`<g transform="translate(0 -50)">${lines.join('')}<circle cx="512" cy="530" r="150" fill="${planetFill(o)}"/></g>`, o.bg);
}

/** C · Hantel-Planet: Hantelstange als Planetenring. */
function barbell(o = {}) {
  const ring = ringColor(o);
  const plates = (side) => `
<rect x="${side * 300 - 22}" y="-92" width="44" height="184" rx="16" fill="${ring}"/>
<rect x="${side * 348 - 18}" y="-66" width="36" height="132" rx="14" fill="${ring}"/>`;
  return wrap(`
<g transform="translate(512 512) rotate(-22)"><rect x="-400" y="-14" width="800" height="28" rx="14" fill="${ring}"/></g>
<circle cx="512" cy="512" r="200" fill="${planetFill(o)}"/>
<g transform="translate(512 512) rotate(-22)">${plates(-1)}${plates(1)}</g>`, o.bg);
}

module.exports = { orbit, well, barbell };

const C = 512;
const rad = (deg) => (deg * Math.PI) / 180;
const onCircle = (r, deg) => [C + r * Math.cos(rad(deg)), C + r * Math.sin(rad(deg))];

/** G-Orbit: das G aus Gravity als Umlaufbahn, ein Mond in der Öffnung. */
function gOrbit(o = {}) {
  const red = o.planet || '#FF3030';
  const [sx, sy] = onCircle(280, -38);
  const [mx, my] = onCircle(280, -19);
  return wrap(`<g transform="translate(512 512) scale(0.88) translate(-530 -512)">
<path d="M ${sx} ${sy} A 280 280 0 1 0 792 512 L 600 512" fill="none" stroke="${red}" stroke-width="104" stroke-linecap="round" stroke-linejoin="round"/>
<circle cx="${mx + 70}" cy="${my - 70}" r="46" fill="${ringColor(o)}"/></g>`, o.bg);
}

/** Newtons Apfel: der Ursprung der Schwerkraft-Idee, mit Fall-Linien. */
function apple(o = {}) {
  const ring = ringColor(o);
  return wrap(`
<g opacity="0.55" stroke="${ring}" stroke-width="20" stroke-linecap="round">
 <line x1="430" y1="150" x2="430" y2="230"/><line x1="512" y1="120" x2="512" y2="250"/><line x1="594" y1="150" x2="594" y2="230"/>
</g>
<path d="M 512 430 C 430 370 290 390 290 560 C 290 730 420 830 512 806 C 604 830 734 730 734 560 C 734 390 594 370 512 430 Z" fill="${planetFill(o)}"/>
<path d="M 512 430 C 512 390 520 350 540 320" fill="none" stroke="${ring}" stroke-width="22" stroke-linecap="round"/>
<ellipse cx="590" cy="350" rx="58" ry="26" transform="rotate(-30 590 350)" fill="${ring}"/>`, o.bg);
}

/** Lot: eine Kugel hängt an einer Linie, Schwerkraft in ihrer einfachsten Form. */
function plumb(o = {}) {
  return wrap(`
<line x1="512" y1="170" x2="512" y2="520" stroke="${ringColor(o)}" stroke-width="18" stroke-linecap="round"/>
<circle cx="512" cy="170" r="22" fill="${ringColor(o)}"/>
<circle cx="512" cy="660" r="150" fill="${planetFill(o)}"/>`, o.bg);
}

/** Hantelscheibe als Planet mit Ring. */
function plate(o = {}) {
  const ring = ringEllipse(o);
  return wrap(`
<g transform="translate(512 512) rotate(-22)">${ring.back}</g>
<circle cx="512" cy="512" r="215" fill="${planetFill(o)}"/>
<circle cx="512" cy="512" r="160" fill="none" stroke="#000" stroke-opacity="0.28" stroke-width="16"/>
<circle cx="512" cy="512" r="58" fill="${o.bg === 'none' ? '#000' : '#0B0B0D'}" ${o.bg === 'none' ? 'fill-opacity="0.55"' : ''}/>
<g transform="translate(512 512) rotate(-22)">${ring.front}</g>`, o.bg);
}
function ringEllipse(o) {
  const ring = ringColor(o);
  const e = (stroke, w, clip) => `<ellipse rx="400" ry="104" fill="none" stroke="${stroke}" stroke-width="${w}" clip-path="url(#${clip})"/>`;
  return { back: e(ring, 28, 'back'), front: (o.gap === 'none' ? '' : e(o.gap || '#0B0B0D', 48, 'front')) + e(ring, 28, 'front') };
}

/** Zwei Körper: Planet und Mond auf gestrichelter Umlaufbahn. */
function twoBody(o = {}) {
  const [mx, my] = onCircle(330, -42);
  return wrap(`
<circle cx="512" cy="512" r="330" fill="none" stroke="${ringColor(o)}" stroke-opacity="0.45" stroke-width="12" stroke-dasharray="2 34" stroke-linecap="round"/>
<circle cx="512" cy="512" r="175" fill="${planetFill(o)}"/>
<circle cx="${mx}" cy="${my}" r="50" fill="${ringColor(o)}"/>`, o.bg);
}

/** Schwarzes Loch: dunkler Kern mit glühendem Ereignishorizont. */
function blackHole(o = {}) {
  const red = o.planet === undefined ? '#FF3030' : o.planet;
  return wrap(`
<defs><filter id="glow" x="-50%" y="-50%" width="200%" height="200%"><feGaussianBlur stdDeviation="26"/></filter></defs>
<g transform="translate(512 512) rotate(-14)">
 <ellipse rx="400" ry="70" fill="none" stroke="${red}" stroke-width="22" clip-path="url(#back)" opacity="0.8"/>
</g>
<circle cx="512" cy="512" r="200" fill="none" stroke="${red}" stroke-width="40" filter="url(#glow)"/>
<circle cx="512" cy="512" r="190" fill="#000" stroke="${red}" stroke-width="20"/>
<g transform="translate(512 512) rotate(-14)">
 <ellipse rx="400" ry="70" fill="none" stroke="${red}" stroke-width="22" clip-path="url(#front)"/>
</g>`, o.bg);
}

/** Kettlebell-Planet: roter Planet mit Griff. */
function kettlebell(o = {}) {
  return wrap(`
<path d="M 400 470 L 390 330 C 385 250 440 220 512 220 C 584 220 639 250 634 330 L 624 470" fill="none" stroke="${ringColor(o)}" stroke-width="58" stroke-linecap="round"/>
<circle cx="512" cy="590" r="215" fill="${planetFill(o)}"/>`, o.bg);
}

/** Sog: eine Spirale, die in den roten Kern fällt. */
function spiral(o = {}) {
  const pts = [];
  for (let t = 0; t <= 2.6 * 2 * Math.PI; t += 0.05) {
    const r = 400 * Math.exp(-0.16 * t);
    pts.push(`${(C + r * Math.cos(t - Math.PI / 2)).toFixed(1)},${(C + r * Math.sin(t - Math.PI / 2)).toFixed(1)}`);
  }
  return wrap(`
<polyline points="${pts.join(' ')}" fill="none" stroke="${ringColor(o)}" stroke-width="20" stroke-linecap="round" stroke-linejoin="round" opacity="0.9"/>
<circle cx="512" cy="512" r="95" fill="${planetFill(o)}"/>`, o.bg);
}

/** Horizont: ein Körper fällt auf einen roten Planeten. */
function horizon(o = {}) {
  return wrap(`
<circle cx="512" cy="1330" r="720" fill="${planetFill(o)}"/>
<g fill="${ringColor(o)}">
 <circle cx="512" cy="420" r="56"/>
 <circle cx="512" cy="290" r="14" opacity="0.5"/><circle cx="512" cy="220" r="10" opacity="0.3"/><circle cx="512" cy="165" r="7" opacity="0.18"/>
</g>`, o.bg);
}

Object.assign(module.exports, { gOrbit, apple, plumb, plate, twoBody, blackHole, kettlebell, spiral, horizon });

// ---- Runde 2: Varianten von G-Orbit, Schwarzem Loch und Orbit ----

const GLOW = (id, sd) => `<defs><filter id="${id}" x="-50%" y="-50%" width="200%" height="200%"><feGaussianBlur stdDeviation="${sd}"/></filter></defs>`;
const DARK = '#0B0B0D';

/** Ring als Ellipse, hintere Hälfte hinter, vordere vor dem Körper. */
function ringParts({ rx = 390, ry = 108, rot = -22, color = '#F2F2F4', width = 30, gap = DARK, gapWidth = 50 } = {}) {
  const e = (stroke, w, clip) => `<ellipse rx="${rx}" ry="${ry}" fill="none" stroke="${stroke}" stroke-width="${w}" clip-path="url(#${clip})"/>`;
  const g = (inner) => `<g transform="translate(512 512) rotate(${rot})">${inner}</g>`;
  return { back: g(e(color, width, 'back')), front: g((gap === 'none' ? '' : e(gap, gapWidth, 'front')) + e(color, width, 'front')) };
}
/** Punkt auf einer gedrehten Ellipse (Parameterwinkel t in Grad). */
function onEllipse(rx, ry, rot, t) {
  const x = rx * Math.cos(rad(t)), y = ry * Math.sin(rad(t));
  return [C + x * Math.cos(rad(rot)) - y * Math.sin(rad(rot)), C + x * Math.sin(rad(rot)) + y * Math.cos(rad(rot))];
}
/** G-Pfad um die Mitte, Radius r. */
function gPath(r, barEnd) {
  const [sx, sy] = onCircle(r, -38);
  return `M ${sx} ${sy} A ${r} ${r} 0 1 0 ${C + r} ${C} L ${barEnd} ${C}`;
}

/** G dünn: feine Linie, eleganter. */
function gThin(o = {}) {
  const [mx, my] = onCircle(330, -40);
  return wrap(`<path d="${gPath(270, 590)}" fill="none" stroke="${o.planet || '#FF3030'}" stroke-width="58" stroke-linecap="round" stroke-linejoin="round"/>
<circle cx="${mx}" cy="${my}" r="38" fill="${ringColor(o)}"/>`, o.bg);
}

/** G weiß, Mond rot. */
function gWhite(o = {}) {
  const [mx, my] = onCircle(345, -42);
  return wrap(`<path d="${gPath(260, 600)}" fill="none" stroke="${ringColor(o)}" stroke-width="96" stroke-linecap="round" stroke-linejoin="round"/>
<circle cx="${mx}" cy="${my}" r="62" fill="${planetFill(o)}"/>`, o.bg);
}

/** G mit Planetenring. */
function gRing(o = {}) {
  const ring = ringParts({ rx: 420, ry: 104, rot: -20, color: ringColor(o), width: 26, gap: o.gap, gapWidth: 56 });
  return wrap(`${ring.back}<path d="${gPath(230, 580)}" fill="none" stroke="${o.planet || '#FF3030'}" stroke-width="92" stroke-linecap="round" stroke-linejoin="round"/>${ring.front}`, o.bg);
}

/** G-Planet: rote Kugel, das G ist herausgeschnitten, Mond daneben. */
function gPlanet(o = {}) {
  const [mx, my] = onCircle(380, -45);
  const cut = o.bg === 'none' ? '#000' : DARK;
  return wrap(`<circle cx="512" cy="512" r="290" fill="${planetFill(o)}"/>
<path d="${gPath(165, 560)}" fill="none" stroke="${cut}" stroke-width="66" stroke-linecap="round" stroke-linejoin="round"/>
<circle cx="${mx}" cy="${my}" r="42" fill="${ringColor(o)}"/>`, o.bg);
}

/** G aus Licht: das G als glühender Ereignishorizont. */
function gGlow(o = {}) {
  const red = o.planet || '#FF3030';
  const [mx, my] = onCircle(330, -40);
  return wrap(`${GLOW('gg', 30)}<path d="${gPath(260, 590)}" fill="none" stroke="${red}" stroke-width="90" stroke-linecap="round" stroke-linejoin="round" filter="url(#gg)" opacity="0.9"/>
<path d="${gPath(260, 590)}" fill="none" stroke="${red}" stroke-width="40" stroke-linecap="round" stroke-linejoin="round"/>
<circle cx="${mx}" cy="${my}" r="30" fill="${ringColor(o)}"/>`, o.bg);
}

/** Ereignishorizont: nur der glühende Ring. */
function eventHorizon(o = {}) {
  const red = o.planet || '#FF3030';
  return wrap(`${GLOW('eh', 34)}<circle cx="512" cy="512" r="250" fill="none" stroke="${red}" stroke-width="70" filter="url(#eh)"/>
<circle cx="512" cy="512" r="240" fill="#000" stroke="${red}" stroke-width="22"/>`, o.bg);
}

/** Schwarzes Loch mit weißer Akkretionsscheibe. */
function blackHoleDisk(o = {}) {
  const red = o.planet || '#FF3030';
  const ring = ringParts({ rx: 410, ry: 80, rot: -14, color: ringColor(o), width: 24, gap: 'none' });
  return wrap(`${GLOW('bd', 26)}${ring.back}
<circle cx="512" cy="512" r="200" fill="none" stroke="${red}" stroke-width="44" filter="url(#bd)"/>
<circle cx="512" cy="512" r="190" fill="#000" stroke="${red}" stroke-width="18"/>${ring.front}`, o.bg);
}

/** Finsternis: ein dunkler Körper schiebt sich vor den roten Planeten. */
function eclipse(o = {}) {
  const red = o.planet || '#FF3030';
  return wrap(`${GLOW('ec', 22)}<circle cx="545" cy="545" r="250" fill="${red}" filter="url(#ec)" opacity="0.8"/>
<circle cx="545" cy="545" r="240" fill="${planetFill(o)}"/>
<circle cx="470" cy="470" r="236" fill="#050506"/>`, o.bg);
}

/** Orbit flach: einfarbiger Planet, dünner, flacher Ring. */
function orbitFlat(o = {}) {
  const ring = ringParts({ rx: 410, ry: 86, rot: -28, color: ringColor(o), width: 20, gap: o.gap, gapWidth: 40 });
  return wrap(`${ring.back}<circle cx="512" cy="512" r="200" fill="${o.planet || '#FF3030'}"/>${ring.front}`, o.bg);
}

/** Orbit mit Mond auf dem Ring. */
function orbitMoon(o = {}) {
  const ring = ringParts({ color: ringColor(o), gap: o.gap });
  const [mx, my] = onEllipse(390, 108, -22, 55);
  return wrap(`${ring.back}<circle cx="512" cy="512" r="200" fill="${planetFill(o)}"/>${ring.front}
<circle cx="${mx}" cy="${my}" r="44" fill="${o.planet ? ringColor(o) : '#FF3030'}" stroke="${o.bg === 'none' ? 'none' : DARK}" stroke-width="16"/>`, o.bg);
}

/** Dunkler Planet: schwarze Kugel mit rotem Rand und rotem Ring. */
function darkPlanet(o = {}) {
  const red = o.planet || '#FF3030';
  const ring = ringParts({ color: red, width: 26, gap: o.bg === 'none' ? 'none' : DARK, gapWidth: 50 });
  return wrap(`${GLOW('dp', 18)}${ring.back}<circle cx="512" cy="512" r="212" fill="none" stroke="${red}" stroke-width="30" filter="url(#dp)" opacity="0.7"/>
<circle cx="512" cy="512" r="205" fill="#000" stroke="${red}" stroke-width="14"/>${ring.front}`, o.bg);
}

/** Linienzeichnung: Planet und Ring als rote Konturen (gewähltes App-Icon).
 *  Arbeitet mit Masken statt dunkler Füllungen, damit es auch auf transparentem Grund
 *  (Dunkel- und Getönt-Variante) stimmt. */
function orbitLine(o = {}) {
  const red = o.planet || '#FF3030';
  const rx = 400, ry = 104, rot = -22, width = 30, gapWidth = 74, radius = 200;
  const ellipse = (stroke, w, clip) => `<ellipse rx="${rx}" ry="${ry}" fill="none" stroke="${stroke}" stroke-width="${w}" clip-path="url(#${clip})"/>`;
  const turned = (inner) => `<g transform="translate(512 512) rotate(${rot})">${inner}</g>`;
  return wrap(`<defs>
<mask id="outsidePlanet" maskUnits="userSpaceOnUse" x="0" y="0" width="1024" height="1024">
 <rect width="1024" height="1024" fill="#fff"/><circle cx="512" cy="512" r="${radius + width / 2}" fill="#000"/>
</mask>
<mask id="besideRing" maskUnits="userSpaceOnUse" x="0" y="0" width="1024" height="1024">
 <rect width="1024" height="1024" fill="#fff"/>${turned(ellipse('#000', gapWidth, 'front'))}
</mask></defs>
<g mask="url(#outsidePlanet)">${turned(ellipse(red, width, 'back'))}</g>
<circle cx="512" cy="512" r="${radius}" fill="none" stroke="${red}" stroke-width="${width}" mask="url(#besideRing)"/>
${turned(ellipse(red, width, 'front'))}`, o.bg);
}

Object.assign(module.exports, { gThin, gWhite, gRing, gPlanet, gGlow, eventHorizon, blackHoleDisk, eclipse, orbitFlat, orbitMoon, darkPlanet, orbitLine });
