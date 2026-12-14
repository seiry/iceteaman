import IceTeaManShared
import Foundation

struct SettingsStore {
    let url = URL(fileURLWithPath: "/Library/Application Support/IceTeaMan/settings.json")

    func load() -> Settings {
        Settings.decode(try? Data(contentsOf: url))
    }

    func save(_ settings: Settings) throws {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try settings.encoded().write(to: url, options: .atomic)
    }
}
