// Finds math in Markdown: $…$, $$…$$, \(…\), \[…\] and ```math. Emits elements
// that carry the TeX source; drawing happens later, in the page.

const CJK = /[\u3000-\u30ff\u3400-\u9fff\uff00-\uffef]/;
const withoutText = (tex) => tex.replace(/\\(?:text|mbox|mathrm|textbf|operatorname)\*?\{[^{}]*\}/g, "");

// "$100と$200" and "$HOMEと$PATH" are prose: real formulas keep Japanese in \text{}.
const isProse = (tex) => CJK.test(withoutText(tex)) || tex.includes("`");

// "\[1\]" and "\(注\)" are also how Markdown writes literal brackets.
const looksLikeMath = (tex) => !isProse(tex) && (/[\\^_=<>+*/|-]/.test(tex) || /^\s*[A-Za-z]'*\s*$/.test(tex));

export function mathSyntax(md) {
  const element = (tag, tex, display) =>
    `<${tag} class="math${display ? " display" : ""}" data-tex="${md.utils.escapeHtml(tex.trim())}">${md.utils.escapeHtml(tex.trim())}</${tag}>`;
  const push = (state, tex, display) => {
    const token = state.push("math_inline", "math", 0);
    token.content = tex;
    token.meta = { display };
  };
  md.renderer.rules.math_inline = (tokens, i) => element("span", tokens[i].content, tokens[i].meta.display);
  md.renderer.rules.math_block = (tokens, i) =>
    element("div", tokens[i].content, true).replace("<div", `<div data-line="${tokens[i].map[0]}"`) + "\n";

  md.inline.ruler.before("escape", "math", (state, silent) => {
    const { src, pos, posMax } = state;
    let open, close, display;
    if (src.startsWith("$$", pos)) [open, close, display] = ["$$", "$$", true];
    else if (src[pos] === "$") [open, close, display] = ["$", "$", false];
    else if (src.startsWith("\\(", pos)) [open, close, display] = ["\\(", "\\)", false];
    else if (src.startsWith("\\[", pos)) [open, close, display] = ["\\[", "\\]", true];
    else return false;

    const start = pos + open.length;
    let end = src.indexOf(close, start);
    while (end > 0 && close[0] === "$" && src[end - 1] === "\\") end = src.indexOf(close, end + 1);
    if (end <= start || end >= posMax) return false;
    const tex = src.slice(start, end);
    if (open === "$") {
      const before = src[pos - 1] ?? "", after = src[end + 1] ?? "";
      if (/[\w$\\]/.test(before) || /\w/.test(after) || /^\s|\s$/.test(tex) || isProse(tex)) return false;
    } else if (open === "$$" ? isProse(tex) : !looksLikeMath(tex)) return false;

    if (!silent) push(state, tex, display);
    state.pos = end + close.length;
    return true;
  });

  // $$ or \[ alone at the start of a line, possibly over several lines.
  md.block.ruler.before("fence", "math", (state, startLine, endLine, silent) => {
    if (state.sCount[startLine] - state.blkIndent >= 4) return false;
    const line = (n) => state.src.slice(state.bMarks[n] + state.tShift[n], state.eMarks[n]).trimEnd();
    const first = line(startLine);
    const close = first.startsWith("$$") ? "$$" : first.startsWith("\\[") ? "\\]" : null;
    if (!close) return false;
    const parts = [];
    let next = startLine;
    let text = first.slice(2);
    for (;;) {
      if (text.endsWith(close)) { parts.push(text.slice(0, -2)); break; }
      if (text.includes(close)) return false; // text follows: leave it to the inline rule
      parts.push(text);
      if (++next >= endLine || state.sCount[next] < state.blkIndent) return false;
      text = line(next);
      if (!text) return false;
    }
    const tex = parts.join("\n");
    if (!tex.trim() || (close === "$$" ? isProse(tex) : !looksLikeMath(tex))) return false;
    if (silent) return true;
    const token = state.push("math_block", "math", 0);
    token.block = true;
    token.content = tex;
    token.map = [startLine, next + 1];
    state.line = next + 1;
    return true;
  }, { alt: ["paragraph", "blockquote", "list"] });

  const fence = md.renderer.rules.fence;
  md.renderer.rules.fence = (tokens, i, options, env, self) => {
    const token = tokens[i];
    const kind = token.info.trim().split(/\s+/)[0];
    const line = token.attrGet("data-line") ?? "";
    if (kind === "math") return element("div", token.content, true).replace("<div", `<div data-line="${line}"`) + "\n";
    if (kind === "mermaid") return `<pre class="diagram" data-line="${line}"><code>${md.utils.escapeHtml(token.content)}</code></pre>\n`;
    return fence(tokens, i, options, env, self);
  };
}
