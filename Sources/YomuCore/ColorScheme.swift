import Foundation

/// Colors in Ghostty's theme format. Used both for theme files and for the
/// color keys in the settings file, which override the theme.
public struct ColorScheme: Equatable, Sendable {
    public var background: Color?
    public var foreground: Color?
    public var selectionBackground: Color?
    public var selectionForeground: Color?
    public var palette: [Int: Color] = [:]

    public init() {}

    public init(themeFile text: String) {
        for entry in Entry.parse(text) { _ = set(entry) }
    }

    enum Result { case applied, invalid, unknownKey }

    mutating func set(_ entry: Entry) -> Result {
        func color(_ path: WritableKeyPath<ColorScheme, Color?>) -> Result {
            if entry.value.isEmpty { self[keyPath: path] = nil; return .applied }
            guard let color = Color(entry.value) else { return .invalid }
            self[keyPath: path] = color
            return .applied
        }
        switch entry.key {
        case "background": return color(\.background)
        case "foreground": return color(\.foreground)
        case "selection-background": return color(\.selectionBackground)
        case "selection-foreground": return color(\.selectionForeground)
        case "palette":
            if entry.value.isEmpty { palette = [:]; return .applied }
            let parts = entry.value.split(separator: "=", maxSplits: 1).map { $0.trimmingCharacters(in: .whitespaces) }
            guard parts.count == 2, let index = Int(parts[0]), (0...255).contains(index), let color = Color(parts[1]) else { return .invalid }
            palette[index] = color
            return .applied
        default: return .unknownKey
        }
    }

    public func overridden(by other: ColorScheme) -> ColorScheme {
        var result = self
        result.background = other.background ?? background
        result.foreground = other.foreground ?? foreground
        result.selectionBackground = other.selectionBackground ?? selectionBackground
        result.selectionForeground = other.selectionForeground ?? selectionForeground
        result.palette.merge(other.palette) { $1 }
        return result
    }
}

/// A color scheme with every gap filled in.
public struct ResolvedColors: Equatable, Sendable {
    public let background, foreground, selectionBackground, selectionForeground: Color
    /// red, green, yellow, blue, magenta, cyan — palette slots 1 to 6.
    public let accents: [Color]

    public init(_ scheme: ColorScheme) {
        let background = scheme.background ?? Color("#161821")!
        let foreground = scheme.foreground ?? Color("#c6c8d1")!
        self.background = background
        self.foreground = foreground
        selectionBackground = scheme.selectionBackground ?? foreground
        selectionForeground = scheme.selectionForeground ?? background
        accents = (1...6).map { (scheme.palette[$0] ?? foreground).readable(on: background, towards: foreground) }
    }

    public var isDark: Bool { background.luminance < foreground.luminance }

    public var css: String {
        let names = ["red", "green", "yellow", "blue", "magenta", "cyan"]
        return "color-scheme:\(isDark ? "dark" : "light");--bg:\(background.hex);--fg:\(foreground.hex);"
            + "--selection-bg:\(selectionBackground.hex);--selection-fg:\(selectionForeground.hex);"
            + zip(names, accents).map { "--\($0):\($1.hex);" }.joined()
    }
}

/// Finds theme files by name, the way Ghostty does.
public struct ThemeLibrary: Sendable {
    public var directories: [URL]

    public init(directories: [URL]) { self.directories = directories }

    public func scheme(named name: String) -> ColorScheme? {
        let candidates: [URL]
        if name.hasPrefix("/") || name.hasPrefix("~/") {
            candidates = [URL(fileURLWithPath: (name as NSString).expandingTildeInPath)]
        } else if name.contains("/") {
            return nil
        } else {
            candidates = directories.map { $0.appendingPathComponent(name) }
        }
        for url in candidates {
            if let text = try? String(contentsOf: url, encoding: .utf8) { return ColorScheme(themeFile: text) }
        }
        return nil
    }
}
