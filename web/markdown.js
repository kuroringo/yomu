// Markdown -> HTML string. Kept free of DOM access so it can be tested in Node.
import MarkdownIt from "markdown-it";
import taskLists from "markdown-it-task-lists";
import footnote from "markdown-it-footnote";
import cjkFriendly from "markdown-it-cjk-friendly";
import hljs from "highlight.js/lib/common";
import { mathSyntax } from "./math-syntax.js";

const CJK = /[\u3000-\u30ff\u3400-\u4dbf\u4e00-\u9fff\uf900-\ufaff\uff00-\uff60\uffe0-\uffe6]/;

const md = new MarkdownIt({
  html: true,
  linkify: true,
  highlight(code, lang) {
    if (!lang || !hljs.getLanguage(lang)) return "";
    return hljs.highlight(code, { language: lang, ignoreIllegals: true }).value;
  },
});
md.use(cjkFriendly).use(taskLists).use(footnote).use(mathSyntax);

// "README.md" must not become a link (.md is a real top-level domain).
md.linkify.set({ fuzzyLink: false, fuzzyEmail: false });

// A bare URL followed directly by Japanese text ends where the Japanese starts.
const endBeforeJapanese = (m) => {
  const cut = m ? m.raw.search(CJK) : -1;
  if (cut > 0) {
    m.raw = m.text = m.url = m.raw.slice(0, cut);
    m.lastIndex = m.index + cut;
  }
  return m;
};
const { match, matchAtStart } = md.linkify;
md.linkify.match = (text) => match.call(md.linkify, text)?.map(endBeforeJapanese) ?? null;
md.linkify.matchAtStart = (text) => endBeforeJapanese(matchAtStart.call(md.linkify, text));

// A source line break between two Japanese characters is not a space.
md.renderer.rules.softbreak = (tokens, i) => {
  const text = (t) => (t && (t.type === "text" || t.type === "code_inline") ? t.content : "");
  let before = i - 1;
  while (before >= 0 && !text(tokens[before])) before--;
  let after = i + 1;
  while (after < tokens.length && !text(tokens[after])) after++;
  const a = text(tokens[before]).slice(-1);
  const b = text(tokens[after]).slice(0, 1);
  return CJK.test(a) && CJK.test(b) ? "" : "\n";
};

// Remember source lines: used to keep the reading position across reloads.
md.core.ruler.push("source_lines", (state) => {
  for (const t of state.tokens) {
    if (t.map && t.nesting >= 0 && t.type !== "inline") t.attrSet("data-line", String(t.map[0]));
  }
});

// GitHub-compatible heading ids, so "#見出し" links work.
md.core.ruler.push("heading_ids", (state) => {
  const seen = new Map();
  state.tokens.forEach((t, i) => {
    if (t.type !== "heading_open") return;
    const text = state.tokens[i + 1].children
      .filter((c) => c.type === "text" || c.type === "code_inline")
      .map((c) => c.content)
      .join("");
    const base = text.trim().toLowerCase().replace(/[^\p{L}\p{M}\p{N}\p{Pc}\- ]/gu, "").replace(/ /g, "-");
    const n = seen.get(base) ?? 0;
    seen.set(base, n + 1);
    t.attrSet("id", n ? `${base}-${n}` : base);
  });
});

const escapeHtml = md.utils.escapeHtml;

export function toHtml(source) {
  let text = source.replace(/^\uFEFF/, "").replace(/\r\n?/g, "\n");
  let front = "";
  const m = /^---[ \t]*\n([\s\S]*?)\n(?:---|\.\.\.)[ \t]*(?:\n|$)/.exec(text);
  if (m && /^[^\s#-][^\n]*:/m.test(m[1])) {
    front = `<details class="front-matter"><summary>プロパティ</summary><pre>${escapeHtml(m[1])}</pre></details>`;
    // Blank lines keep the source line numbers right.
    text = "\n".repeat(m[0].split("\n").length - 1) + text.slice(m[0].length);
  }
  return front + md.render(text);
}
