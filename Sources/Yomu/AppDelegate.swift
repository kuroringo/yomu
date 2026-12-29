import AppKit

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private let recentMenu = NSMenu(title: "最近使った項目")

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
            item("Yomu について", #selector(NSApplication.orderFrontStandardAboutPanel(_:))),
            .separator(),
            item("設定ファイルを開く", #selector(Settings.openFile), ",", target: Settings.shared),
            .separator(),
            item("Yomu を隠す", #selector(NSApplication.hide(_:)), "h"),
            item("ほかを隠す", #selector(NSApplication.hideOtherApplications(_:)), "h", [.command, .option]),
            .separator(),
            item("Yomu を終了", #selector(NSApplication.terminate(_:)), "q"),
        ])
        let recent = item("最近使った項目を開く", nil)
        recent.submenu = recentMenu
        recentMenu.delegate = self
        _ = menu("ファイル", [
            item("開く…", #selector(chooseFile(_:)), "o", target: self),
            recent,
            .separator(),
            item("エディタで編集", #selector(ViewerWindowController.edit(_:)), "\r", .shift),
            .separator(),
            item("閉じる", #selector(NSWindow.performClose(_:)), "w"),
        ])
        _ = menu("編集", [
            item("取り消す", Selector(("undo:")), "z"),
            .separator(),
            item("カット", #selector(NSText.cut(_:)), "x"),
            item("コピー", #selector(NSText.copy(_:)), "c"),
            item("ペースト", #selector(NSText.paste(_:)), "v"),
            item("すべてを選択", #selector(NSText.selectAll(_:)), "a"),
            .separator(),
            item("検索…", #selector(ViewerWindowController.find(_:)), "f"),
            item("次を検索", #selector(ViewerWindowController.findNext(_:)), "g"),
            item("前を検索", #selector(ViewerWindowController.findPrevious(_:)), "g", [.command, .shift]),
        ])
        let larger = item("文字を大きく", #selector(Settings.enlarge), "+", target: Settings.shared)
        // Also accept the key without Shift, on both US and Japanese keyboards.
        let largerAliases = ["=", ";"].map { key in
            let alias = item("文字を大きく", #selector(Settings.enlarge), key, target: Settings.shared)
            alias.isHidden = true
            alias.allowsKeyEquivalentWhenHidden = true
            return alias
        }
        _ = menu("表示", [larger] + largerAliases + [
            item("文字を小さく", #selector(Settings.shrink), "-", target: Settings.shared),
            item("文字を元の大きさに", #selector(Settings.resetSize), "0", target: Settings.shared),
            .separator(),
            item("フルスクリーンにする", #selector(NSWindow.toggleFullScreen(_:)), "f", [.command, .control]),
        ])
        NSApp.windowsMenu = menu("ウインドウ", [
            item("しまう", #selector(NSWindow.performMiniaturize(_:)), "m"),
            item("拡大/縮小", #selector(NSWindow.performZoom(_:))),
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
