import DOMPurify from "dompurify";
import { toHtml } from "./markdown.js";
import { words } from "./words.js";

const root = document.documentElement;
const article = document.getElementById("document");
const vars = document.getElementById("vars");
const notice = document.getElementById("notice");
const findBar = document.getElementById("find");
const findInput = findBar.querySelector("input");
const findCount = findBar.querySelector("span");
const language = root.dataset.interface in words ? root.dataset.interface : "en";
// The same character is drawn differently in Japan, Korea and Taiwan.
if (language !== "en") root.lang = language;
findInput.placeholder = words[language].find;
const post = (message) => window.webkit.messageHandlers.yomu.postMessage(message);

// ---- Rendering ----

const decode = (text) => { try { return decodeURIComponent(text); } catch { return text; } };
let generation = 0; // drawing is asynchronous: a newer run ends an older one

// As on GitHub, documents cannot style themselves: that could cover the page or
// the find bar with something else.
const purify = { FORBID_TAGS: ["style", "form", "button", "textarea", "select", "dialog"], FORBID_ATTR: ["style", "popover"], ADD_ATTR: ["align"] };

function render({ text, directory, position }) {
  const anchor = position ?? held ?? currentPosition();
  const fragment = DOMPurify.sanitize(toHtml(text, language), { ...purify, RETURN_DOM_FRAGMENT: true });
  const base = "yomu://file" + directory.split("/").map(encodeURIComponent).join("/") + "/";
  for (const img of fragment.querySelectorAll("img[src]")) {
    const src = img.getAttribute("src");
    const showName = () => {
      const alt = document.createElement("span");
      alt.className = "missing-image";
      alt.textContent = `${words[language].image}: ${img.alt || src}`;
      alt.title = src;
      img.replaceWith(alt);
    };
    img.addEventListener("error", showName);
    if (/^(https?:|data:)/i.test(src)) continue;
    try { img.src = new URL(src, base).href; } catch { showName(); }
  }
  for (const input of fragment.querySelectorAll("input")) if (input.type !== "checkbox") input.remove();
  // Show where a link leads before it is clicked.
  for (const link of fragment.querySelectorAll("a[href]:not([title])")) {
    const href = link.getAttribute("href");
    if (!href.startsWith("#")) link.title = decode(href);
  }
  for (const table of fragment.querySelectorAll("table")) {
    const wrap = document.createElement("div");
    wrap.className = "table";
    table.replaceWith(wrap);
    wrap.append(table);
  }
  article.replaceChildren(fragment);
  if (!findBar.hidden) search(false, current);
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
  const elements = article.querySelectorAll(".math[data-tex]");
  if (!elements.length) return;
  if (!loading["math.js"]) {
    const sheet = document.createElement("link");
    sheet.rel = "stylesheet";
    sheet.href = "yomu://app/katex.css";
    document.head.append(sheet);
  }
  await load("math.js");
  for (const element of elements) {
    try { window.renderMath(element); } catch (error) { element.title = String(error); }
  }
  await document.fonts.ready;
  afterDrawing();
}

function afterDrawing() {
  scrollToPosition(held);
  if (!findBar.hidden) search(false, current);
}

let drawn = new Map(); // the diagrams of the current document
async function drawDiagrams() {
  const run = ++generation;
  const blocks = [...article.querySelectorAll(".diagram[data-line]")];
  if (!blocks.length) return;
  await load("diagram.js");
  if (run !== generation) return;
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
  const used = new Map();
  for (const block of blocks) {
    const source = (block.source ??= block.textContent);
    const key = JSON.stringify([source, colors, font, size]);
    try {
      const svg = drawn.get(key) ?? used.get(key) ?? await window.renderDiagram(source, colors, font, size);
      if (run !== generation) return;
      used.set(key, svg);
      const figure = document.createElement("div");
      figure.className = "diagram drawn";
      figure.dataset.line = block.dataset.line;
      figure.source = source;
      figure.innerHTML = svg;
      block.replaceWith(figure);
    } catch (error) {
      if (run !== generation) return;
      block.title = String(error.message ?? error);
      block.dataset.notice = words[language].badDiagram;
      block.classList.add("failed");
    }
  }
  drawn = used;
  afterDrawing();
}

// ---- Reading position ----

// A position is a source line plus how far into that block the top edge is, so
// it survives a different font size, window width or edits further down.
const blocks = () => [...article.querySelectorAll("[data-line]")].filter((el) => !el.closest(".footnotes") && Number.isFinite(Number(el.dataset.line)));

function currentPosition() {
  let best = null;
  for (const el of blocks()) {
    const box = el.getBoundingClientRect();
    if (box.top > 1) break;
    best = { line: Number(el.dataset.line), into: Math.min(1, -box.top / (box.height || 1)) };
  }
  return window.scrollY < 2 ? null : best;
}

