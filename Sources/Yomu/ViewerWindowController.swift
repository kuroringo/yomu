import UniformTypeIdentifiers
import WebKit
import YomuCore

@MainActor
final class ViewerWindowController: NSWindowController, NSWindowDelegate, WKNavigationDelegate, WKScriptMessageHandler {
    private let url: URL
    private var text: String
    private let web: WKWebView
    private let resources = PageResources()
    private var watcher: FileWatcher?
    private var ready = false
    private var remoteImages = false
    private var changingScreenMode = false

    init(url: URL, text: String) {
        self.url = url
        self.text = text
        let configuration = WKWebViewConfiguration()
        configuration.setURLSchemeHandler(resources, forURLScheme: "yomu")
        configuration.websiteDataStore = .nonPersistent()
        web = WKWebView(frame: .zero, configuration: configuration)

        let neighbour = NSDocumentController.shared.documents.lazy.compactMap { $0.windowControllers.first?.window }.first
        let opening = neighbour.map { ($0.frame, false) } ?? WindowMemory.opening()
        let window = NSWindow(contentRect: opening.0, styleMask: [.titled, .closable, .miniaturizable, .resizable], backing: .buffered, defer: true)
        super.init(window: window)

        configuration.userContentController.add(WeakHandler(self), name: "yomu")
        shouldCascadeWindows = false
        window.setFrame(opening.0, display: false)
        window.minSize = NSSize(width: 320, height: 200)
        window.titlebarAppearsTransparent = true
        window.isRestorable = false
        window.collectionBehavior.insert(.fullScreenPrimary)
        window.tabbingMode = .preferred
        window.contentView = web
        window.delegate = self
        web.navigationDelegate = self
        web.allowsMagnification = false
        // WebKit drops the picture of a window that stays out of sight and draws
        // it again when it returns. Until then show the theme's background, not
        // the system's gray or white.
        web.setValue(false, forKey: "drawsBackground")
        if #available(macOS 13.3, *) { web.isInspectable = false }

        NotificationCenter.default.addObserver(self, selector: #selector(applySettings), name: Settings.didChange, object: nil)
        applySettings()
        web.load(URLRequest(url: PageResources.page))
        watcher = FileWatcher(url) { [weak self] in self?.reload() }
        if opening.1 {
            DispatchQueue.main.async { if !window.styleMask.contains(.fullScreen) { window.toggleFullScreen(nil) } }
        }
    }

    required init?(coder: NSCoder) { fatalError() }

    // MARK: Content

    private func call(_ function: String, _ argument: Any? = nil) {
        guard ready else { return }
        web.callAsyncJavaScript("yomu.\(function)(value)", arguments: ["value": argument ?? NSNull()], in: nil, in: .page)
    }

    private func render(at position: [String: Double]? = nil) {
        call("render", ["text": text, "directory": url.deletingLastPathComponent().path, "position": position ?? NSNull()] as [String: Any])
    }

    private func reload() {
        let url = url
        Task {
            guard let data = await Task.detached(operation: { try? Data(contentsOf: url) }).value else { return }
            let fresh = MarkdownDocument.decode(data)
            if fresh != text {
                text = fresh
                render()
            }
        }
    }

    @objc private func applySettings() {
        let settings = Settings.shared
        let background = settings.colors.background
        let color = NSColor(srgbRed: background.red, green: background.green, blue: background.blue, alpha: 1)
        window?.backgroundColor = color
        window?.appearance = NSAppearance(named: settings.colors.isDark ? .darkAqua : .aqua)
        web.underPageBackgroundColor = color
        if ready, remoteImages != settings.config.remoteImages {
            ready = false
            web.load(URLRequest(url: PageResources.page))
        }
        remoteImages = settings.config.remoteImages
        call("style", settings.css)
        call("notice", settings.notice)
    }

    func userContentController(_ controller: WKUserContentController, didReceive message: WKScriptMessage) {
        guard message.frameInfo.isMainFrame, let body = message.body as? [String: Any] else { return }
        switch body["type"] as? String {
        case "ready":
            ready = true
            call("style", Settings.shared.css)
            render(at: ReadingPositions[url.path])
            call("notice", Settings.shared.notice)
        case "position":
            ReadingPositions[url.path] = body["position"] as? [String: Double]
        case "link":
            if let href = body["href"] as? String { follow(href) }
        default: break
        }
    }

    private func follow(_ href: String) {
        if let link = URL(string: href), let scheme = link.scheme?.lowercased(), scheme != "file" {
            if ["http", "https", "mailto", "obsidian"].contains(scheme) { NSWorkspace.shared.open(link) } else { NSSound.beep() }
            return
        }
        let path = href.split(separator: "#", maxSplits: 1, omittingEmptySubsequences: false)[0]
        let decoded = String(path).removingPercentEncoding ?? String(path)
        let file = decoded.hasPrefix("file://") ? URL(fileURLWithPath: String(decoded.dropFirst(7))) : URL(fileURLWithPath: decoded, relativeTo: url.deletingLastPathComponent()).standardizedFileURL
        guard FileManager.default.fileExists(atPath: file.path) else { NSSound.beep(); return }
        let type = UTType(filenameExtension: file.pathExtension)
        if type?.conforms(to: UTType("net.daringfireball.markdown")!) == true || type?.conforms(to: .plainText) == true {
            MarkdownDocument.open(file)
        } else {
            // Never run something just because a document links to it.
            NSWorkspace.shared.activateFileViewerSelecting([file])
        }
    }

    // MARK: Navigation

    func webView(_ webView: WKWebView, decidePolicyFor action: WKNavigationAction) async -> WKNavigationActionPolicy {
        guard let target = action.request.url else { return .cancel }
        if target == PageResources.page { return .allow }
        // A file dropped on the window.
        if target.isFileURL { MarkdownDocument.open(target) }
        return .cancel
    }

    func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
        ready = false
        web.load(URLRequest(url: PageResources.page))
    }

