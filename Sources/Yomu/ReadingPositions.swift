import Foundation

/// Where each file was last being read. Keeps the most recent 300.
@MainActor
enum ReadingPositions {
    private static let key = "ReadingPositions"

    static subscript(path: String) -> [String: Double]? {
        get { all[path].map { ["line": $0["line"] ?? 0, "into": $0["into"] ?? 0] } }
        set {
            var positions = all
            positions[path] = newValue.map { $0.merging(["at": Date().timeIntervalSince1970]) { $1 } }
            if positions.count > 300, let oldest = positions.min(by: { $0.value["at"] ?? 0 < $1.value["at"] ?? 0 }) { positions[oldest.key] = nil }
            UserDefaults.standard.set(positions, forKey: key)
        }
    }

    private static var all: [String: [String: Double]] {
        UserDefaults.standard.dictionary(forKey: key) as? [String: [String: Double]] ?? [:]
    }
}
