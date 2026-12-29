import test from "node:test";
import assert from "node:assert/strict";
import { toHtml } from "./markdown.js";

const has = (source, part) => assert.ok(toHtml(source).includes(part), toHtml(source));
const lacks = (source, part) => assert.ok(!toHtml(source).includes(part), toHtml(source));

test("bold next to Japanese brackets", () => has("これは**「強調」**です", "<strong>「強調」</strong>"));
test("line break between Japanese characters adds no space", () => has("日本語の\n文章", "日本語の文章"));
test("line break between English words keeps the space", () => has("two\nwords", "two\nwords"));
test("file names are not links", () => lacks("README.md を見る", "<a "));
test("a URL ends where Japanese starts", () => has("https://example.com/aを参照", 'href="https://example.com/a"'));
test("heading ids match GitHub", () => {
  has("# 決まったこと", 'data-id="決まったこと"');
  has("# A\n# A", 'data-id="a-1"');
});
test("front matter is folded and line numbers stay right", () => {
  has("---\nname: x\n---\n# T", 'class="front-matter"');
  has("---\nname: x\n---\n# T", 'data-line="3"');
});
test("a leading rule is not front matter", () => lacks("---\n\ntext\n\n---\n", "front-matter"));
test("task list, table, footnote, code", () => {
  has("- [x] done", 'type="checkbox"');
  has("|a|b|\n|-|-|\n|1|2|", "<table");
  has("a[^1]\n\n[^1]: note", "footnote-ref");
  has("```python\ndef f(): pass\n```", "hljs-keyword");
});

const math = (source) => (toHtml(source).match(/data-tex="[^"]*"/g) ?? []).map((m) => m.slice(10, -1));
test("math in every common notation", () => {
  assert.deepEqual(math("式 $E = mc^2$ と \\(a_1\\) です"), ["E = mc^2", "a_1"]);
  assert.deepEqual(math("$$\nx^2\n+ 1\n$$"), ["x^2\n+ 1"]);
  assert.deepEqual(math("\\[\n\\frac{a}{b}\n\\]"), ["\\frac{a}{b}"]);
  assert.deepEqual(math("```math\nx\n```"), ["x"]);
  assert.deepEqual(math("- 項目\n\n  $$x=1$$"), ["x=1"]);
  assert.deepEqual(math("速さは $v = \\frac{\\text{距離}}{t}$。"), ["v = \\frac{\\text{距離}}{t}"]);
});
test("dollar signs and brackets in prose are not math", () => {
  for (const s of ["100$と200$", "$100と$200", "$5 と $6", "$HOMEと$PATH", "`$a$`", "\\[1\\] と \\[注\\]", "\\(1\\)", "$\\$ だけ", "cost $5-$10",
    "${HOME}/${USER}", "$(pwd)/$(date)", "$$ is the PID and $$", "$5 or 5$", "I paid $20 (US$).", "$5/month, not A$",
    "\\[RFC-2119\\]", "\\[2024-01-01\\]", "\\[TODO - fix\\]", "\\(e.g. a/b\\)", "\\[ \\] todo - \\[x\\]", "[$a](b$)"]) {
    assert.deepEqual(math(s), [], s);
  }
  has("\\[1\\]", "[1]");
});
test("TeX is not touched by Markdown", () => assert.deepEqual(math("$a_1 * b_2 * c$ と $x_{i}^{*}$"), ["a_1 * b_2 * c", "x_{i}^{*}"]));
test("mermaid is kept for drawing", () => has("```mermaid\ngraph TD; A-->B\n```", '<pre class="diagram" data-line="0"><code>graph TD; A--&gt;B'));

test("GitHub alerts", () => {
  has("> [!NOTE]\n> 本文", '<blockquote class="alert note" data-line="0">');
  has("> [!NOTE]\n> 本文", '<p class="alert-title">補足</p>\n<p data-line="0">本文</p>');
  has("> [!warning]\n>\n> - 項目", '<p class="alert-title">注意</p>\n<ul');
  has("- a\n\n  > [!CAUTION]\n  > **b**", "<strong>b</strong>");
});
test("other quotes stay quotes", () => {
  for (const s of ["> 引用", "> [!NOTE] 同じ行に続く", "> [!OTHER]\n> x", "> 文\n> [!NOTE]", "> [!NOTE]"]) lacks(s, "alert");
  has("> [!NOTE]", "[!NOTE]");
});

test("unclosed marks do not slow it down", () => {
  for (const s of ["\\(", "\\[", "\\[\n", "\\(あ ", "$a", "$$\n"]) {
    const start = performance.now();
    toHtml(s.repeat(20000));
    toHtml(s.repeat(20000) + "\\)\\]$$");
    assert.ok(performance.now() - start < 3000, JSON.stringify(s) + " " + (performance.now() - start));
  }
});

test("short math in brackets", () => assert.deepEqual(math("\\(x\\), \\(n-1\\), \\(a/b\\), $k$, $3.14$ と $2x + 3y$"), ["x", "n-1", "a/b", "k", "3.14", "2x + 3y"]));
test("the words Yomu adds follow the language of the interface", () => {
  assert.ok(toHtml("> [!NOTE]\n> Text", "en").includes('<p class="alert-title">Note</p>'));
  assert.ok(toHtml("---\nname: x\n---\n", "en").includes("<summary>Properties</summary>"));
});
test("a rule at the start does not hide the text", () => lacks("---\n\n# 見出し\n\n注意: 本文\n\n---\n", "front-matter"));
test("heading names are unique", () => {
  const names = toHtml("# A\n# A\n# A-1\n# A").match(/data-id="[^"]*"/g);
  assert.equal(new Set(names).size, 4);
});
