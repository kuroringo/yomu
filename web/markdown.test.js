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
  has("# 決まったこと", 'id="決まったこと"');
  has("# A\n# A", 'id="a-1"');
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
