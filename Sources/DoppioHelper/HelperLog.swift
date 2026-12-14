import DoppioShared
import Foundation
import os

/// Transitions also go to a plain file because the unified log on a busy Mac keeps only hours of history.
struct HelperLog {
    private let logger = Logger(subsystem: DoppioIdentity.logSubsystem, category: "helper")
    private let fileURL = URL(fileURLWithPath: "/Library/Logs/Doppio/helper.log")
    private let formatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd HH:mm:ss"
        return formatter
    }()

    func write(_ message: String) {
        logger.notice("\(message, privacy: .public)")
        let line = "\(formatter.string(from: Date())) \(message)\n"
        try? FileManager.default.createDirectory(at: fileURL.deletingLastPathComponent(), withIntermediateDirectories: true)
        guard let handle = try? FileHandle(forWritingTo: fileURL) else {
            try? Data(line.utf8).write(to: fileURL)
            return
        }
        defer { try? handle.close() }
        _ = try? handle.seekToEnd()
        try? handle.write(contentsOf: Data(line.utf8))
    }
}
