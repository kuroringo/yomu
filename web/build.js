// Bundles main.js into Resources/web/yomu.js and writes the license notices of
// everything that ended up in the bundle.
import { build } from "esbuild";
import { readFileSync, readdirSync, writeFileSync } from "node:fs";

const { metafile } = await build({
  entryPoints: ["main.js"], outfile: "../Resources/web/yomu.js",
  bundle: true, minify: true, format: "iife", target: "safari18", legalComments: "none", metafile: true,
});

const names = new Set();
for (const input of Object.keys(metafile.inputs)) {
  const name = /.*node_modules\/((?:@[^/]+\/)?[^/]+)/.exec(input)?.[1];
  if (name) names.add(name);
}

const line = "=".repeat(78);
let text = "Yomu includes the following third-party software.\n";
const add = (title, license) => (text += `\n${line}\n${title}\n${line}\n\n${license.trim()}\n`);

for (const name of [...names].sort()) {
  const dir = `node_modules/${name}/`;
  const { version, license } = JSON.parse(readFileSync(dir + "package.json", "utf8"));
  const file = readdirSync(dir).filter((f) => /^licen[sc]e/i.test(f)).sort()[0];
  if (!file) throw new Error(`${name} has no license file`);
  add(`${name} ${version} (${license})`, readFileSync(dir + file, "utf8"));
}
add("Iceberg color scheme (themes/Iceberg Dark, themes/Iceberg Light)", readFileSync("../licenses/iceberg.vim.txt", "utf8"));
add("iTerm2-Color-Schemes (theme file format of the above)", readFileSync("../licenses/iTerm2-Color-Schemes.txt", "utf8"));
writeFileSync("../Resources/THIRD-PARTY-NOTICES.txt", text);
