import Foundation

/// Reports changes to one path. Many programs save by writing a new file and
/// renaming it over the old one, so the watch is set up again whenever the
/// file it is attached to goes away. The file may also not exist yet.
@MainActor
final class FileWatcher {
    private let url: URL
    private let onChange: @MainActor () -> Void
    private var sources: [DispatchSourceFileSystemObject] = []
    private var pending: DispatchWorkItem?
    private var firstUnreported: Date?

    init(_ url: URL, onChange: @escaping @MainActor () -> Void) {
        self.url = url
        self.onChange = onChange
        attach(retryAfter: 0.05)
    }

    deinit { sources.forEach { $0.cancel() } }

    private func attach(retryAfter delay: Double, reportWhenFound: Bool = false) {
        guard sources.isEmpty else { return }
        guard let file = watch(flags: O_EVTONLY) else {
            // Ask often at first, for a file that is just being replaced.
            DispatchQueue.main.asyncAfter(deadline: .now() + delay) { [weak self] in
                self?.attach(retryAfter: min(delay * 1.5, 3), reportWhenFound: true)
            }
            return
        }
        sources = [file]
        // Also notice a symbolic link that is pointed somewhere else.
        if (try? FileManager.default.destinationOfSymbolicLink(atPath: url.path)) != nil, let link = watch(flags: O_EVTONLY | O_SYMLINK) { sources.append(link) }
        if reportWhenFound { report() }
    }

    private func watch(flags: Int32) -> DispatchSourceFileSystemObject? {
        let descriptor = open(url.path, flags)
        guard descriptor >= 0 else { return nil }
        let source = DispatchSource.makeFileSystemObjectSource(fileDescriptor: descriptor, eventMask: [.write, .extend, .delete, .rename], queue: .main)
        source.setEventHandler { [weak self, weak source] in
            MainActor.assumeIsolated {
                guard let self, let source, !source.isCancelled else { return }
                if !source.data.isDisjoint(with: [.delete, .rename]) {
                    self.sources.forEach { $0.cancel() }
                    self.sources = []
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.03) { [weak self] in self?.attach(retryAfter: 0.05) }
                }
                self.report()
            }
        }
        source.setCancelHandler { close(descriptor) }
        source.resume()
        return source
    }

    /// Waits for a pause in the writing, but not longer than half a second:
    /// some programs write for minutes without one.
    private func report() {
        pending?.cancel()
        let first = firstUnreported ?? Date()
        firstUnreported = first
        let work = DispatchWorkItem { [weak self] in
            MainActor.assumeIsolated {
                self?.firstUnreported = nil
                self?.onChange()
            }
        }
        pending = work
        let wait = min(0.08, max(0, 0.5 + first.timeIntervalSinceNow))
        DispatchQueue.main.asyncAfter(deadline: .now() + wait, execute: work)
    }
}
