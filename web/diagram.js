// Loaded only when a document contains a Mermaid diagram.
import mermaid from "mermaid";

let count = 0;

window.renderDiagram = async (source, colors, font, size) => {
  mermaid.initialize({
    startOnLoad: false,
    securityLevel: "strict",
    suppressErrorRendering: true,
    theme: "base",
    fontFamily: font,
    gantt: { fontSize: size - 2, sectionFontSize: size - 2, barHeight: size + 10, barGap: 6, leftPadding: size * 6, topPadding: size * 3 },
    themeVariables: {
      darkMode: colors.dark,
      fontFamily: font,
      fontSize: `${size}px`,
      background: colors.bg,
      textColor: colors.fg,
      lineColor: colors.muted,
      primaryColor: colors.surface,
      primaryTextColor: colors.fg,
      primaryBorderColor: colors.blue,
      secondaryColor: colors.surface2,
      secondaryBorderColor: colors.green,
      tertiaryColor: colors.surface,
      tertiaryBorderColor: colors.rule,
      noteBkgColor: colors.surface2,
      noteTextColor: colors.fg,
      noteBorderColor: colors.yellow,
      edgeLabelBackground: colors.bg,
      clusterBkg: colors.bg,
      clusterBorder: colors.rule,
      errorBkgColor: colors.surface,
      errorTextColor: colors.red,
      ...Object.fromEntries(colors.series.flatMap((c, i) => [[`pie${i + 1}`, c], [`cScale${i}`, c], [`cScaleLabel${i}`, colors.bg], [`git${i}`, c]])),
      pieSectionTextColor: colors.bg,
      pieTitleTextColor: colors.fg,
      pieLegendTextColor: colors.fg,
      pieStrokeColor: colors.bg,
      pieOuterStrokeColor: colors.rule,
      taskTextColor: colors.fg,
      taskTextOutsideColor: colors.fg,
      sectionBkgColor: colors.surface,
      altSectionBkgColor: colors.bg,
      gridColor: colors.rule,
    },
  });
  return (await mermaid.render(`diagram-${++count}`, source)).svg;
};
