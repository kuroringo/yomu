import UniformTypeIdentifiers
import WebKit
import YomuCore

@MainActor
final class ViewerWindowController: NSWindowController, NSWindowDelegate, WKNavigationDelegate, WKScriptMessageHandler, NSMenuItemValidation {
    private var url: URL
    private var text: String
    private let web: WKWebView
    private let resources = PageResources()
    private var watcher: FileWatcher?
    private var ready = false
    private var fragment: String?
    private var reloading: Task<Void, Never>?
    private var crashes: [Date] = []
    private var changingScreenMode = false

    init(url: URL, text: String) {
        self.url = url
        self.text = text
        let configuration = WKWebViewConfiguration()
        configuration.setURLSchemeHandler(resources, forURLScheme: "yomu")
        configuration.websiteDataStore = .nonPersistent()
        web = WKWebView(frame: .zero, configuration: configuration)

        WindowMemory.resume()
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
        if web.responds(to: Selector(("_setDrawsBackground:"))) { web.setValue(false, forKey: "drawsBackground") }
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

    func fileMoved(to new: URL) {
        guard new != url else { return }
        Task { [weak self] in
            // Give an editor that saves by renaming the time to write the new file.
            try? await Task.sleep(for: .milliseconds(700))
            guard let self, let document = document as? NSDocument, document.fileURL == new else { return }
            if FileManager.default.fileExists(atPath: url.path) {
                document.fileURL = url
            } else {
                ReadingPositions[new.path] = ReadingPositions[url.path]
                url = new
                watcher = FileWatcher(new) { [weak self] in self?.reload() }
                render() // pictures are now looked up next to the new place
                reload()
            }
        }
    }

    private func reload() {
        let url = url
        func read() async -> String? {
            await Task.detached { (try? Data(contentsOf: url)).map(MarkdownDocument.decode) }.value
        }
        reloading?.cancel()
        reloading = Task {
            guard var fresh = await read() else { return }
            // Much shorter than before: perhaps only half written. Look again
            // before showing it.
            if fresh.utf8.count < text.utf8.count / 2 {
                try? await Task.sleep(for: .milliseconds(400))
                guard !Task.isCancelled, let second = await read() else { return }
                fresh = second
            }
            guard !Task.isCancelled, fresh != text else { return }
            text = fresh
            render()
        }
    }

    @objc private func applySettings() {
        let settings = Settings.shared
        let background = settings.colors.background
        let color = NSColor(srgbRed: background.red, green: background.green, blue: background.blue, alpha: 1)
        window?.backgroundColor = color
        window?.appearance = NSAppearance(named: settings.colors.isDark ? .darkAqua : .aqua)
        web.underPageBackgroundColor = color
        if ready, resources.allowsRemoteImages != settings.config.remoteImages { loadPage() }
        call("style", settings.css)
        call("notice", settings.notice)
    }

    func userContentController(_ controller: WKUserContentController, didReceive message: WKScriptMessage) {
        guard message.frameInfo.isMainFrame, let body = message.body as? [String: Any] else { return }
        switch body["type"] as? String {
        case "ready":
            // The setting may have changed while the page was loading.
            if resources.allowsRemoteImages != Settings.shared.config.remoteImages { return loadPage() }
            ready = true
            call("style", Settings.shared.css)
            if crashes.count > 2 { return call("notice", String(localized: "This document could not be shown.")) }
            render(at: ReadingPositions[url.path])
            call("notice", Settings.shared.notice)
            if let fragment { goTo(fragment) }
            fragment = nil
        case "edit":
            if let editor = Editor.configured { Editor.open(url, line: (body["line"] as? Int ?? 0) + 1, with: editor) }
        case "quit":
            NSApp.terminate(nil)
        case "position":
            ReadingPositions[url.path] = body["position"] as? [String: Double]
        case "link":
            if let href = body["href"] as? String { follow(href) }
        default: break
        }
    }

    private func follow(_ href: String) {
        if let link = URL(string: href), let scheme = link.scheme?.lowercased() {
            if ["http", "https", "mailto"].contains(scheme) { NSWorkspace.shared.open(link) } else { NSSound.beep() }
            return
        }
        let parts = href.split(separator: "#", maxSplits: 1, omittingEmptySubsequences: false).map(String.init)
        guard let path = parts.first, !path.isEmpty else { return }
        let file = URL(fileURLWithPath: path.removingPercentEncoding ?? path, relativeTo: url.deletingLastPathComponent()).standardizedFileURL
        guard FileManager.default.fileExists(atPath: file.path) else { NSSound.beep(); return }
        let type = UTType(filenameExtension: file.pathExtension)
        if type?.conforms(to: UTType("net.daringfireball.markdown")!) == true || type?.conforms(to: .plainText) == true {
            MarkdownDocument.open(file, at: parts.count > 1 ? parts[1] : nil)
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
        // A document that keeps bringing the page down is not shown again.
        crashes = crashes.filter { $0.timeIntervalSinceNow > -30 } + [Date()]
        loadPage()
    }

    private func loadPage() {
        ready = false
        web.load(URLRequest(url: PageResources.page))
    }

    func goTo(_ fragment: String) {
        if ready { call("goTo", fragment) } else { self.fragment = fragment }
    }

    // MARK: Editing elsewhere

    /// The page answers with an "edit" message that says which line is being read.
    @objc func edit(_ sender: Any?) { call("edit") }

    func validateMenuItem(_ item: NSMenuItem) -> Bool {
        item.action != #selector(edit(_:)) || Editor.configured != nil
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
    func windowDidFailToExitFullScreen(_ window: NSWindow) { changingScreenMode = false }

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
        reloading?.cancel()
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
