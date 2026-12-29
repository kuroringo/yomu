// Loaded only when a document contains math.
import katex from "katex";

window.renderMath = (element) => {
  katex.render(element.dataset.tex, element, {
    displayMode: element.classList.contains("display"),
    throwOnError: false,
    errorColor: "var(--red)",
    strict: "ignore", // Japanese inside \text{} is fine
    trust: false,
  });
};