    // MARK: Find

    @objc func find(_ sender: Any?) {
        window?.makeFirstResponder(web)
        call("find")
    }
    @objc func findNext(_ sender: Any?) { call("findStep", 1) }
    @objc func findPrevious(_ sender: Any?) { call("findStep", -1) }

    // MARK: Window state

    private func remember() {
        guard let window, window.isVisible, !changingScreenMode else { return }
        WindowMemory.record(window, fullscreen: window.styleMask.contains(.fullScreen))
    }

    func windowDidMove(_ notification: Notification) { remember() }
    func windowDidResize(_ notification: Notification) { remember() }
    func windowWillEnterFullScreen(_ notification: Notification) { changingScreenMode = true }
    func windowDidEnterFullScreen(_ notification: Notification) { changingScreenMode = false; remember() }
    func windowWillExitFullScreen(_ notification: Notification) { changingScreenMode = true }
    func windowDidExitFullScreen(_ notification: Notification) { changingScreenMode = false; remember() }
    func windowDidFailToEnterFullScreen(_ window: NSWindow) { changingScreenMode = false }

    func windowShouldClose(_ sender: NSWindow) -> Bool {
        // Closing the last window quits the app.
        if NSDocumentController.shared.documents.count <= 1 {
            remember()
            WindowMemory.freeze()
        }
        return true
    }

    func windowWillClose(_ notification: Notification) {
        watcher = nil
        web.configuration.userContentController.removeAllScriptMessageHandlers()
    }
}

/// WKUserContentController keeps a strong reference to its handler.
private final class WeakHandler: NSObject, WKScriptMessageHandler {
    private weak var target: ViewerWindowController?
    init(_ target: ViewerWindowController) { self.target = target }
    func userContentController(_ controller: WKUserContentController, didReceive message: WKScriptMessage) {
        target?.userContentController(controller, didReceive: message)
    }
}
