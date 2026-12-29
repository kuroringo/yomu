import AppKit

/// Hands a file over to the editor named in the settings.
@MainActor
enum Editor {
    /// The editor from the settings. Without one, Shift-Return does nothing.
    static var configured: URL? { Settings.shared.config.editor.flatMap(find) }

    static func open(_ file: URL, line: Int = 1, with app: URL) {
        if Bundle(url: app)?.bundleIdentifier == "org.vim.MacVim", let link = macVimLink(to: file, line: line) {
            NSWorkspace.shared.open([link], withApplicationAt: app, configuration: NSWorkspace.OpenConfiguration())
        } else {
            NSWorkspace.shared.open([file], withApplicationAt: app, configuration: NSWorkspace.OpenConfiguration())
        }
    }

    /// For the settings file, which has to open even before an editor is set.
    static var standard: URL {
        let textEdit = URL(fileURLWithPath: "/System/Applications/TextEdit.app")
        let app = NSWorkspace.shared.urlForApplication(toOpen: .plainText) ?? textEdit
        return app == Bundle.main.bundleURL ? textEdit : app
    }

    /// Accepts "MacVim", "MacVim.app" or a full path.
    static func find(_ name: String) -> URL? {
        let bundle = name.hasSuffix(".app") ? name : name + ".app"
        let home = FileManager.default.homeDirectoryForCurrentUser.path
        let paths = bundle.hasPrefix("/") || bundle.hasPrefix("~")
            ? [(bundle as NSString).expandingTildeInPath]
            : ["/Applications/", home + "/Applications/", "/System/Applications/", "/Applications/Utilities/"].map { $0 + bundle }
        return paths.first { FileManager.default.fileExists(atPath: $0) }.map { URL(fileURLWithPath: $0) }
    }

    /// MacVim can open a file at a line. It wants the file's address encoded
    /// twice (:help macvim-url-handler).
    private static func macVimLink(to file: URL, line: Int) -> URL? {
        let allowed = CharacterSet(charactersIn: "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789-._~/:")
        return file.absoluteString.addingPercentEncoding(withAllowedCharacters: allowed).flatMap { URL(string: "mvim://open?url=\($0)&line=\(line)") }
    }
}
