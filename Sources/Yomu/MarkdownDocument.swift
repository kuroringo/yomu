import AppKit

/// A read-only document: NSDocument supplies the recent items, the title bar
/// icon and "already open" handling.
@objc(MarkdownDocument)
final class MarkdownDocument: NSDocument {
    nonisolated(unsafe) private(set) var text = ""

    override class var autosavesInPlace: Bool { false }
    override class func canConcurrentlyReadDocuments(ofType typeName: String) -> Bool { true }
    override var isDocumentEdited: Bool { false }

    override nonisolated func read(from data: Data, ofType typeName: String) throws {
        text = Self.decode(data)
    }

    // AppKit follows a file that is renamed. The window has to decide whether
    // that was a real rename or an editor putting the old version aside.
    override var fileURL: URL? {
        didSet {
            guard let fileURL, fileURL != oldValue else { return }
            DispatchQueue.main.async { [weak self] in
                for case let viewer as ViewerWindowController in self?.windowControllers ?? [] { viewer.fileMoved(to: fileURL) }
            }
        }
    }

    override func makeWindowControllers() {
        guard let url = fileURL else { return }
        addWindowController(ViewerWindowController(url: url, text: text))
    }

    nonisolated static func decode(_ data: Data) -> String {
        // Two encodings that pass for UTF-8: ISO-2022-JP is plain ASCII with
        // escape marks, UTF-16 of ASCII text has a zero in every other byte.
        if data.range(of: Data([0x1B, 0x24])) != nil, let text = String(data: data, encoding: .iso2022JP) { return text }
        let sample = data.prefix(2000)
        if sample.count >= 4, sample.lazy.filter({ $0 == 0 }).count * 5 > sample.count {
            let little = sample.enumerated().lazy.filter { $0.offset % 2 == 1 && $0.element == 0 }.count
            let big = sample.enumerated().lazy.filter { $0.offset % 2 == 0 && $0.element == 0 }.count
            if sample.starts(with: [0xFF, 0xFE]) == false, sample.starts(with: [0xFE, 0xFF]) == false,
               let text = String(data: data, encoding: little >= big ? .utf16LittleEndian : .utf16BigEndian) { return text }
        }
        if let text = String(data: data, encoding: .utf8) { return text }
        // Mostly UTF-8 with a few bad bytes, such as a file cut off in the
        // middle: keep it rather than guess another encoding for all of it.
        let repaired = String(decoding: data, as: UTF8.self)
        let bad = repaired.unicodeScalars.lazy.filter { $0 == "\u{FFFD}" }.count
        let multibyte = repaired.unicodeScalars.lazy.filter { $0.value > 0x7F && $0 != "\u{FFFD}" }.count
        if bad * 10 <= multibyte { return repaired }
        var converted: NSString?
        let options: [StringEncodingDetectionOptionsKey: Any] = [
            .suggestedEncodingsKey: [String.Encoding.shiftJIS.rawValue, String.Encoding.japaneseEUC.rawValue, String.Encoding.utf16.rawValue],
        ]
        NSString.stringEncoding(for: data, encodingOptions: options, convertedString: &converted, usedLossyConversion: nil)
        return converted as String? ?? String(decoding: data, as: UTF8.self)
    }

    @MainActor static func open(_ url: URL, at fragment: String? = nil) {
        NSDocumentController.shared.openDocument(withContentsOf: url, display: true) { document, _, error in
            if let error { NSApp.presentError(error) }
            if let fragment { (document?.windowControllers.first as? ViewerWindowController)?.goTo(fragment) }
        }
    }
}
