import AppKit
import YomuCore

/// Remembers the window's size, place and state between launches.
@MainActor
enum WindowMemory {
    private static let key = "WindowPlacement"
    private static var frozen = false

    /// Quitting tears windows down (and leaves full screen); that is not the
    /// state to remember.
    static func freeze() { frozen = true }
    static func resume() { frozen = false }

    static var saved: WindowPlacement? {
        UserDefaults.standard.dictionary(forKey: key).flatMap(WindowPlacement.init(dictionary:))
    }

    static func record(_ window: NSWindow, fullscreen: Bool) {
        guard !frozen, !window.isMiniaturized else { return }
        // In full screen the frame is the whole display: keep the frame to
        // return to and note only the state.
        var placement = saved ?? WindowPlacement(frame: window.frame, maximized: false, fullscreen: fullscreen)
        placement.fullscreen = fullscreen
        if !fullscreen {
            placement.frame = window.frame
            placement.maximized = window.screen.map { WindowPlacement.fills(window.frame, $0.visibleFrame) } ?? false
        }
        UserDefaults.standard.set(placement.dictionary, forKey: key)
    }

    /// Frame and full-screen state for the first window of a launch.
    static func opening() -> (frame: NSRect, fullscreen: Bool) {
        let config = Settings.shared.config
        let screens = NSScreen.screens.map(\.visibleFrame)
        if config.remembersWindow, let saved { return (saved.resolved(on: screens), saved.fullscreen) }
        let screen = NSScreen.main?.visibleFrame ?? screens.first ?? NSRect(x: 0, y: 0, width: 1200, height: 800)
        let frame = WindowPlacement.initial(width: config.windowWidth, height: config.windowHeight, maximize: config.maximize, on: screen)
        return (frame, config.fullscreen)
    }
}
