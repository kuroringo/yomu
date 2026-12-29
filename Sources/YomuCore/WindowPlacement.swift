import CoreGraphics
import Foundation

/// How the window looked when it was last used.
public struct WindowPlacement: Equatable, Sendable {
    public var frame: CGRect
    public var maximized: Bool
    public var fullscreen: Bool

    public init(frame: CGRect, maximized: Bool, fullscreen: Bool) {
        (self.frame, self.maximized, self.fullscreen) = (frame, maximized, fullscreen)
    }

    public init?(dictionary: [String: Any]) {
        guard let text = dictionary["frame"] as? String else { return nil }
        let frame = NSRectFromString(text)
        guard frame.width > 0, frame.height > 0 else { return nil }
        self.init(frame: frame, maximized: dictionary["maximized"] as? Bool ?? false, fullscreen: dictionary["fullscreen"] as? Bool ?? false)
    }

    public var dictionary: [String: Any] {
        ["frame": NSStringFromRect(frame), "maximized": maximized, "fullscreen": fullscreen]
    }

    /// Window managers leave small gaps, so "fills the screen" is approximate.
    public static func fills(_ frame: CGRect, _ screen: CGRect) -> Bool {
        abs(frame.minX - screen.minX) <= 12 && abs(frame.maxX - screen.maxX) <= 12
            && abs(frame.minY - screen.minY) <= 12 && abs(frame.maxY - screen.maxY) <= 12
    }

    /// The frame to open with on the screens attached now, which may differ
    /// from last time. `screens` are visible frames, main screen first.
    public func resolved(on screens: [CGRect]) -> CGRect {
        guard let main = screens.first else { return frame }
        func overlap(_ s: CGRect) -> CGFloat {
            let common = s.intersection(frame)
            return common.isNull ? 0 : common.width * common.height
        }
        let best = screens.max { overlap($0) < overlap($1) }!
        let screen = overlap(best) > 0 ? best : main
        if maximized { return Self.fills(frame, screen) ? frame : screen }
        return Self.fit(frame, in: screen)
    }

    /// The configured or built-in size, centered.
    public static func initial(width: Double?, height: Double?, maximize: Bool, on screen: CGRect) -> CGRect {
        if maximize { return screen }
        var size = CGSize(width: min(1000, screen.width), height: screen.height * 0.85)
        if let width, let height { size = CGSize(width: width, height: height) }
        size = CGSize(width: min(size.width, screen.width), height: min(size.height, screen.height))
        let origin = CGPoint(x: (screen.midX - size.width / 2).rounded(), y: (screen.midY - size.height / 2).rounded())
        return CGRect(origin: origin, size: CGSize(width: size.width.rounded(), height: size.height.rounded()))
    }

    private static func fit(_ frame: CGRect, in screen: CGRect) -> CGRect {
        var f = frame
        f.size.width = min(f.width, screen.width)
        f.size.height = min(f.height, screen.height)
        f.origin.x = min(max(f.minX, screen.minX), screen.maxX - f.width)
        f.origin.y = min(max(f.minY, screen.minY), screen.maxY - f.height)
        return f
    }
}
