import Foundation
import Testing
@testable import YomuCore

@Suite struct ConfigTests {
    @Test func readsGhosttyLines() {
        let c = Config(parsing: """
        # comment
        font-family = UDEV Gothic NF
        font-family = "Hiragino Sans"
        font-size = 20
        theme = Iceberg Dark
        font-thicken = true
        adjust-cell-height = 20%
        window-save-state = never
        window-width = 1200
        window-height = 800
        palette = 4=#84a0c6
        background = 000
        """)
        #expect(c.problems == [])
        #expect(c.fontFamily == ["UDEV Gothic NF", "Hiragino Sans"])
        #expect(c.fontSize == 20 && c.fontThicken && c.cellHeight == .percent(20))
        #expect(c.theme == .fixed("Iceberg Dark"))
        #expect(!c.remembersWindow && c.windowWidth == 1200 && c.windowHeight == 800)
        #expect(c.colors.palette[4] == Color("#84a0c6") && c.colors.background == Color("#000000"))
    }

    @Test func adaptiveTheme() {
        #expect(Config(parsing: "theme = light:Iceberg Light,dark:Iceberg Dark").theme == .adaptive(light: "Iceberg Light", dark: "Iceberg Dark"))
        #expect(Config(parsing: "theme = light:Only").problems.count == 1)
    }

    @Test func badValuesKeepDefaultsAndAreReported() {
        let c = Config(parsing: "font-size = big\nfont-sise = 20\nmaximize = yes\nwindow-width = 900")
        #expect(c.fontSize == Config().fontSize && !c.maximize)
        #expect(c.problems.count == 4)
        #expect(c.problems[0].hasPrefix("Line 1:") && c.problems[1].contains("font-sise"))
    }

    @Test func editorAndByteOrderMark() {
        let c = Config(parsing: "\u{FEFF}editor = MacVim\nfont-size = 12")
        #expect(c.editor == "MacVim" && c.fontSize == 12 && c.problems == [])
        #expect(Config(parsing: "editor = A\neditor =").editor == nil)
    }

    @Test func emptyValueResets() {
        let c = Config(parsing: "font-family = A\nfont-family =\nfont-size = 30\nfont-size =")
        #expect(c.fontFamily == [] && c.fontSize == Config().fontSize && c.problems == [])
    }
}

@Suite struct ColorTests {
    @Test func overridesWinOverTheme() {
        let theme = ColorScheme(themeFile: "background = #111111\nforeground = #eeeeee\npalette = 1=#ff0000\ncursor-color = #fff")
        let result = theme.overridden(by: Config(parsing: "background = #222222").colors)
        #expect(result.background == Color("#222222") && result.foreground == Color("#eeeeee") && result.palette[1] == Color("#ff0000"))
    }

    @Test func invisibleAccentsBecomeReadable() {
        let colors = ResolvedColors(ColorScheme(themeFile: "background = #000000\nforeground = #ffffff\npalette = 4=#0000ee"))
        #expect(colors.accents[3].contrast(with: colors.background) >= 3)
        #expect(colors.isDark)
    }

    @Test func icebergStaysUntouched() {
        let colors = ResolvedColors(ColorScheme(themeFile: "background = #161821\nforeground = #c6c8d1\npalette = 4=#84a0c6"))
        #expect(colors.accents[3].hex == "#84a0c6")
    }

    @Test func themeNamesCannotLeaveTheirDirectory() {
        #expect(ThemeLibrary(directories: [URL(fileURLWithPath: "/etc")]).scheme(named: "../etc/hosts") == nil)
    }
}

@Suite struct WindowPlacementTests {
    let laptop = CGRect(x: 0, y: 0, width: 1470, height: 900)
    let external = CGRect(x: 1470, y: 0, width: 2560, height: 1400)

    @Test func maximizedStaysMaximizedOnTheSameScreen() {
        let p = WindowPlacement(frame: external, maximized: true, fullscreen: false)
        #expect(p.resolved(on: [laptop, external]) == external)
    }

    @Test func maximizedFillsWhateverScreenIsLeft() {
        let p = WindowPlacement(frame: external, maximized: true, fullscreen: false)
        #expect(p.resolved(on: [laptop]) == laptop)
        let small = WindowPlacement(frame: laptop, maximized: true, fullscreen: false)
        let big = CGRect(x: 0, y: 0, width: 2560, height: 1400)
        #expect(small.resolved(on: [big]) == big)
    }

    @Test func normalWindowIsPulledBackOnScreen() {
        let p = WindowPlacement(frame: CGRect(x: 3000, y: 500, width: 1000, height: 1200), maximized: false, fullscreen: false)
        #expect(laptop.contains(p.resolved(on: [laptop])))
        let same = CGRect(x: 100, y: 50, width: 900, height: 700)
        #expect(WindowPlacement(frame: same, maximized: false, fullscreen: false).resolved(on: [laptop]) == same)
    }

    @Test func configuredSizeIsCenteredAndClamped() {
        let f = WindowPlacement.initial(width: 1200, height: 800, maximize: false, on: laptop)
        #expect(f.size == CGSize(width: 1200, height: 800) && abs(f.midX - laptop.midX) <= 1)
        let odd = CGRect(x: 0, y: 0, width: 1470, height: 923)
        #expect(WindowPlacement.initial(width: 1200, height: 800, maximize: false, on: odd).size == CGSize(width: 1200, height: 800))
        #expect(WindowPlacement.initial(width: 9000, height: 9000, maximize: false, on: laptop) == laptop)
    }

    @Test func survivesStorage() {
        let p = WindowPlacement(frame: laptop, maximized: true, fullscreen: true)
        #expect(WindowPlacement(dictionary: p.dictionary) == p)
    }
}

@Suite struct ContainedFileTests {
    let web = URL(fileURLWithPath: "/App/Resources/web")

    @Test func filesInside() {
        #expect(containedFile("/yomu.js", in: web)?.path == "/App/Resources/web/yomu.js")
        #expect(containedFile("/fonts/a.woff2", in: web)?.path == "/App/Resources/web/fonts/a.woff2")
    }

    @Test func pathsLeadingOut() {
        for address in ["yomu://app/../config", "yomu://app/%2e%2e/config", "yomu://app/fonts/%2E%2E/%2E%2E/%2E%2E/x", "yomu://app/..%2fweb-other/x", "yomu://app/"] {
            let path = URL(string: address)!.path
            let file = containedFile(path, in: web)
            #expect(file == nil || file!.path.hasPrefix("/App/Resources/web/"), "\(address)")
        }
        #expect(containedFile("/../config", in: web) == nil)
        #expect(containedFile("/../web-other/x", in: web) == nil)
    }
}

@Suite struct TranslationTests {
    /// A missing translation would only show up as a stray English text.
    @Test(arguments: ["ja", "ko", "zh-Hant"]) func everyTextIsTranslated(language: String) throws {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        var used: Set<String> = []
        for folder in ["Yomu", "YomuCore"] {
            let directory = root.appendingPathComponent("Sources/" + folder)
            for file in try FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil) {
                for match in try String(contentsOf: file, encoding: .utf8).matches(of: #/String\(localized: "(.*?)"\)/#) {
                    used.insert(String(match.1)
                        .replacing("\\(entry.line)", with: "%lld")
                        .replacing(#/\\\((?:[^()]|\([^()]*\))*\)/#, with: "%@"))
                }
            }
        }
        let table = root.appendingPathComponent("Resources/\(language).lproj/Localizable.strings")
        let translated = try #require(NSDictionary(contentsOf: table) as? [String: String])
        #expect(!used.isEmpty && Set(translated.keys) == used)
    }
}
