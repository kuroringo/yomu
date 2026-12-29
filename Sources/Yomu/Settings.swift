import AppKit
import YomuCore

/// Owns the settings file: finds it, watches it and turns it into CSS.
@MainActor
final class Settings: NSObject {
    static let shared = Settings()
    static let didChange = Notification.Name("YomuSettingsDidChange")

    let file = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".config/yomu/config")
    private(set) var config = Config()
    private(set) var colors = ResolvedColors(ColorScheme())
    private(set) var problems: [String] = []
    private var sizeStep = 0.0
    private var watcher: FileWatcher?
    private var appearance: NSKeyValueObservation?

    private let themes: ThemeLibrary = {
        let home = FileManager.default.homeDirectoryForCurrentUser
        return ThemeLibrary(directories: [
            home.appendingPathComponent(".config/yomu/themes"),
            home.appendingPathComponent(".config/ghostty/themes"),
            Bundle.main.resourceURL!.appendingPathComponent("themes"),
            URL(fileURLWithPath: "/Applications/Ghostty.app/Contents/Resources/ghostty/themes"),
        ])
    }()

    func start() {
        load()
        watch()
        appearance = NSApp.observe(\.effectiveAppearance) { [weak self] _, _ in
            DispatchQueue.main.async { self?.load() }
        }
    }

    private func watch() {
        guard FileManager.default.fileExists(atPath: file.path) else { return }
        watcher = FileWatcher(file) { [weak self] in self?.load() }
    }

    private func load() {
        let text = (try? String(contentsOf: file, encoding: .utf8)) ?? ""
        config = Config(parsing: text)
        problems = config.problems

        let name: String
        switch config.theme {
        case .fixed(let fixed): name = fixed
        case .adaptive(let light, let dark):
            name = NSApp.effectiveAppearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua ? dark : light
        }
        let scheme = themes.scheme(named: name)
        if scheme == nil { problems.append("テーマ「\(name)」が見つかりません") }
        for family in config.fontFamily + config.codeFontFamily where !Self.isInstalled(family) {
            problems.append("フォント「\(family)」が見つかりません")
        }
        colors = ResolvedColors((scheme ?? ColorScheme()).overridden(by: config.colors))
        NotificationCenter.default.post(name: Self.didChange, object: nil)
    }

    var notice: String {
        problems.isEmpty ? "" : "設定ファイル（\((file.path as NSString).abbreviatingWithTildeInPath)）\n" + problems.joined(separator: "\n")
    }

    // MARK: CSS

    var css: String {
        let size = max(6, config.fontSize + sizeStep)
        let text = Self.stack(config.fontFamily, fallback: "-apple-system, 'Hiragino Sans', sans-serif")
        let code = Self.stack(config.codeFontFamily.isEmpty ? config.fontFamily : config.codeFontFamily, fallback: "ui-monospace, monospace")
        return ":root{\(colors.css)--font:\(text);--code-font:\(code);--size:\(size)px;--leading:\(leading(at: size));"
            + "--width:\(config.contentWidth)px;--smoothing:\(config.fontThicken ? "auto" : "antialiased")}"
    }

    /// Like Ghostty, line height starts from the font's own height, so the
    /// same `adjust-cell-height` gives the same spacing in both.
    private func leading(at size: Double) -> Double {
        let font = config.fontFamily.lazy.compactMap { NSFontManager.shared.font(withFamily: $0, traits: [], weight: 5, size: size) }.first
            ?? NSFont.systemFont(ofSize: size)
        let natural = font.ascender - font.descender + font.leading
        switch config.cellHeight {
        case .percent(let p): return natural * (1 + p / 100) / size
        case .points(let p): return (natural + p) / size
        }
    }

    private static func isInstalled(_ family: String) -> Bool {
        NSFontManager.shared.availableMembers(ofFontFamily: family)?.isEmpty == false
    }

    private static func stack(_ families: [String], fallback: String) -> String {
        (families.map { "'" + $0.filter { !"'\\<>{};\n".contains($0) } + "'" } + [fallback]).joined(separator: ", ")
    }

    // MARK: Menu actions

    @objc func enlarge() { step(by: 1) }
    @objc func shrink() { step(by: -1) }
    @objc func resetSize() { sizeStep = 0; NotificationCenter.default.post(name: Self.didChange, object: nil) }

    private func step(by amount: Double) {
        guard (6...120).contains(config.fontSize + sizeStep + amount) else { return }
        sizeStep += amount
        NotificationCenter.default.post(name: Self.didChange, object: nil)
    }

    @objc func openFile() {
        if !FileManager.default.fileExists(atPath: file.path) {
            try? FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
            try? FileManager.default.copyItem(at: Bundle.main.url(forResource: "config", withExtension: nil)!, to: file)
            watch()
        }
        let editor = URL(fileURLWithPath: "/System/Applications/TextEdit.app")
        let opener = NSWorkspace.shared.urlForApplication(toOpen: .plainText) ?? editor
        NSWorkspace.shared.open([file], withApplicationAt: opener == Bundle.main.bundleURL ? editor : opener, configuration: NSWorkspace.OpenConfiguration())
    }
}
