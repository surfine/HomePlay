import { mkdir, rm, cp, writeFile } from 'node:fs/promises';
import { existsSync, readFileSync, readdirSync } from 'node:fs';
import { createHash } from 'node:crypto';
import { fileURLToPath } from 'node:url';
import path from 'node:path';
import { copy as rawCopy, origin, github, notice, releaseDownload, betaDownload, FACES, FINISHES, LANGS } from './content.mjs';
import { history as rawHistory, HISTORY_SLUG } from './history.mjs';
import { preview as rawPreview, PREVIEW_SLUG } from './preview.mjs';
import { previewPage } from './preview-page.mjs';

// ── 中文排版（規則見 site/typography.md）──────────────────────────────
// 1) 產品名內部的空格改成不斷行空格：換行不可以拆「System 6」「Smart Stack」。
//    只保護短名（最小寬度放得下）；外側仍是普通空格，所以整組仍可換行。
// 2) 數字與中文量詞之間也不斷行：「10 款」不要變成「10」在上一行、「款」在下一行。
// 文案裡的中英邊界是真正的空格，由 scripts/typography.mjs 檢查，不在這裡動。
const NBSP = '\u00a0';
const BRANDS = ['System 6', 'Smart Stack', 'Liquid Glass', 'Apple Vision', 'HomePlay Home', 'CarPlay Ultra', 'Mac App Store'];
const CN_UNITS = '款章秒分鐘小時天年個種類層位件張台支項步格度套';
const typo = (v) => {
  if (typeof v === 'string') {
    let s = v;
    for (const b of BRANDS) if (s.includes(b)) s = s.split(b).join(b.replaceAll(' ', NBSP));
    if (/[\u3400-\u9fff]/.test(s)) s = s.replace(new RegExp(`(\\d+)\\s+([${CN_UNITS}])`, 'g'), `$1${NBSP}$2`);
    return s;
  }
  if (Array.isArray(v)) return v.map(typo);
  if (v && typeof v === 'object') return Object.fromEntries(Object.entries(v).map(([k, x]) => [k, typo(x)]));
  return v;
};
const copy = typo(rawCopy);
const history = typo(rawHistory);
const preview = typo(rawPreview);

const root = fileURLToPath(new URL('../', import.meta.url));
const dist = path.join(root, 'dist');
// 每種語言用自己語言的屏幕渲染（render-media.py --lang en 拍到 renders/en/）；還沒拍的語言退回中文那套。
let R = '/media/renders/';
const rendersFor = (c) => (existsSync(path.join(path.dirname(fileURLToPath(import.meta.url)), '..', 'public', c.renders, 'face-idle.webp')) ? c.renders : '/media/renders/');
const esc = (s) => s.replaceAll('&', '&amp;').replaceAll('"', '&quot;').replaceAll('<', '&lt;');
const attr = esc;
// 轉成 <script type="application/json"> 內容：避開 </script> 與 <!--
const json = (o) => JSON.stringify(o).replaceAll('<', '\\u003c').replaceAll('&', '\\u0026');

