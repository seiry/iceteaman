import IceTeaManShared
import Foundation
import os

/// Plain daily files next to the unified log, because a busy Mac keeps only hours of unified log history.
final class HelperLog {
    enum Category: String {
        case start, stop, observe, decision, apply, external, power, heartbeat, settings, client, error
    }

    private let logger = Logger(subsystem: AppIdentity.logSubsystem, category: "helper")
    private let lock = NSLock()
    private let timestamp: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd HH:mm:ss.SSS"
        return formatter
    }()
    private var currentFileName: String?

    func write(_ category: Category, _ message: String) {
        lock.lock()
        defer { lock.unlock() }
        let now = Date()
        let line = "\(timestamp.string(from: now)) [\(category.rawValue)] \(message)\n"
        if category == .error || category == .external {
            logger.error("[\(category.rawValue, privacy: .public)] \(message, privacy: .public)")
        } else {
            logger.notice("[\(category.rawValue, privacy: .public)] \(message, privacy: .public)")
        }
        let url = LogRetention.currentFile(now: now)
        if url.lastPathComponent != currentFileName {
            currentFileName = url.lastPathComponent
            purgeExpired(now: now)
        }
        append(line, to: url)
    }

    private func append(_ line: String, to url: URL) {
        try? FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        guard let handle = try? FileHandle(forWritingTo: url) else {
            try? Data(line.utf8).write(to: url)
            return
        }
        defer { try? handle.close() }
        _ = try? handle.seekToEnd()
        try? handle.write(contentsOf: Data(line.utf8))
    }

    private func purgeExpired(now: Date) {
        let manager = FileManager.default
        let urls = (try? manager.contentsOfDirectory(at: LogRetention.directory, includingPropertiesForKeys: [.contentModificationDateKey])) ?? []
        let files = urls.compactMap { url -> LogRetention.File? in
            guard let modified = try? url.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate else { return nil }
            return LogRetention.File(url: url, modified: modified)
        }
        let expired = LogRetention.expired(files, now: now, maxAge: LogRetention.defaultMaxAge)
        expired.forEach { try? manager.removeItem(at: $0) }
        guard !expired.isEmpty else { return }
        let names = expired.map(\.lastPathComponent).sorted().joined(separator: ", ")
        append("\(timestamp.string(from: now)) [start] deleted logs older than 3 days: \(names)\n", to: LogRetention.currentFile(now: now))
    }
}
