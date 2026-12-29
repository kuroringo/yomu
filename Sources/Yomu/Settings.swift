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
        watcher = FileWatcher(file) { [weak self] in self?.load() }
        appearance = NSApp.observe(\.effectiveAppearance) { [weak self] _, _ in
            DispatchQueue.main.async { self?.load() }
        }
    }


    private func load() {
        let data = (try? Data(contentsOf: file)) ?? Data()
        config = Config(parsing: String(decoding: data, as: UTF8.self))
        problems = config.problems
        if String(data: data, encoding: .utf8) == nil { problems.append(String(localized: "The file has to be in UTF-8")) }
        if let editor = config.editor, Editor.find(editor) == nil { problems.append(String(localized: "Editor “\(editor)” was not found")) }

        let name: String
        switch config.theme {
        case .fixed(let fixed): name = fixed
        case .adaptive(let light, let dark):
            name = NSApp.effectiveAppearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua ? dark : light
        }
        let scheme = themes.scheme(named: name)
        if scheme == nil { problems.append(String(localized: "Theme “\(name)” was not found")) }
        for family in config.fontFamily + config.codeFontFamily where !Self.isInstalled(family) {
            problems.append(String(localized: "Font “\(family)” was not found"))
        }
        colors = ResolvedColors((scheme ?? ColorScheme()).overridden(by: config.colors))
        NotificationCenter.default.post(name: Self.didChange, object: nil)
    }

    var notice: String {
        problems.isEmpty ? "" : String(localized: "Settings file (\((file.path as NSString).abbreviatingWithTildeInPath))") + "\n" + problems.joined(separator: "\n")
    }

    // MARK: CSS

    var css: String {
        let size = max(6, config.fontSize + sizeStep)
        let text = Self.stack(config.fontFamily, fallback: "-apple-system, \(Self.regionalFont), sans-serif")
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
        let height = switch config.cellHeight {
        case .percent(let p): natural * (1 + p / 100)
        case .points(let p): natural + p
        }
        return max(0.7, height / size)
    }

    /// For the characters the system font leaves open.
    private static let regionalFont = switch Bundle.main.preferredLocalizations.first {
    case "ko": "'Apple SD Gothic Neo'"
    case "zh-Hant": "'PingFang TC'"
    default: "'Hiragino Sans'"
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
        }
        Editor.open(file, with: Editor.configured ?? Editor.standard)
    }
}
