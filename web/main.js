import DOMPurify from "dompurify";
import { toHtml } from "./markdown.js";

const root = document.documentElement;
const article = document.getElementById("document");
const vars = document.getElementById("vars");
const notice = document.getElementById("notice");
const findBar = document.getElementById("find");
const findInput = findBar.querySelector("input");
const findCount = findBar.querySelector("span");
const post = (message) => window.webkit.messageHandlers.yomu.postMessage(message);

// ---- Rendering ----

const purify = { FORBID_TAGS: ["style", "form", "button", "textarea", "select"], ADD_ATTR: ["align"] };

function render({ text, directory, position }) {
  const anchor = position ?? (article.childElementCount ? currentPosition() : null);
  const fragment = DOMPurify.sanitize(toHtml(text), { ...purify, RETURN_DOM_FRAGMENT: true });
  const base = "yomu://file" + directory.split("/").map(encodeURIComponent).join("/") + "/";
  for (const img of fragment.querySelectorAll("img[src]")) {
    const src = img.getAttribute("src");
    if (!/^(https?:|data:)/i.test(src)) img.src = new URL(src, base).href;
    img.addEventListener("error", () => {
      const alt = document.createElement("span");
      alt.className = "missing-image";
      alt.textContent = `画像: ${img.alt || src}`;
      alt.title = src;
      img.replaceWith(alt);
    });
  }
  for (const table of fragment.querySelectorAll("table")) {
    const wrap = document.createElement("div");
    wrap.className = "table";
    table.replaceWith(wrap);
    wrap.append(table);
  }
  article.replaceChildren(fragment);
  if (!findBar.hidden) search(false);
  hold(anchor);
  drawMath();
  drawDiagrams();
}

// ---- Math and diagrams ----

// Both libraries are large, so each is loaded the first time it is needed.
const loading = {};
function load(file) {
  return (loading[file] ??= new Promise((resolve, reject) => {
    const script = document.createElement("script");
    script.src = `yomu://app/${file}`;
    script.onload = resolve;
    script.onerror = reject;
    document.head.append(script);
  }));
}

async function drawMath() {
  const elements = article.querySelectorAll(".math");
  if (!elements.length) return;
  if (!loading["math.js"]) {
    const sheet = document.createElement("link");
    sheet.rel = "stylesheet";
    sheet.href = "yomu://app/katex.css";
    document.head.append(sheet);
  }
  await load("math.js");
  for (const element of elements) window.renderMath(element);
  await document.fonts.ready;
  scrollToPosition(held);
}

const drawn = new Map();
async function drawDiagrams() {
  const blocks = [...article.querySelectorAll(".diagram")];
  if (!blocks.length) return;
  await load("diagram.js");
  const style = getComputedStyle(root);
  const probe = document.createElement("span");
  article.append(probe);
  // Mermaid calculates with colors, so mixed ones must be turned into #rrggbb.
  const canvas = document.createElement("canvas").getContext("2d");
  const color = (value) => {
    probe.style.color = value;
    canvas.fillStyle = getComputedStyle(probe).color;
    canvas.fillRect(0, 0, 1, 1);
    return "#" + [...canvas.getImageData(0, 0, 1, 1).data.slice(0, 3)].map((n) => n.toString(16).padStart(2, "0")).join("");
  };
  const names = ["bg", "fg", "muted", "surface", "rule", "red", "green", "yellow", "blue", "magenta", "cyan"];
  const colors = Object.fromEntries(names.map((name) => [name, color(`var(--${name})`)]));
  colors.surface2 = color("color-mix(in srgb, var(--fg) 13%, var(--bg))");
  colors.series = [colors.blue, colors.green, colors.yellow, colors.magenta, colors.cyan, colors.red];
  colors.dark = style.colorScheme === "dark";
  probe.remove();

  const font = style.getPropertyValue("--font");
  const size = Math.round(parseFloat(style.fontSize) * 0.85);
  for (const block of blocks) {
    const source = (block.source ??= block.textContent);
    const key = JSON.stringify([source, colors, font, size]);
    try {
      if (!drawn.has(key)) drawn.set(key, await window.renderDiagram(source, colors, font, size));
      const figure = document.createElement("div");
      figure.className = "diagram drawn";
      figure.dataset.line = block.dataset.line;
      figure.source = source;
      figure.innerHTML = drawn.get(key);
      block.replaceWith(figure);
    } catch (error) {
      block.title = String(error.message ?? error);
      block.classList.add("failed");
    }
  }
  scrollToPosition(held);
}

// ---- Reading position ----

// A position is a source line plus how far into that block the top edge is, so
// it survives a different font size, window width or edits further down.
function currentPosition() {
  let best = null;
  for (const el of article.querySelectorAll("[data-line]")) {
    const box = el.getBoundingClientRect();
    if (box.top > 1) break;
    best = { line: Number(el.dataset.line), into: Math.min(1, -box.top / (box.height || 1)) };
  }
  return window.scrollY < 2 ? null : best;
}

