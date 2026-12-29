import AppKit

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private let recentMenu = NSMenu(title: String(localized: "Recent"))

    func applicationWillFinishLaunching(_ notification: Notification) {
        // Yomu restores its own window; the system's restoration would reopen
        // old documents next to the one being opened.
        UserDefaults.standard.set(false, forKey: "NSQuitAlwaysKeepsWindows")
        NSApp.mainMenu = makeMenu()
        Settings.shared.start()
    }

    // Launched without a file: ask for one.
    func applicationOpenUntitledFile(_ sender: NSApplication) -> Bool {
        chooseFile(nil)
        return true
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }

    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        WindowMemory.freeze()
        return .terminateNow
    }

    @objc func chooseFile(_ sender: Any?) {
        NSApp.activate()
        NSDocumentController.shared.beginOpenPanel { files in
            files?.forEach { MarkdownDocument.open($0) }
            // Cancelled with nothing open: no window would be left.
            if files == nil, NSDocumentController.shared.documents.isEmpty { NSApp.terminate(nil) }
        }
    }

    // MARK: Menu

    private func makeMenu() -> NSMenu {
        let bar = NSMenu()
        func menu(_ title: String, _ items: [NSMenuItem]) -> NSMenu {
            let holder = NSMenuItem()
            holder.submenu = NSMenu(title: title)
            holder.submenu!.items = items
            bar.addItem(holder)
            return holder.submenu!
        }
        func item(_ title: String, _ action: Selector?, _ key: String = "", _ modifiers: NSEvent.ModifierFlags = .command, target: AnyObject? = nil) -> NSMenuItem {
            let item = NSMenuItem(title: title, action: action, keyEquivalent: key)
            item.keyEquivalentModifierMask = modifiers
            item.target = target
            return item
        }

        _ = menu("Yomu", [
            item(String(localized: "About Yomu"), #selector(NSApplication.orderFrontStandardAboutPanel(_:))),
            .separator(),
            item(String(localized: "Open Settings File"), #selector(Settings.openFile), ",", target: Settings.shared),
            .separator(),
            item(String(localized: "Hide Yomu"), #selector(NSApplication.hide(_:)), "h"),
            item(String(localized: "Hide Others"), #selector(NSApplication.hideOtherApplications(_:)), "h", [.command, .option]),
            .separator(),
            item(String(localized: "Quit Yomu"), #selector(NSApplication.terminate(_:)), "q"),
        ])
        let recent = item(String(localized: "Open Recent"), nil)
        recent.submenu = recentMenu
        recentMenu.delegate = self
        _ = menu(String(localized: "File"), [
            item(String(localized: "Open…"), #selector(chooseFile(_:)), "o", target: self),
            recent,
            .separator(),
            item(String(localized: "Open in Editor"), #selector(ViewerWindowController.edit(_:)), "\r", .shift),
            .separator(),
            item(String(localized: "Close"), #selector(NSWindow.performClose(_:)), "w"),
        ])
        _ = menu(String(localized: "Edit"), [
            item(String(localized: "Undo"), Selector(("undo:")), "z"),
            .separator(),
            item(String(localized: "Cut"), #selector(NSText.cut(_:)), "x"),
            item(String(localized: "Copy"), #selector(NSText.copy(_:)), "c"),
            item(String(localized: "Paste"), #selector(NSText.paste(_:)), "v"),
            item(String(localized: "Select All"), #selector(NSText.selectAll(_:)), "a"),
            .separator(),
            item(String(localized: "Find…"), #selector(ViewerWindowController.find(_:)), "f"),
            item(String(localized: "Find Next"), #selector(ViewerWindowController.findNext(_:)), "g"),
            item(String(localized: "Find Previous"), #selector(ViewerWindowController.findPrevious(_:)), "g", [.command, .shift]),
        ])
        let larger = item(String(localized: "Make Text Bigger"), #selector(Settings.enlarge), "+", target: Settings.shared)
        // Also accept the key without Shift, on both US and Japanese keyboards.
        let largerAliases = ["=", ";"].map { key in
            let alias = item(String(localized: "Make Text Bigger"), #selector(Settings.enlarge), key, target: Settings.shared)
            alias.isHidden = true
            alias.allowsKeyEquivalentWhenHidden = true
            return alias
        }
        _ = menu(String(localized: "View"), [larger] + largerAliases + [
            item(String(localized: "Make Text Smaller"), #selector(Settings.shrink), "-", target: Settings.shared),
            item(String(localized: "Make Text Normal Size"), #selector(Settings.resetSize), "0", target: Settings.shared),
            .separator(),
            item(String(localized: "Enter Full Screen"), #selector(NSWindow.toggleFullScreen(_:)), "f", [.command, .control]),
        ])
        NSApp.windowsMenu = menu(String(localized: "Window"), [
            item(String(localized: "Minimize"), #selector(NSWindow.performMiniaturize(_:)), "m"),
            item(String(localized: "Zoom"), #selector(NSWindow.performZoom(_:))),
        ])
        return bar
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        guard menu === recentMenu else { return }
        menu.items = NSDocumentController.shared.recentDocumentURLs.map { url in
            let item = NSMenuItem(title: url.lastPathComponent, action: #selector(openRecent(_:)), keyEquivalent: "")
            item.target = self
            item.representedObject = url
            item.toolTip = url.path
            return item
        }
    }

    @objc private func openRecent(_ sender: NSMenuItem) {
        guard let url = sender.representedObject as? URL else { return }
        MarkdownDocument.open(url)
    }
}
