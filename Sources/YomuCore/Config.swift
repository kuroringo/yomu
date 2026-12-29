import Foundation

/// The settings file. Same syntax and, wherever the meaning is the same, the
/// same key names as Ghostty: `key = value`, `#` comments, an empty value
/// resets a key, a repeated `font-family` adds a fallback.
public struct Config: Equatable, Sendable {
    public enum CellHeight: Equatable, Sendable {
        case percent(Double)
        case points(Double)
    }

    public enum Theme: Equatable, Sendable {
        case fixed(String)
        case adaptive(light: String, dark: String)
    }

    public var fontFamily: [String] = []
    public var codeFontFamily: [String] = []
    public var fontSize = 18.0
    public var fontThicken = false
    public var cellHeight = CellHeight.percent(40)
    public var contentWidth = 840.0
    public var theme = Theme.adaptive(light: "Iceberg Light", dark: "Iceberg Dark")
    public var colors = ColorScheme()
    public var remembersWindow = true
    public var windowWidth: Double?
    public var windowHeight: Double?
    public var maximize = false
    public var fullscreen = false
    public var remoteImages = false
    public var editor: String?

    /// Problems found while reading, ready to show to the user.
    public var problems: [String] = []

    public init() {}

    public init(parsing text: String) {
        let defaults = Config()
        for entry in Entry.parse(text) {
            let value = entry.value
            let empty = value.isEmpty
            var valid = true

            func number(_ range: ClosedRange<Double>, _ path: WritableKeyPath<Config, Double>) {
                if empty { self[keyPath: path] = defaults[keyPath: path]; return }
                guard let n = Double(value), range.contains(n) else { valid = false; return }
                self[keyPath: path] = n
            }
            func bool(_ path: WritableKeyPath<Config, Bool>) {
                switch value {
                case "": self[keyPath: path] = defaults[keyPath: path]
                case "true": self[keyPath: path] = true
                case "false": self[keyPath: path] = false
                default: valid = false
                }
            }
            func size(_ path: WritableKeyPath<Config, Double?>) {
                if empty || value == "0" { self[keyPath: path] = nil; return }
                guard let n = Double(value), (200...20000).contains(n) else { valid = false; return }
                self[keyPath: path] = n
            }

            switch entry.key {
            case "font-family": if empty { fontFamily = [] } else { fontFamily.append(value) }
            case "font-family-code": if empty { codeFontFamily = [] } else { codeFontFamily.append(value) }
            case "font-size": number(6...120, \.fontSize)
            case "font-thicken": bool(\.fontThicken)
            case "adjust-cell-height":
                if empty {
                    cellHeight = defaults.cellHeight
                } else if value.hasSuffix("%"), let n = Double(value.dropLast()), (-50...300).contains(n) {
                    cellHeight = .percent(n)
                } else if let n = Double(value), (-50...200).contains(n) {
                    cellHeight = .points(n)
                } else {
                    valid = false
                }
            case "content-width": number(200...10000, \.contentWidth)
            case "theme":
                if empty { theme = defaults.theme } else if let parsed = Self.parseTheme(value) { theme = parsed } else { valid = false }
            case "window-save-state":
                switch value {
                case "", "default", "always": remembersWindow = true
                case "never": remembersWindow = false
                default: valid = false
                }
            case "window-width": size(\.windowWidth)
            case "window-height": size(\.windowHeight)
            case "maximize": bool(\.maximize)
            case "fullscreen": bool(\.fullscreen)
            case "remote-images": bool(\.remoteImages)
            case "editor": editor = empty ? nil : value
            default:
                switch colors.set(entry) {
                case .applied: break
                case .invalid: valid = false
                case .unknownKey: problems.append(String(localized: "Line \(entry.line): there is no setting named “\(entry.key)”"))
                }
            }
            if !valid { problems.append(String(localized: "Line \(entry.line): “\(value)” is not a valid value for \(entry.key)")) }
        }
        if (windowWidth == nil) != (windowHeight == nil) {
            problems.append(String(localized: "Set both window-width and window-height"))
        }
    }

    private static func parseTheme(_ value: String) -> Theme? {
        guard value.contains("light:") || value.contains("dark:") else { return .fixed(value) }
        var names: [String: String] = [:]
        for part in value.split(separator: ",") {
            let pair = part.split(separator: ":", maxSplits: 1).map { $0.trimmingCharacters(in: .whitespaces) }
            guard pair.count == 2, !pair[1].isEmpty else { return nil }
            names[pair[0]] = pair[1]
        }
        guard let light = names["light"], let dark = names["dark"] else { return nil }
        return .adaptive(light: light, dark: dark)
    }
}

/// One `key = value` line.
struct Entry {
    var line: Int
    var key: String
    var value: String

    static func parse(_ text: String) -> [Entry] {
        var entries: [Entry] = []
        let plain = text.hasPrefix("\u{FEFF}") ? String(text.dropFirst()) : text
        let lines = plain.replacingOccurrences(of: "\r\n", with: "\n").components(separatedBy: "\n")
        for (index, raw) in lines.enumerated() {
            let line = raw.trimmingCharacters(in: .whitespaces)
            if line.isEmpty || line.hasPrefix("#") { continue }
            let parts = line.split(separator: "=", maxSplits: 1, omittingEmptySubsequences: false)
            var value = parts.count > 1 ? parts[1].trimmingCharacters(in: .whitespaces) : ""
            if value.count >= 2, value.hasPrefix("\""), value.hasSuffix("\"") { value = String(value.dropFirst().dropLast()) }
            entries.append(Entry(line: index + 1, key: parts[0].trimmingCharacters(in: .whitespaces), value: value))
        }
        return entries
    }
}
