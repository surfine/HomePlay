#!/usr/bin/env node
// 網頁動效只動 transform 與 opacity，因為其他屬性每一幀都會觸發排版或重繪，手機上會卡。
// 這支檢查 CSS 的 transition／transition-property 與 @keyframes 裡動到的屬性。
// 既有的違規記在基準檔裡，只准減少不准增加：
//   node tooling/check-motion-css.mjs            檢查（超過基準就失敗）
//   node tooling/check-motion-css.mjs --update   把基準降到目前的數量
//   node tooling/check-motion-css.mjs --list     列出每一筆違規
import { readFileSync, writeFileSync, readdirSync, statSync, existsSync } from "node:fs";
import { join, relative } from "node:path";

// visibility、display、overlay、content-visibility 是離散屬性，只在結束時切換一次，不逐幀排版；淡出動畫需要它們。
const ALLOWED = new Set(["transform", "opacity", "translate", "rotate", "scale", "none",
  "visibility", "display", "overlay", "content-visibility"]);
// 不是屬性名的 transition 片段：時間、曲線、關鍵字、allow-discrete 等。
const NON_PROPERTY = /^(-?[\d.]+m?s|ease(-in)?(-out)?|linear|step-(start|end)|steps\(.*|cubic-bezier\(.*|linear\(.*|var\(.*|initial|inherit|unset|revert|normal|allow-discrete|calc\(.*)$/;

const root = process.cwd();
const config = JSON.parse(readFileSync(join(root, "tooling/motion-css.json"), "utf8"));
const skip = (path) => config.exclude.some((prefix) => path.startsWith(prefix)) || /\.bundle\.css$|\.min\.css$/.test(path);

function* cssFiles(dir) {
  for (const name of readdirSync(join(root, dir))) {
    const rel = dir ? `${dir}/${name}` : name;
    if (name === "node_modules" || name.startsWith(".") || skip(rel)) continue;
    const st = statSync(join(root, rel));
    if (st.isDirectory()) yield* cssFiles(rel);
    else if (name.endsWith(".css")) yield rel;
  }
}

function stripComments(css) {
  return css.replace(/\/\*[\s\S]*?\*\//g, (m) => m.replace(/[^\n]/g, " "));
}

function lineOf(css, index) {
  return css.slice(0, index).split("\n").length;
}

function transitionProps(value) {
  const props = [];
  for (const part of value.split(/,(?![^(]*\))/)) {
    for (const token of part.trim().split(/\s+(?![^(]*\))/)) {
      if (token && !NON_PROPERTY.test(token)) { props.push(token); break; }
    }
  }
  return props;
}

function violations(path) {
  const css = stripComments(readFileSync(join(root, path), "utf8"));
  const found = [];
  for (const m of css.matchAll(/(?:^|[;{\s])(transition(?:-property)?)\s*:\s*([^;}]+)/g)) {
    for (const prop of transitionProps(m[2].replace(/!\s*important/g, ""))) {
      if (!ALLOWED.has(prop)) found.push({ path, line: lineOf(css, m.index), what: `${m[1]}: ${prop}` });
    }
  }
  for (const m of css.matchAll(/@keyframes\s+([\w-]+)\s*\{/g)) {
    let depth = 1, i = m.index + m[0].length;
    const start = i;
    while (i < css.length && depth > 0) { if (css[i] === "{") depth++; else if (css[i] === "}") depth--; i++; }
    const body = css.slice(start, i - 1);
    const seen = new Set();
    for (const d of body.matchAll(/([a-z-]+)\s*:/g)) {
      const prop = d[1];
      if (ALLOWED.has(prop) || prop === "animation-timing-function" || prop.startsWith("--") || seen.has(prop)) continue;
      seen.add(prop);
      found.push({ path, line: lineOf(css, start + d.index), what: `@keyframes ${m[1]}: ${prop}` });
    }
  }
  return found;
}

const all = config.roots.filter((dir) => existsSync(join(root, dir))).flatMap((dir) => [...cssFiles(dir)]).flatMap(violations);
const baselinePath = join(root, "tooling/motion-css.json");
const mode = process.argv[2];
if (mode === "--list") {
  for (const v of all) console.log(`${v.path}:${v.line}  ${v.what}`);
  console.log(`共 ${all.length} 筆（基準 ${config.baseline}）`);
} else if (mode === "--update") {
  if (all.length > config.baseline) { console.error(`目前 ${all.length} 筆，多於基準 ${config.baseline}；基準只能往下調。`); process.exit(1); }
  config.baseline = all.length;
  writeFileSync(baselinePath, JSON.stringify(config, null, 2) + "\n");
  console.log(`基準更新為 ${all.length}`);
} else {
  if (all.length > config.baseline) {
    console.error(`動效只能動 transform 與 opacity（其他屬性每幀觸發排版或重繪）。違規 ${all.length} 筆，基準 ${config.baseline}。用 --list 看清單。`);
    process.exit(1);
  }
  const note = all.length < config.baseline ? `，比基準少 ${config.baseline - all.length} 筆，可用 --update 降基準` : "";
  console.log(`motion-css: ${all.length} 筆既有違規，未超過基準 ${config.baseline}${note}`);
}
