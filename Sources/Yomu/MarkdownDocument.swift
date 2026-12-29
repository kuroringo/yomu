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

    override func makeWindowControllers() {
        guard let url = fileURL else { return }
        addWindowController(ViewerWindowController(url: url, text: text))
    }

    nonisolated static func decode(_ data: Data) -> String {
        if let text = String(data: data, encoding: .utf8) { return text }
        var converted: NSString?
        let options: [StringEncodingDetectionOptionsKey: Any] = [
            .suggestedEncodingsKey: [String.Encoding.shiftJIS.rawValue, String.Encoding.japaneseEUC.rawValue, String.Encoding.utf16.rawValue],
        ]
        NSString.stringEncoding(for: data, encodingOptions: options, convertedString: &converted, usedLossyConversion: nil)
        return converted as String? ?? String(decoding: data, as: UTF8.self)
    }

    @MainActor static func open(_ url: URL) {
        NSDocumentController.shared.openDocument(withContentsOf: url, display: true) { _, _, error in
            if let error { NSApp.presentError(error) }
        }
    }
}
