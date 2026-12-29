import Foundation

/// The file at `path` inside `directory`, or nil when the path leads out of it.
/// Expects a decoded path, so an encoded ".." is caught as well.
public func containedFile(_ path: String, in directory: URL) -> URL? {
    let base = directory.standardizedFileURL
    let file = base.appendingPathComponent(path).standardizedFileURL
    return file.path.hasPrefix(base.path + "/") ? file : nil
}