// 渲染圖的像素尺寸（寬高屬性防版面位移）。
// 圖片寬高從 WebP 檔頭讀（兩種語言各拍一套，尺寸可能差幾個像素），避免版面跳動。
function webpSize(file) {
  const b = readFileSync(file);
  const kind = b.toString('ascii', 12, 16);
  if (kind === 'VP8X') return [1 + b.readUIntLE(24, 3), 1 + b.readUIntLE(27, 3)];
  if (kind === 'VP8L') { const v = b.readUInt32LE(21); return [(v & 0x3fff) + 1, ((v >> 14) & 0x3fff) + 1]; }
  return [b.readUInt16LE(26) & 0x3fff, b.readUInt16LE(28) & 0x3fff];
}
function sizesFor(dir) {
  const at = (n) => webpSize(path.join(path.dirname(fileURLToPath(import.meta.url)), '..', 'public', dir, n));
  return {
    face: at('face-idle.webp'), finish: at('finish-g4.webp'),
    spin: at('spin/00.webp'), apart: at('view-apart.webp'),
    moment: Object.fromEntries(['hello.webp', 'ambient-night.webp', 'asleep-night.webp'].map((m) => [m, at(m)])),
    style: at('style-island.webp'),
  };
}
let SIZE;
// /media/* 快取一天：網址後面加內容雜湊，檔案一換網址就換，不會被邊緣快取卡住舊圖。
const mediaRoot = path.join(path.dirname(fileURLToPath(import.meta.url)), '..', 'public');
const versions = new Map();
const version = (p) => {
  if (!versions.has(p)) {
    const f = path.join(mediaRoot, p);
    versions.set(p, existsSync(f) && !p.endsWith('/') ? createHash('sha256').update(readFileSync(f)).digest('hex').slice(0, 10) : '');
  }
  return versions.get(p);
};
const bust = (html) => html.replace(/\/media\/[^"'?\s)]+/g, (m) => (version(m) ? `${m}?v=${version(m)}` : m));
const assetVersion = (name) => createHash('sha256').update(readFileSync(path.join(root, name))).digest('hex').slice(0, 10);
const CSS_V = assetVersion('style.css');
const JS_V = assetVersion('app.js');
// 小工具往事的展品：每個年代一組 exhibits/<id>.{js,css,strings.json}，建置時和 history.css / history.js 串成一份。
const EXHIBITS = path.join(root, 'exhibits');
const exFiles = (ext) => (existsSync(EXHIBITS) ? readdirSync(EXHIBITS).filter((f) => f.endsWith(ext)).sort().map((f) => path.join(EXHIBITS, f)) : []);
// 2.0 的設計系統（preview.css）排在最前面：同一套膠囊導覽、標記與夕照漸層，少一個阻擋渲染的請求
const HIST_CSS = [path.join(root, 'preview.css'), path.join(root, 'history.css'), ...exFiles('.css')].map((f) => readFileSync(f, 'utf8')).join('\n');
const HIST_JS = [path.join(root, 'history.js'), ...exFiles('.js')].map((f) => readFileSync(f, 'utf8')).join('\n;\n');
const EX_STRINGS = Object.fromEntries(exFiles('.strings.json').map((f) => [path.basename(f, '.strings.json'), JSON.parse(readFileSync(f, 'utf8'))]));
const hashOf = (t) => createHash('sha256').update(t).digest('hex').slice(0, 10);
const HCSS_V = hashOf(HIST_CSS);
const HJS_V = hashOf(HIST_JS);
const PCSS_V = assetVersion('preview.css');   // 2.0 Preview 頁自己的樣式與互動（preview-page.mjs）
const HOME_CSS_V = assetVersion('home.css');    // 首頁自己的樣式（在 pv 設計系統上）
const PJS_V = assetVersion('preview.js');
// app.js 動態載入的渲染圖：把這一頁那套圖的版本號交給它
// 鍵是相對於這套渲染圖目錄的檔名（含 spin/NN.webp）。
const webpsIn = (dir, sub = '') => (existsSync(path.join(mediaRoot, dir, sub)) ? readdirSync(path.join(mediaRoot, dir, sub)).filter((f) => f.endsWith('.webp')).map((f) => sub + f) : []);
const rendersVersions = (dir) => JSON.stringify(Object.fromEntries([...webpsIn(dir), ...webpsIn(dir, 'spin/'), ...webpsIn(dir, 'fx/')].map((f) => [f, version(dir + f)])));
// 開機 hello 逐格（不分語言）
const HELLO = '/media/renders/hello/';
const helloVersions = () => JSON.stringify(Object.fromEntries(webpsIn(HELLO).map((f) => [f, version(HELLO + f)])));
const SPIN_FRAMES = 36;
const SW = { g4: 'sw-g4', silver: 'sw-silver', starlight: 'sw-starlight', rose: 'sw-rose', gray: 'sw-gray' };
const fill = (tpl, k, v) => tpl.replace(`{${k}}`, v);
const alternates = LANGS.map((l) => ({ hreflang: l.code, href: origin + l.path }));
const stripTags = (h) => h.replace(/<[^>]+>/g, '');
const otherLangs = (c) => LANGS.filter((l) => l.key !== c.lang);

function head(c, { title, description, canonicalPath, image, imageAlt, ld: ldOverride, preload = true, suffix = '', ogTitle = c.ogTitle, keywords = c.keywords, ogType = 'website' }) {
  const url = origin + canonicalPath;
  const img = origin + image;
  const others = otherLangs(c);
  const ld = {
    '@context': 'https://schema.org',
    '@graph': [
      { '@type': 'WebSite', '@id': `${origin}/#website`, name: c.siteName, url, inLanguage: c.htmlLang },
      {
        '@type': 'SoftwareSourceCode', name: 'HomePlay', description: c.description, codeRepository: github,
        programmingLanguage: 'Swift', runtimePlatform: 'macOS 14 or later', license: 'https://spdx.org/licenses/GPL-3.0-or-later.html',
        image: img, url, inLanguage: c.htmlLang,
      },
      {
        '@type': 'FAQPage', inLanguage: c.htmlLang,
        mainEntity: c.faq.map(([q, a]) => ({ '@type': 'Question', name: stripTags(q), acceptedAnswer: { '@type': 'Answer', text: stripTags(a) } })),
      },
    ],
  };
  const alts = LANGS.map((l) => ({ hreflang: l.code, href: origin + l.path + suffix }));
  return `<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>${esc(title)}</title>
<meta name="description" content="${attr(description)}">
<meta name="keywords" content="${attr(keywords)}">
<meta name="robots" content="index,follow,max-image-preview:large">
<meta name="color-scheme" content="light dark">
<meta name="theme-color" content="#eceef1" media="(prefers-color-scheme: light)">
<meta name="theme-color" content="#0f1114" media="(prefers-color-scheme: dark)">
<link rel="canonical" href="${url}">
${alts.map((a) => `<link rel="alternate" hreflang="${a.hreflang}" href="${a.href}">`).join('\n')}
<link rel="alternate" hreflang="x-default" href="${origin}/${suffix}">
<link rel="icon" href="/media/favicon.ico" sizes="any">
<link rel="icon" type="image/png" sizes="32x32" href="/media/favicon-32.png">
<link rel="icon" type="image/png" sizes="16x16" href="/media/favicon-16.png">
<link rel="icon" type="image/png" sizes="192x192" href="/media/icon-192.png">
<link rel="apple-touch-icon" sizes="180x180" href="/media/apple-touch-icon.png">
${preload ? `<link rel="preload" as="image" href="${R}face-idle.webp" fetchpriority="high">\n` : ''}<meta property="og:type" content="${ogType}">
<meta property="og:site_name" content="${c.siteName}">
<meta property="og:title" content="${attr(ogTitle)}">
<meta property="og:description" content="${attr(description)}">
<meta property="og:url" content="${url}">
<meta property="og:locale" content="${c.locale}">
${others.map((o) => `<meta property="og:locale:alternate" content="${o.locale}">`).join('\n')}
<meta property="og:image" content="${img}">
<meta property="og:image:type" content="image/jpeg">
<meta property="og:image:width" content="1200">
<meta property="og:image:height" content="630">
<meta property="og:image:alt" content="${attr(imageAlt)}">
<meta name="twitter:card" content="summary_large_image">
<meta name="twitter:title" content="${attr(ogTitle)}">
<meta name="twitter:description" content="${attr(description)}">
<meta name="twitter:image" content="${img}">
<meta name="twitter:image:alt" content="${attr(imageAlt)}">
<script type="application/ld+json">${json(ldOverride || ld)}</script>
<link rel="stylesheet" href="/style.css?v=${CSS_V}">`;
}

function petImg(name, prefix, size, { on = false, lazy = false, priority = false, alt = '' } = {}) {
  return `<img${on ? ' class="on"' : ''} src="${R}${prefix}${name}.webp" data-name="${name}" width="${size[0]}" height="${size[1]}" alt="${alt}" decoding="async"${priority ? ' fetchpriority="high"' : ''}${lazy ? ' loading="lazy"' : ''}>`;
}

// 品牌的眼睛：照產品的 👀 語言——白色球面眼白、琥珀虹膜、深棕瞳孔、左上大高光；
// 閉眼仍用唐老鴨式的短下彎眼瞼線。瞳孔與眼皮由 app.js 用 transform 驅動。
// 照 Apple Color Emoji 的 👀 取樣：純白眼白、沿邊一圈枕形灰；虹膜上棕下金、大瞳孔深棕、左上一顆高光
const eye = (cx, cy) => `<g class="eye" data-cx="${cx}" data-cy="${cy}"><ellipse cx="${cx}" cy="${cy}" rx="36" ry="52" fill="url(#eye-sclera)"/><g class="pupil"><circle cx="${cx}" cy="${cy}" r="19.4" fill="url(#eye-iris)" stroke="#3c1b00" stroke-width="1.1" stroke-opacity=".9"/><circle cx="${cx}" cy="${cy}" r="12.4" fill="#291201"/><circle cx="${cx - 7.3}" cy="${cy - 10.9}" r="5.8" fill="#fff"/></g><path class="lid" d="M ${cx - 24} ${cy + 10} Q ${cx} ${cy + 26} ${cx + 24} ${cy + 10}" fill="none" stroke="#15181c" stroke-width="4.6" stroke-linecap="round" opacity="0"/></g>`;

// 亮點卡上的小動畫（純 SVG＋CSS；減少動態效果時靜止）
const MOTIF = {
  cable: `<svg viewBox="0 0 120 80" aria-hidden="true" focusable="false"><rect x="14" y="10" width="30" height="56" rx="7" class="m-line"/><path d="M29 66 V74" class="m-line"/><path class="m-cable" d="M29 74 C 29 78 40 78 52 70"/><g class="m-waves"><path d="M70 30 a 18 18 0 0 1 0 22"/><path d="M80 24 a 28 28 0 0 1 0 34"/><path d="M90 18 a 38 38 0 0 1 0 46"/></g></svg>`,
  faces: `<svg viewBox="0 0 120 80" aria-hidden="true" focusable="false"><rect x="18" y="16" width="84" height="48" rx="24" class="m-pill"/><g class="m-blink"><ellipse cx="50" cy="40" rx="10" ry="14" class="m-white"/><ellipse cx="72" cy="40" rx="10" ry="14" class="m-white"/><circle cx="46" cy="42" r="5.5" class="m-iris"/><circle cx="68" cy="42" r="5.5" class="m-iris"/></g></svg>`,
  siri: `<svg viewBox="0 0 120 80" aria-hidden="true" focusable="false"><rect x="10" y="22" width="40" height="36" rx="8" class="m-key m-press"/><text x="30" y="45" class="m-cap">F5</text><g class="m-wave">${[0, 1, 2, 3, 4, 5].map((i) => `<rect x="${62 + i * 9}" y="28" width="5" height="24" rx="2.5" class="w${i}"/>`).join('')}</g></svg>`,
  tiles: `<svg viewBox="0 0 120 80" aria-hidden="true" focusable="false"><rect x="16" y="12" width="40" height="40" rx="11" class="m-line"/><rect x="64" y="12" width="40" height="18" rx="9" class="m-pill"/><rect x="64" y="36" width="40" height="16" rx="8" class="m-line"/><rect x="16" y="58" width="88" height="10" rx="5" class="m-line"/></svg>`,
  keys: `<svg viewBox="0 0 120 80" aria-hidden="true" focusable="false">${['F7', 'F8', 'F9'].map((k, i) => `<g class="${i === 1 ? 'm-press' : ''}"><rect x="${8 + i * 36}" y="22" width="32" height="36" rx="7" class="m-key"/><text x="${24 + i * 36}" y="45" class="m-cap">${k}</text></g>`).join('')}</svg>`,
};

function page(c) {
  R = rendersFor(c);
  SIZE = sizesFor(R);
  const brand = `<a class="brand" href="${c.path}"><img src="/media/icon-192.png" width="26" height="26" alt="">HomePlay</a>`;
  const langLinks = otherLangs(c).map((l) => `<a href="${l.path}" hreflang="${l.code}" lang="${l.code}">${l.label}</a>`).join('');
  const first = Object.keys(c.faceNames)[0];
  const rowFace = c.rows[0][0];
  const i18n = {
    faceNames: c.faceNames, heroLabel: c.heroLabel, facesLabel: c.facesLabel,
    apart: c.apart, together: c.together, apartAlt: c.apartAlt, spinLabel: c.spinLabel, copyCode: c.copyCode, copied: c.copied,
  };
  // 段落開頭：小標（eyebrow）＋大標＋導言，與 2.0／往事頁同一個節奏
  const head2 = (eyebrow, title, lede, id) => `<div class="pv-head rv">${eyebrow ? `<p class="pv-eyebrow">${eyebrow}</p>` : ''}<h2${id ? ` id="${id}"` : ''}>${title}</h2>${lede ? `<p class="pv-lede">${lede}</p>` : ''}</div>`;
  const dir20 = `/media/2.0/${c.lang}/`;
  return `<!doctype html>
<html lang="${c.htmlLang}">
<head>
${head(c, { title: c.title, description: c.description, canonicalPath: c.path, image: c.og, imageAlt: c.ogAlt })}
<link rel="stylesheet" href="/preview.css?v=${PCSS_V}">
<link rel="stylesheet" href="/home.css?v=${HOME_CSS_V}">
</head>
<body class="pv home" data-renders="${R}" data-renders-v='${rendersVersions(R)}' data-hello="${HELLO}" data-hello-v='${helloVersions()}'>
<img class="share-fallback" src="/media/share-square.jpg" width="512" height="512" alt="" hidden loading="lazy" fetchpriority="low">
<a class="skip" href="#main">${c.skip}</a>
<header class="pv-bar"><div class="wrap">
  ${brand}
  <nav class="pv-nav" aria-label="${attr(c.navLabel)}"><span class="pv-nav-eyes" aria-hidden="true">👀</span><i class="pv-nav-thumb" aria-hidden="true"></i><a class="home-nav-new" href="${c.path}${PREVIEW_SLUG}">${preview[c.lang].homeNav}</a>${c.nav.map(([id, t]) => `<a href="#${id}">${t}</a>`).join('')}<a class="pv-nav-out" href="${c.path}${HISTORY_SLUG}">${history[c.lang].navLink}</a></nav>
  <div class="end"><nav class="langs" aria-label="${attr(c.langLabel)}">${langLinks}</nav></div>
</div></header>
<main id="main" tabindex="-1">

<section class="home-hero" id="top" aria-labelledby="home-h1"><div class="wrap home-hero-grid">
  <div class="pv-hero-copy home-hero-copy">
    <a class="home-new" href="${c.path}${PREVIEW_SLUG}"><span class="pv-badge">${c.heroNew.badge}</span><span class="home-new-t">${c.heroNew.text}</span></a>
    <h1 id="home-h1">${c.h1}</h1>
    <p class="pv-hero-lede">${c.lede}</p>
    <div class="pv-ctas"><a class="btn btn-primary" href="${releaseDownload}">${c.download}</a><a class="btn btn-ghost" href="${github}">${c.viewSource}</a></div>
    <p class="home-hero-note">${c.heroNote}</p>
  </div>
  <div class="home-hero-pet">
    <div class="pet hero-pet" id="hero-pet" role="img" aria-label="${attr(fill(c.heroLabel, 'face', c.faceNames[first]))}" data-prefix="face-" data-names="${FACES.join(' ')}" data-first="idle" data-w="${SIZE.face[0]}" data-h="${SIZE.face[1]}" data-blink="auto" data-glance="auto">
      ${petImg('idle', 'face-', SIZE.face, { on: true, priority: true })}
    </div>
  </div>
</div></section>

<section class="pv-sec home-highlights" id="highlights"><div class="wrap">
  ${head2(c.secEyebrow.highlights, c.highlightsTitle, c.highlightsLede)}
  <ul class="home-cards" role="list">
    ${c.highlights.map(([k, t, sub, body]) => `<li class="pv-card home-card rv"><div class="home-card-media" aria-hidden="true">${MOTIF[k]}</div><div class="home-card-text"><h3>${t}</h3><p class="home-card-sub">${sub}</p><p>${body}</p></div></li>`).join('\n    ')}
  </ul>
</div></section>

<section class="pv-sec home-film" id="film"><div class="wrap">
  ${head2(c.secEyebrow.film, c.filmTitle, c.filmLede)}
  <figure class="home-film-fig rv">
    <video class="home-film-video" controls playsinline preload="none" loading="lazy" poster="/media/film/poster.webp" width="1920" height="1080" aria-label="${attr(c.filmLabel)}"><source src="/media/film/homeplay-44s.mp4" type="video/mp4"></video>
    <figcaption><a href="https://www.bilibili.com/video/BV1rTnz6YEmM/">${c.filmBili}</a></figcaption>
  </figure>
</div></section>

<section class="pv-sec home-why" id="why"><div class="wrap home-why-grid">
  <div class="home-why-text">
    ${head2(c.secEyebrow.why, c.essayTitle, c.essayLede)}
    <p class="home-essay-close rv">${c.essayClose}</p>
  </div>
  <div class="home-why-eyes rv">
    <div class="eyes-card" id="eyes" role="img" aria-label="${attr(c.eyesLabel)}">
      <svg viewBox="0 0 300 300" aria-hidden="true" focusable="false"><defs><radialGradient id="eye-sclera" cx="50%" cy="50%" r="50%"><stop offset="0" stop-color="#fff"/><stop offset=".8" stop-color="#fdfdfd"/><stop offset=".89" stop-color="#e6e6e6"/><stop offset=".955" stop-color="#c2c2c2"/><stop offset="1" stop-color="#949494"/></radialGradient><linearGradient id="eye-iris" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#5a2a00"/><stop offset=".42" stop-color="#683900"/><stop offset=".62" stop-color="#7a4800"/><stop offset=".8" stop-color="#b78600"/><stop offset=".92" stop-color="#e2ab00"/><stop offset="1" stop-color="#d9a400"/></linearGradient></defs>${eye(98, 142)}${eye(202, 142)}</svg>
    </div>
    <p class="home-eyes-hint">${c.eyesHint}</p>
  </div>
</div></section>

<section class="pv-sec pv-dark home-faces" id="faces" aria-labelledby="faces-t"><div class="wrap home-faces-grid">
  <div class="home-faces-stick"><div class="pet still" id="face-pet" role="img" aria-label="${attr(fill(c.facesLabel, 'face', c.faceNames[rowFace]))}" data-prefix="face-" data-names="${FACES.join(' ')}" data-first="${rowFace}" data-w="${SIZE.face[0]}" data-h="${SIZE.face[1]}" data-blink="auto" data-glance="auto">
    ${petImg(rowFace, 'face-', SIZE.face, { on: true, lazy: true })}
  </div></div>
  <div class="home-faces-list">
    ${head2(c.secEyebrow.faces, c.facesTitle, c.facesLede, 'faces-t')}
    <div class="rows" id="rows">
${c.rows.map(([f, t, r], i) => `      <button type="button" class="row rv${i ? '' : ' on'}" aria-pressed="${i === 0}" data-face="${f}"><span class="t">${t}</span><span class="r">${r}</span></button>`).join('\n')}
    </div>
  </div>
</div></section>

<section class="pv-sec home-styles" id="styles"><div class="wrap">
  ${head2(c.secEyebrow.styles, c.stylesTitle, c.stylesLede)}
  <ul class="home-style-grid" role="list">
    ${c.styles.map(([k, name]) => `<li class="rv"><figure><img src="${R}style-${k}.webp" width="${SIZE.style[0]}" height="${SIZE.style[1]}" alt="${attr(name)}" loading="lazy" decoding="async"><figcaption>${name}</figcaption></figure></li>`).join('\n    ')}
  </ul>
</div></section>

<section class="pv-sec pv-dark home-carplay" id="carplay"><div class="wrap">
  ${head2(c.secEyebrow.carplay, c.carplayTitle, c.carplayLede)}
  <div class="path rv" role="group" aria-label="${attr(c.pathLabel)}">
    ${c.flow.map(([b, s2], i) => `${i ? '<div class="link" aria-hidden="true"><i class="dot"></i><i class="dot d2"></i><i class="dot back"></i></div>' : ''}<div class="node"><b>${b}</b><span>${s2}</span></div>`).join('\n    ')}
  </div>
  <div class="first-use rv">
    <h3>${c.firstStepsTitle}</h3>
    <ol>
      ${c.firstSteps.map((t) => `<li>${t}</li>`).join('\n      ')}
    </ol>
  </div>
</div></section>

<section class="pv-sec home-spin" id="spin"><div class="wrap">
  ${head2(c.secEyebrow.spin, c.spinTitle, c.spinLede)}
  <div class="spin-stage rv" id="spin-stage" tabindex="0" role="img" aria-label="${attr(c.spinLabel)}" data-frames="${SPIN_FRAMES}">
    <img class="spin-still" src="${R}spin/00.webp" width="${SIZE.spin[0]}" height="${SIZE.spin[1]}" alt="" loading="lazy" decoding="async">
    <canvas class="spin-canvas" aria-hidden="true"></canvas>
    <img class="spin-apart" src="${R}view-apart.webp" width="${SIZE.apart[0]}" height="${SIZE.apart[1]}" alt="" loading="lazy" decoding="async">
  </div>
  <p class="spin-hint" id="spin-hint">${c.spinHint}</p>
  <div class="spin-actions"><button type="button" class="pv-pill" id="apart-btn" aria-pressed="false">${c.apart}</button></div>
  <div class="apart-parts">
    <p class="apart-note">${c.apartNote}</p>
    <ol>${c.apartParts.map((p2, i) => `<li><span>${i + 1}</span>${p2}</li>`).join('')}</ol>
  </div>
</div></section>

<section class="pv-sec home-run" id="run"><div class="wrap home-run-wrap">
  ${head2(c.secEyebrow.run, c.runTitle, c.runLede)}
  <div class="dl rv"><a class="btn btn-primary" href="${releaseDownload}">${c.download}</a><p class="dl-note">${c.downloadNote}</p></div>
  <details class="build rv">
    <summary>${c.buildTitle}</summary>
    <ul>
      ${c.runList.map((t) => `<li>${t}</li>`).join('\n      ')}
    </ul>
    <div class="code"><pre><code>${c.code.map(([k, t]) => (k ? `<span class="c">${esc(t)}</span>` : esc(t))).join('\n')}</code></pre><button type="button" class="copy" id="copy" aria-live="polite" hidden>${c.copyCode}</button></div>
  </details>
</div></section>

<section class="pv-sec home-faq" id="faq"><div class="wrap home-faq-wrap">
  <h2 class="rv">${c.faqTitle}</h2>
  <div class="faq-list">
    ${c.faq.map(([q, a], i) => `<details class="rv"${i ? '' : ' open'}><summary>${q}</summary><p>${a}</p></details>`).join('\n    ')}
  </div>
</div></section>

<section class="pv-sec home-dev" id="dev"><div class="wrap">
  <figure class="dev-card rv">
    <div class="dev-eyes" aria-hidden="true">👀</div>
    <h2>${c.devTitle}</h2>
    <blockquote>${c.dev.map((t) => `<p>${t}</p>`).join('')}</blockquote>
    <figcaption>${c.devSign}</figcaption>
  </figure>
</div></section>

<section class="pv-sec pv-dark home-more" id="more" aria-labelledby="more-t"><div class="wrap">
  ${head2(c.secEyebrow.more, c.moreTitle, '', 'more-t')}
  <div class="home-more-grid">
    <article class="home-more-card rv">
      <div class="home-more-media"><picture class="home-more-shot"><source type="image/avif" srcset="${dir20}home-light-480.avif 480w, ${dir20}home-light-960.avif 960w" sizes="(max-width: 820px) 70vw, 380px"><img src="${dir20}home-light-480.webp" srcset="${dir20}home-light-480.webp 480w, ${dir20}home-light-960.webp 960w" sizes="(max-width: 820px) 70vw, 380px" width="960" height="960" alt="${attr(preview[c.lang].heroAlt.home)}" loading="lazy" decoding="async"></picture></div>
      <div class="home-more-text">
        <p class="pv-eyebrow">${c.more20Eyebrow}</p>
        <h3>${c.more20Title}</h3>
        <p>${c.more20Body}</p>
        <div class="pv-ctas"><a class="btn btn-primary" href="${c.path}${PREVIEW_SLUG}">${c.more20Link}</a><a class="btn btn-ghost" href="${betaDownload}">${c.more20Beta}</a></div>
      </div>
    </article>
    <article class="home-more-card home-more-hist rv">
      <div class="home-more-media home-more-years"><ol class="pv-years" aria-hidden="true">${['1984', '1997', '2003', '2009', '2012', '2022', '2026'].map((y) => `<li>${y}</li>`).join('')}</ol></div>
      <div class="home-more-text">
        <p class="pv-eyebrow">${c.moreHistEyebrow}</p>
        <h3>${c.moreHistTitle}</h3>
        <p>${c.moreHistBody}</p>
        <div class="pv-ctas"><a class="btn btn-ghost" href="${c.path}${HISTORY_SLUG}">${c.moreHistLink}</a></div>
      </div>
    </article>
  </div>
</div></section>

</main>
<footer><div class="wrap"><span>${c.footer}</span><span class="links"><a href="${c.path}${HISTORY_SLUG}">${history[c.lang].navLink}</a><a href="${c.path}${PREVIEW_SLUG}">${preview[c.lang].homeNav}</a><a href="${github}">${c.footerLinks.github}</a><a href="${notice}">${c.footerLinks.notice}</a>${langLinks}</span></div></footer>
<script type="application/json" id="i18n">${json(i18n)}</script>
<script src="/app.js?v=${JS_V}" defer></script>
</body>
</html>
`;
}

// ── 小工具往事：一篇有出處的長文。三種語言同一個形狀，文案在 history.mjs。──
// 版面照首頁的頁首、頁尾與配色；正文放慢：窄欄、大行距，每章一個年代標、一句標題、短段落、緊接出處。
// 插圖還沒定稿，先用「插圖草案」框寫清楚要畫什麼；不放任何第三方截圖。
const ext = (u) => `<a href="${attr(u)}">`;
// 展品外框：標題、任務、舞台、螢幕報讀說明、即時狀態、操作說明。舞台內容由 exhibits/<id>.js 畫；
// 不開 JavaScript 時，舞台裡的 <noscript> 讀到同一段說明。
function exhibit(id, i, lang, h) {
  const all = EX_STRINGS[id]; if (!all) return '';
  const s = all[lang] || all.en;
  const no = String(i + 1).padStart(2, '0');
  return `<figure class="ex ex-${id}" id="ex-${id}" data-ex="${id}" aria-labelledby="ex-${id}-t">
    <div class="ex-head"><span class="ex-no">${no}</span><h3 id="ex-${id}-t">${s.title}</h3><button type="button" class="ex-reset" hidden>${h.reset}</button></div>
    <p class="ex-task">${s.task}</p>
    <div class="ex-stage" role="group" aria-labelledby="ex-${id}-t" aria-describedby="ex-${id}-sr"><noscript><p class="ex-noscript">${s.sr}</p></noscript></div>
    <p class="ex-sr" id="ex-${id}-sr">${s.sr}</p>
    <p class="ex-status" aria-live="polite">${s.idle || ''}</p>
    <figcaption class="ex-how">${s.how}</figcaption>
  </figure>`;
}
function historyPage(c, h) {
  R = rendersFor(c);
  const suffix = HISTORY_SLUG;
  const canonicalPath = c.path + suffix;
  const brand = `<a class="brand" href="${c.path}"><img src="/media/icon-192.png" width="26" height="26" alt="">HomePlay</a>`;
  const langLinks = otherLangs(c).map((l) => `<a href="${l.path}${suffix}" hreflang="${l.code}" lang="${l.code}">${l.label}</a>`).join('');
  const url = origin + canonicalPath;
  const ld = {
    '@context': 'https://schema.org',
    '@graph': [
      { '@type': 'WebSite', '@id': `${origin}/#website`, name: c.siteName, url: origin + c.path, inLanguage: c.htmlLang },
      {
        '@type': 'Article', headline: stripTags(h.h1), description: h.description, inLanguage: c.htmlLang, url,
        image: origin + c.og, dateModified: h.checked, author: { '@type': 'Organization', name: 'HomePlay', url: github },
        isPartOf: { '@id': `${origin}/#website` }, citation: h.sources.map(([, t, u]) => ({ '@type': 'CreativeWork', name: stripTags(t), url: u })),
      },
    ],
  };
  const chapter = (ch, i) => `<section class="ch" id="${ch.id}">
  <p class="ch-era"><span class="ch-no">${String(i + 1).padStart(2, '0')}</span>${ch.era}</p>
  <h2>${ch.title}</h2>
  ${ch.body.map((t) => `<p>${t}</p>`).join('\n  ')}
  ${ch.links.length ? `<details class="src-fold"><summary>${h.srcToggle.replace('{n}', ch.links.length)}</summary><p class="ch-src">${ch.links.map(([t, u]) => `${ext(u)}${t} ↗</a>`).join('')}</p></details>` : ''}
  ${ch.lesson ? `<aside class="lesson"><b>${h.lessonLabel}</b><p>${ch.lesson}</p></aside>` : ''}
  ${exhibit(ch.id, i, c.lang, h)}
</section>`;
  return `<!doctype html>
<html lang="${c.htmlLang}">
<head>
${head(c, { title: h.title, description: h.description, canonicalPath, image: `/media/og-history-${c.lang}.jpg`, imageAlt: h.ogAlt, ld, preload: false, suffix, ogTitle: h.ogTitle, keywords: h.keywords, ogType: 'article' })}
<link rel="stylesheet" href="/history.css?v=${HCSS_V}">
</head>
<body class="hist pv">
<img class="share-fallback" src="/media/share-square.jpg" width="512" height="512" alt="" hidden loading="lazy" fetchpriority="low">
<div class="read-bar" aria-hidden="true"><i></i></div>
<a class="skip" href="#main">${c.skip}</a>
<header class="pv-bar"><div class="wrap">
  ${brand}
  <nav class="pv-nav" aria-label="${attr(h.tocLabel)}"><span class="pv-nav-eyes" aria-hidden="true">👀</span><i class="pv-nav-thumb" aria-hidden="true"></i><a href="#contents">${h.tocLabel}</a><a href="#timeline">${h.timelineTitle}</a><a href="#sources">${h.sourcesTitle}</a><a class="pv-nav-out" href="${c.path}${PREVIEW_SLUG}">${preview[c.lang].homeNav}</a></nav>
  <div class="end"><nav class="langs" aria-label="${attr(c.langLabel)}">${langLinks}</nav></div>
</div></header>
<main id="main" tabindex="-1">
<article class="essay">

<section class="h-hero">
  <p class="pv-kicker"><span class="pv-badge">${h.kicker.split(' · ')[0].replace('HomePlay ', '')}</span>${h.kicker.split(' · ').slice(1).join(' · ')}</p>
  <h1>${h.h1}</h1>
  <p class="lede">${h.lede}</p>
  <p class="h-meta">${h.meta}</p>
  <ol class="era-strip" aria-label="${attr(h.stripLabel)}">
    ${h.chapters.map((ch) => `<li><a href="#${ch.id}"><b>${ch.year}</b><span>${ch.short}</span></a></li>`).join('\n    ')}
  </ol>
</section>

<nav class="h-toc" id="contents" aria-label="${attr(h.tocLabel)}">
  <h2>${h.tocLabel}</h2>
  <ol>${h.chapters.map((ch, i) => `<li><a href="#${ch.id}"><span>${String(i + 1).padStart(2, '0')}</span>${ch.title}</a></li>`).join('')}</ol>
</nav>

${h.chapters.map(chapter).join('\n\n')}

<section class="ch h-timeline" id="timeline">
  <h2>${h.timelineTitle}</h2>
  <p class="lede">${h.timelineLede}</p>
  <div class="tl-scroll"><table>
    <thead><tr>${h.timelineHead.map((t) => `<th scope="col">${t}</th>`).join('')}</tr></thead>
    <tbody>${h.timeline.map(([y, e, l]) => `<tr><th scope="row">${y}</th><td>${e}</td><td>${l}</td></tr>`).join('')}</tbody>
  </table></div>
</section>


${h.unsure.length ? `<section class="ch h-unsure" id="unsure">
  <h2>${h.unsureTitle}</h2>
  <details class="src-fold"><summary>${h.unsureToggle.replace('{n}', h.unsure.length)}</summary>
  <p class="lede">${h.unsureLede}</p>
  <ul>${h.unsure.map((t) => `<li>${t}</li>`).join('')}</ul>
  </details>
</section>` : ''}

<section class="ch h-sources" id="sources">
  <h2>${h.sourcesTitle}</h2>
  <details class="src-fold"><summary>${h.sourcesToggle.replace('{n}', h.sources.length)}</summary>
  <p class="lede">${h.sourcesLede}</p>
  <ol class="source-list">
    ${h.sources.map(([k, t, u, n]) => `<li><span class="src-kind">${k}</span>${ext(u)}${t} ↗</a><span class="src-note">${n}</span></li>`).join('\n    ')}
  </ol>
  </details>
  <p class="h-notice">${h.notice}</p>
</section>

<aside class="pv-cta h-next" aria-label="${attr(preview[c.lang].historyCta.label)}">
  <div><p class="pv-eyebrow">${preview[c.lang].historyCta.eyebrow}</p><h2>${preview[c.lang].historyCta.title}</h2><p>${preview[c.lang].historyCta.body}</p></div>
  <div class="pv-ctas"><a class="btn btn-primary" href="${c.path}${PREVIEW_SLUG}">${preview[c.lang].historyCta.link}</a></div>
</aside>

</article>
</main>
<footer><div class="wrap"><span>${c.footer}</span><span class="links"><a href="${c.path}">${h.home}</a><a href="${github}">${c.footerLinks.github}</a><a href="${notice}">${c.footerLinks.notice}</a>${langLinks}</span></div></footer>
<script type="application/json" id="hx-i18n">${json({ lang: c.lang, ui: h.exUi, ex: Object.fromEntries(Object.entries(EX_STRINGS).map(([k, v]) => [k, v[c.lang] || v.en])) })}</script>
<script src="/history.js?v=${HJS_V}" defer></script>
</body>
</html>
`;
}

function notFound() {
  const zh = copy['zh-Hant'], hans = copy['zh-Hans'], en = copy.en;
  return `<!doctype html>
<html lang="${zh.htmlLang}">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>${esc(zh.notFound.title)}</title>
<meta name="robots" content="noindex">
<meta name="color-scheme" content="light dark">
<link rel="icon" href="/media/favicon.ico" sizes="any">
<link rel="icon" type="image/png" sizes="32x32" href="/media/favicon-32.png">
<link rel="icon" type="image/png" sizes="16x16" href="/media/favicon-16.png">
<link rel="icon" type="image/png" sizes="192x192" href="/media/icon-192.png">
<link rel="stylesheet" href="/style.css?v=${CSS_V}">
</head>
<body class="nf">
<main class="nf-main">
<img src="/media/icon-192.png" width="72" height="72" alt="">
<h1>${zh.notFound.h1}</h1>
<p>${zh.notFound.body}</p>
<p lang="zh-Hans" class="nf-en">${hans.notFound.h1}<br>${hans.notFound.body}</p>
<p lang="en" class="nf-en">${en.notFound.h1} ${en.notFound.body}</p>
<p class="ctas"><a class="btn btn-primary" href="${zh.notFound.homeHref}">${zh.notFound.home}</a><a class="btn btn-ghost" lang="zh-Hans" href="${hans.notFound.homeHref}">${hans.notFound.home}</a><a class="btn btn-ghost" lang="en" href="${en.notFound.homeHref}">${en.notFound.home}</a></p>
</main>
</body>
</html>
`;
}

await rm(dist, { recursive: true, force: true });
await mkdir(dist, { recursive: true });
await cp(path.join(root, 'public'), dist, { recursive: true });
await writeFile(path.join(dist, 'history.css'), HIST_CSS);
await writeFile(path.join(dist, 'history.js'), HIST_JS);
await cp(path.join(root, 'home.css'), path.join(dist, 'home.css'));
for (const name of ['style.css', 'app.js', 'preview.css', 'preview.js']) await cp(path.join(root, name), path.join(dist, name));
for (const c of Object.values(copy)) {
  const target = path.join(dist, c.path.replace(/^\/|\/$/g, ''));
  await mkdir(target, { recursive: true });
  await writeFile(path.join(target, 'index.html'), bust(page(c)));
}
for (const c of Object.values(copy)) {
  const target = path.join(dist, c.path.replace(/^\/|\/$/g, ''), HISTORY_SLUG);
  await mkdir(target, { recursive: true });
  await writeFile(path.join(target, 'index.html'), bust(historyPage(c, history[c.lang])));
}
// 2.0 Preview：/2.0/、/zh-hans/2.0/、/en/2.0/
const fillN = (tpl, n, total) => tpl.replace('{n}', n).replace('{t}', total);
for (const c of Object.values(copy)) {
  const target = path.join(dist, c.path.replace(/^\/|\/$/g, ''), PREVIEW_SLUG);
  await mkdir(target, { recursive: true });
  await writeFile(path.join(target, 'index.html'), bust(previewPage(c, preview[c.lang], { head, attr, json, origin, github, notice, releaseDownload, betaDownload, LANGS, otherLangs, fill: fillN, PCSS_V, PJS_V, HISTORY_SLUG })));
}
await writeFile(path.join(dist, '404.html'), bust(notFound()));
await writeFile(path.join(dist, 'robots.txt'), `User-agent: *\nAllow: /\nSitemap: ${origin}/sitemap.xml\n`);
const plinks = LANGS.map((l) => `<xhtml:link rel="alternate" hreflang="${l.code}" href="${origin}${l.path}${PREVIEW_SLUG}"/>`).join('') + `<xhtml:link rel="alternate" hreflang="x-default" href="${origin}/${PREVIEW_SLUG}"/>`;
const xlinks = alternates.map((a) => `<xhtml:link rel="alternate" hreflang="${a.hreflang}" href="${a.href}"/>`).join('') + `<xhtml:link rel="alternate" hreflang="x-default" href="${origin}/"/>`;
const hlinks = LANGS.map((l) => `<xhtml:link rel="alternate" hreflang="${l.code}" href="${origin}${l.path}${HISTORY_SLUG}"/>`).join('') + `<xhtml:link rel="alternate" hreflang="x-default" href="${origin}/${HISTORY_SLUG}"/>`;
await writeFile(path.join(dist, 'sitemap.xml'), `<?xml version="1.0" encoding="UTF-8"?>\n<urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9" xmlns:xhtml="http://www.w3.org/1999/xhtml">${LANGS.map((l) => `<url><loc>${origin}${l.path}</loc>${xlinks}</url>`).join('')}${LANGS.map((l) => `<url><loc>${origin}${l.path}${HISTORY_SLUG}</loc>${hlinks}</url>`).join('')}${LANGS.map((l) => `<url><loc>${origin}${l.path}${PREVIEW_SLUG}</loc>${plinks}</url>`).join('')}</urlset>\n`);
await writeFile(path.join(dist, '_headers'), `/*
  X-Content-Type-Options: nosniff
  Referrer-Policy: strict-origin-when-cross-origin
  X-Frame-Options: DENY
  Content-Security-Policy: default-src 'self'; script-src 'self'; style-src 'self'; img-src 'self' data:; object-src 'none'; base-uri 'self'; frame-ancestors 'none'
/media/*
  Cache-Control: public, max-age=86400
/history/dig/*
  ! Content-Security-Policy
  Content-Security-Policy: default-src 'self'; script-src 'self'; style-src 'self' 'unsafe-inline'; img-src 'self' data:; font-src 'self' data:; frame-src https://infinitemac.org; object-src 'none'; base-uri 'self'; frame-ancestors 'none'
`);
await writeFile(path.join(dist, '_redirects'), [
  '/', ...LANGS.map((l) => l.path).filter((p) => p !== '/'),
].map((p) => `${p}index.html ${p} 301`).concat([
  // 舊 CarPlay 圖含真實地圖與地址；舊網址永久導向已撤換的無地圖版本。
  '/media/carplay.png /media/carplay-music.png 302',
  '/media/carplay-hevc.png /media/carplay-music.png 302',
]).join('\n') + '\n');
console.log(`Built ${LANGS.map((l) => l.code).join(', ')} pages in ${dist}`);
