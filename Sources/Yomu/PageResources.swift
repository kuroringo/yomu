import UniformTypeIdentifiers
import WebKit
import YomuCore

/// Serves the page (yomu://app/…) and local images (yomu://file/…) to the web
/// view, which has no other access to the disk.
@MainActor
final class PageResources: NSObject, WKURLSchemeHandler {
    static let page = URL(string: "yomu://app/index.html")!
    private var running: Set<ObjectIdentifier> = []
    /// Whether the page now in the web view was allowed to load remote images.
    private(set) var allowsRemoteImages = false

    func webView(_ webView: WKWebView, start task: any WKURLSchemeTask) {
        let url = task.request.url!
        if url == Self.page {
            allowsRemoteImages = Settings.shared.config.remoteImages
            return respond(to: task, with: Data(Self.html.utf8), type: "text/html")
        }
        let isImage = url.host == "file"
        let source = switch url.host {
        case "file": URL(fileURLWithPath: url.path)
        case "app": containedFile(url.path, in: Bundle.main.resourceURL!.appendingPathComponent("web"))
        default: nil as URL?
        }
        guard let file = source else { return task.didFailWithError(URLError(.noPermissionsToReadFile)) }
        let id = ObjectIdentifier(task)
        running.insert(id)
        Task {
            let result = await Task.detached { () -> (Data, String)? in
                guard let type = UTType(filenameExtension: file.pathExtension), !isImage || type.conforms(to: .image),
                      let data = try? Data(contentsOf: file) else { return nil }
                return (data, type.preferredMIMEType ?? "application/octet-stream")
            }.value
            // Answering a cancelled request raises an exception.
            guard running.remove(id) != nil else { return }
            if let (data, type) = result { respond(to: task, with: data, type: type) } else { task.didFailWithError(URLError(.fileDoesNotExist)) }
        }
    }

    func webView(_ webView: WKWebView, stop task: any WKURLSchemeTask) {
        running.remove(ObjectIdentifier(task))
    }

    private func respond(to task: any WKURLSchemeTask, with data: Data, type: String) {
        task.didReceive(URLResponse(url: task.request.url!, mimeType: type, expectedContentLength: data.count, textEncodingName: type.hasPrefix("text/") ? "utf-8" : nil))
        task.didReceive(data)
        task.didFinish()
    }

    private static var html: String {
        let template = try! String(contentsOf: Bundle.main.url(forResource: "index", withExtension: "html", subdirectory: "web")!, encoding: .utf8)
        return template
            .replacingOccurrences(of: "{{LANGUAGE}}", with: Bundle.main.preferredLocalizations.first ?? "en")
            .replacingOccurrences(of: "{{STYLE}}", with: Settings.shared.css)
            .replacingOccurrences(of: "{{IMAGES}}", with: "yomu: data:" + (Settings.shared.config.remoteImages ? " https: http:" : ""))
    }
}