function scrollToPosition(p) {
  if (!p) return;
  let target = null;
  for (const el of blocks()) {
    if (Number(el.dataset.line) > p.line) break;
    target = el;
  }
  if (!target) return;
  const box = target.getBoundingClientRect();
  const into = Number(target.dataset.line) === p.line ? p.into : 0;
  window.scrollTo(0, window.scrollY + box.top + box.height * into);
  placed = window.scrollY;
}

// Images and diagrams arrive late and push the text around, and a file may be
// half written for a moment: keep holding the position until the reader moves,
// that is, until the page scrolls to somewhere it was not put.
let held = null;
let placed = 0;
function hold(p) {
  held = p;
  scrollToPosition(p);
}
article.addEventListener("load", () => scrollToPosition(held), true);
window.addEventListener("resize", () => hold(held ?? lastPosition));

let lastPosition = null;
let scrollTimer = 0;
window.addEventListener("scroll", () => {
  if (Math.abs(window.scrollY - placed) > 2) held = null;
  clearTimeout(scrollTimer);
  scrollTimer = setTimeout(() => {
    lastPosition = held ?? currentPosition();
    post({ type: "position", position: lastPosition });
  }, 50);
}, { passive: true });

// ---- Links ----

document.addEventListener("click", (event) => {
  const link = event.target.closest?.("a[href]");
  if (!link) return;
  event.preventDefault();
  const href = link.getAttribute("href");
  if (href.startsWith("#")) goTo(href.slice(1)); else post({ type: "link", href });
});

// Headings carry their name in data-id: as a real id, names like "title" would
// be removed by DOMPurify or clash with parts of the app.
function goTo(fragment) {
  const name = CSS.escape(decode(fragment));
  if (name) article.querySelector(`[data-id="${name}"], [id="${name}"], a[name="${name}"]`)?.scrollIntoView();
}

// ---- Find ----

const BLOCK = "p,li,h1,h2,h3,h4,h5,h6,td,th,pre,dt,dd,summary,blockquote,div";
let matches = [];
let current = -1;

function findRanges(query) {
  // "İ" is the one letter that grows when lowercased and would shift the rest.
  const fold = (s) => s.replaceAll("İ", "I").toLowerCase();
  const needle = fold(query);
  const ranges = [];
  let block = null, nodes = [], text = "";
  const flush = () => {
    const hay = fold(text);
    if (hay.length === text.length) {
      // Matches come in order, so each search goes on from the last node.
      let at = 0;
      const locate = (offset, end) => {
        while (offset > nodes[at].start + nodes[at].node.length || (!end && offset === nodes[at].start + nodes[at].node.length)) at++;
        return [nodes[at].node, offset - nodes[at].start];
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

function search(jump = true, keep = -1) {
  const query = findInput.value;
  matches = query ? findRanges(query) : [];
  CSS.highlights.set("found", new Highlight(...matches));
  const below = matches.findIndex((r) => r.getBoundingClientRect().top >= 0);
  current = !matches.length ? -1 : keep >= 0 ? Math.min(keep, matches.length - 1) : Math.max(0, below);
  showMatch(jump);
}

function showMatch(jump) {
  const range = matches[current];
  CSS.highlights.set("current", range ? new Highlight(range) : new Highlight());
  findCount.textContent = findInput.value ? `${current + 1}/${matches.length}` : "";
  if (!range || !jump) return;
  range.startContainer.parentElement.closest("details:not([open])")?.setAttribute("open", "");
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
// q quits, as in less. Handled here and not in the menu, because in the find
// field it is a letter like any other.
window.addEventListener("keydown", (e) => {
  if (e.key !== "q" || e.metaKey || e.ctrlKey || e.altKey || e.isComposing || e.target === findInput) return;
  e.preventDefault();
  post({ type: "quit" });
});

// ---- Called from Swift ----

window.yomu = {
  render,
  goTo,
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
  // Shift-Return: the editor opens at the line being read. In the find field
  // the same key goes back to the previous match.
  edit() {
    if (document.activeElement === findInput) return step(-1);
    const selected = getSelection().rangeCount && !getSelection().isCollapsed ? getSelection().getRangeAt(0).startContainer.parentElement.closest("[data-line]") : null;
    const visible = blocks().find((el) => el.getBoundingClientRect().bottom > 10 && !el.querySelector("[data-line]"));
    post({ type: "edit", line: Number((selected ?? visible)?.dataset.line) || 0 });
  },
  findStep(delta) {
    if (findBar.hidden) this.find(); else step(delta);
  },
};
post({ type: "ready" });