function scrollToPosition(p) {
  if (!p) return;
  let target = null;
  for (const el of article.querySelectorAll("[data-line]")) {
    if (Number(el.dataset.line) > p.line) break;
    target = el;
  }
  if (!target) return;
  const box = target.getBoundingClientRect();
  const into = Number(target.dataset.line) === p.line ? p.into : 0;
  window.scrollTo(0, window.scrollY + box.top + box.height * into);
}

// Images arrive late and push the text down: keep holding the position until
// the reader moves.
let held = null;
function hold(p) {
  held = p;
  scrollToPosition(p);
}
article.addEventListener("load", () => scrollToPosition(held), true);
for (const type of ["wheel", "keydown", "pointerdown"]) {
  window.addEventListener(type, () => (held = null), { passive: true });
}
window.addEventListener("resize", () => scrollToPosition(held ?? resizeAnchor));

let resizeAnchor = null;
let scrollTimer = 0;
window.addEventListener("scroll", () => {
  clearTimeout(scrollTimer);
  scrollTimer = setTimeout(() => {
    resizeAnchor = currentPosition();
    post({ type: "position", position: resizeAnchor });
  }, 120);
}, { passive: true });

// ---- Links ----

document.addEventListener("click", (event) => {
  const link = event.target.closest?.("a[href]");
  if (!link) return;
  event.preventDefault();
  const href = link.getAttribute("href");
  if (!href.startsWith("#")) return post({ type: "link", href });
  let id = href.slice(1);
  try { id = decodeURIComponent(id); } catch {}
  document.getElementById(id)?.scrollIntoView();
});

// ---- Find ----

const BLOCK = "p,li,h1,h2,h3,h4,h5,h6,td,th,pre,dt,dd,summary,blockquote,div";
let matches = [];
let current = -1;

function findRanges(query) {
  const needle = query.toLowerCase();
  const ranges = [];
  let block = null, nodes = [], text = "";
  const flush = () => {
    const hay = text.toLowerCase();
    if (hay.length === text.length) {
      const locate = (offset, end) => {
        for (const n of nodes) {
          if (offset < n.start + n.node.length || (end && offset === n.start + n.node.length)) return [n.node, offset - n.start];
        }
      };
      for (let i = hay.indexOf(needle); i >= 0; i = hay.indexOf(needle, i + needle.length)) {
        const range = new Range();
        range.setStart(...locate(i, false));
        range.setEnd(...locate(i + needle.length, true));
        ranges.push(range);
      }
    }
    nodes = []; text = "";
  };
  const walker = document.createTreeWalker(article, NodeFilter.SHOW_TEXT);
  while (walker.nextNode()) {
    const node = walker.currentNode;
    // KaTeX keeps a hidden second copy of each formula; diagrams carry CSS.
    if (node.parentElement.closest(".katex-mathml, style")) continue;
    const owner = node.parentElement.closest(BLOCK);
    if (owner !== block) { flush(); block = owner; }
    nodes.push({ node, start: text.length });
    text += node.data;
  }
  flush();
  return ranges;
}

function search(jump = true) {
  const query = findInput.value;
  matches = query ? findRanges(query) : [];
  CSS.highlights.set("found", new Highlight(...matches));
  const below = matches.findIndex((r) => r.getBoundingClientRect().top >= 0);
  current = matches.length ? Math.max(0, below) : -1;
  showMatch(jump);
}

function showMatch(jump) {
  const range = matches[current];
  CSS.highlights.set("current", range ? new Highlight(range) : new Highlight());
  findCount.textContent = findInput.value ? `${current + 1}/${matches.length}` : "";
  if (!range || !jump) return;
  range.startContainer.parentElement.closest("details:not([open])")?.setAttribute("open", "");
  held = null;
  const box = range.getBoundingClientRect();
  if (box.top < 60 || box.bottom > innerHeight - 60) window.scrollBy(0, box.top - innerHeight / 3);
}

function step(delta) {
  if (!matches.length) return;
  current = (current + delta + matches.length) % matches.length;
  showMatch(true);
}

function closeFind() {
  findBar.hidden = true;
  CSS.highlights.clear();
  matches = [];
  findInput.blur();
}

findInput.addEventListener("input", (e) => { if (!e.isComposing) search(); });
findInput.addEventListener("compositionend", () => search());
findInput.addEventListener("keydown", (e) => {
  // Enter that confirms Japanese input must not jump to the next match.
  if (e.isComposing || e.keyCode === 229) return;
  if (e.key === "Enter") { e.preventDefault(); step(e.shiftKey ? -1 : 1); }
});
window.addEventListener("keydown", (e) => {
  if (e.key === "Escape" && !e.isComposing && e.keyCode !== 229 && !findBar.hidden) { e.preventDefault(); closeFind(); }
});

// ---- Called from Swift ----

window.yomu = {
  render,
  style(css) {
    const anchor = held ?? currentPosition();
    if (vars.textContent === css) return;
    vars.textContent = css;
    hold(anchor);
    drawDiagrams();
  },
  notice(text) {
    notice.textContent = text;
    notice.hidden = !text;
  },
  find() {
    findBar.hidden = false;
    findInput.focus();
    findInput.select();
    if (findInput.value) search();
  },
  findStep(delta) {
    if (findBar.hidden) this.find(); else step(delta);
  },
};
post({ type: "ready" });
