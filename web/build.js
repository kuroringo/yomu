// Bundles the page scripts into Resources/web and writes the license notices of
// everything that ended up in them.
import { build } from "esbuild";
import { copyFileSync, mkdirSync, readFileSync, readdirSync, rmSync, writeFileSync } from "node:fs";

const options = { bundle: true, minify: true, format: "iife", target: "safari18", legalComments: "none", metafile: true };
const out = "../Resources/web/";
const bundles = await Promise.all([
  build({ ...options, entryPoints: ["main.js"], outfile: out + "yomu.js" }),
  build({ ...options, entryPoints: ["math.js"], outfile: out + "math.js" }),
  build({ ...options, entryPoints: ["diagram.js"], outfile: out + "diagram.js" }),
]);

// KaTeX's style sheet with its fonts; WebKit only needs the woff2 files.
const css = readFileSync("node_modules/katex/dist/katex.min.css", "utf8");
writeFileSync(out + "katex.css", css.replace(/,url\([^)]*\.(?:woff|ttf)\) format\("[^"]*"\)/g, ""));
rmSync(out + "fonts", { recursive: true, force: true });
mkdirSync(out + "fonts");
for (const font of readdirSync("node_modules/katex/dist/fonts")) {
  if (font.endsWith(".woff2")) copyFileSync("node_modules/katex/dist/fonts/" + font, out + "fonts/" + font);
}

const names = new Set();
for (const input of bundles.flatMap((b) => Object.keys(b.metafile.inputs))) {
  const name = /.*node_modules\/((?:@[^/]+\/)?[^/]+)/.exec(input)?.[1];
  if (name) names.add(name);
}

const line = "=".repeat(78);
let text = "Yomu includes the following third-party software.\n";
const add = (title, license) => (text += `\n${line}\n${title}\n${line}\n\n${license.trim()}\n`);

const missing = [];
for (const name of [...names].sort()) {
  const dir = `node_modules/${name}/`;
  const { version, license } = JSON.parse(readFileSync(dir + "package.json", "utf8"));
  // Some packages list code they took from others in a separate notices file.
  const files = readdirSync(dir).filter((f) => /^(licen[sc]e|copying|notice|third.?party)/i.test(f)).sort();
  if (!files.some((f) => /^(licen[sc]e|copying)/i.test(f))) missing.push(`${name} (${license})`);
  const texts = files.map((f) => readFileSync(dir + f, "utf8").trim());
  add(`${name} ${version} (${license})`, texts.join("\n\n") || `Licensed under ${license}.`);
}
add("KaTeX fonts (web/fonts)", readFileSync("../licenses/KaTeX-fonts.txt", "utf8"));
add("Iceberg color scheme (themes/Iceberg Dark, themes/Iceberg Light)", readFileSync("../licenses/iceberg.vim.txt", "utf8"));
add("iTerm2-Color-Schemes (theme file format of the above)", readFileSync("../licenses/iTerm2-Color-Schemes.txt", "utf8"));
writeFileSync("../Resources/THIRD-PARTY-NOTICES.txt", text);
if (missing.length) console.log("no license file:", missing.join(", "));
