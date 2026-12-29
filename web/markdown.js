// Markdown -> HTML string. Kept free of DOM access so it can be tested in Node.
import MarkdownIt from "markdown-it";
import taskLists from "markdown-it-task-lists";
import footnote from "markdown-it-footnote";
import cjkFriendly from "markdown-it-cjk-friendly";
import hljs from "highlight.js/lib/common";
import { mathSyntax } from "./math-syntax.js";
import { words } from "./words.js";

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

// GitHub alerts: a quote whose first line is only "[!NOTE]" or the like.
md.core.ruler.after("block", "alerts", (state) => {
  const { tokens, Token } = state;
  for (let i = 0; i < tokens.length - 3; i++) {
    if (tokens[i].type !== "blockquote_open" || tokens[i + 1].type !== "paragraph_open") continue;
    const inline = tokens[i + 2];
    const m = /^\[!(NOTE|TIP|IMPORTANT|WARNING|CAUTION)\][ \t]*(?:\n|$)/i.exec(inline.content);
    if (!m) continue;
    const kind = m[1].toUpperCase();
    inline.content = inline.content.slice(m[0].length);
    // Nothing else in the paragraph, and nothing after it: GitHub shows a plain quote.
    if (!inline.content && tokens[i + 4].type === "blockquote_close") { inline.content = m[0].trim(); continue; }
    tokens[i].attrJoin("class", `alert ${kind.toLowerCase()}`);
    const open = new Token("paragraph_open", "p", 1);
    open.attrSet("class", "alert-title");
    const title = new Token("inline", "", 0);
    title.content = state.env.words.alerts[kind];
    title.children = [];
    const close = new Token("paragraph_close", "p", -1);
    open.block = title.block = close.block = true;
    tokens.splice(i + 1, inline.content ? 0 : 3, open, title, close);
  }
});

// Remember source lines: used to keep the reading position across reloads.
md.core.ruler.push("source_lines", (state) => {
  for (const t of state.tokens) {
    if (t.map && t.nesting >= 0 && t.type !== "inline") t.attrSet("data-line", String(t.map[0]));
  }
});

// GitHub-compatible heading names, so "#見出し" links work.
md.core.ruler.push("heading_ids", (state) => {
  const seen = new Map();
  state.tokens.forEach((t, i) => {
    if (t.type !== "heading_open") return;
    const text = state.tokens[i + 1].children
      .filter((c) => c.type === "text" || c.type === "code_inline")
      .map((c) => c.content)
      .join("");
    const base = text.trim().toLowerCase().replace(/[^\p{L}\p{M}\p{N}\p{Pc}\- ]/gu, "").replace(/ /g, "-");
    let n = seen.get(base) ?? 0;
    let id = n ? `${base}-${n}` : base;
    while (seen.has(id)) id = `${base}-${++n}`;
    seen.set(base, n + 1);
    if (id !== base) seen.set(id, 1);
    t.attrSet("data-id", id);
  });
});

const escapeHtml = md.utils.escapeHtml;

export function toHtml(source, language = "ja") {
  const env = { words: words[language] };
  let text = source.replace(/^\uFEFF/, "").replace(/\r\n?/g, "\n");
  let front = "";
  const m = /^---[ \t]*\n([\s\S]*?)\n(?:---|\.\.\.)[ \t]*(?:\n|$)/.exec(text);
  // A rule may also start a document: properties begin with "name:" at once.
  if (m && /^[^\s#:>*|-][^\n:]*:(\s|$)/.test(m[1])) {
    front = `<details class="front-matter"><summary>${env.words.properties}</summary><pre>${escapeHtml(m[1])}</pre></details>`;
    // Blank lines keep the source line numbers right.
    text = "\n".repeat(m[0].split("\n").length - 1) + text.slice(m[0].length);
  }
  return front + md.render(text, env);
}
