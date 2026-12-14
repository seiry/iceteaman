import Foundation
import Testing

struct LocalizationTests {
    static let languages = ["en", "zh-Hans"]
    static let resources = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        .appendingPathComponent("Resources")

    static func table(_ language: String) throws -> [String: String] {
        let url = resources.appendingPathComponent("\(language).lproj/Localizable.strings")
        let data = try Data(contentsOf: url)
        return try #require(PropertyListSerialization.propertyList(from: data, format: nil) as? [String: String])
    }

    static func placeholders(_ text: String) -> [String] {
        let regex = try! NSRegularExpression(pattern: "%(%|@|d)")
        return regex.matches(in: text, range: NSRange(text.startIndex..., in: text))
            .map { String(text[Range($0.range, in: text)!]) }
    }

    @Test func everyLanguageHasTheSameKeys() throws {
        let english = try Self.table("en")
        for language in Self.languages {
            let keys = Set(try Self.table(language).keys)
            #expect(keys == Set(english.keys), "\(language) keys differ from en")
        }
    }

    @Test(arguments: languages)
    func placeholdersMatchEnglish(language: String) throws {
        let english = try Self.table("en")
        for (key, value) in try Self.table(language) {
            #expect(Self.placeholders(value) == Self.placeholders(english[key] ?? ""), "\(language) \(key)")
        }
    }

    @Test func chineseIsActuallyTranslated() throws {
        let english = try Self.table("en")
        let chinese = try Self.table("zh-Hans")
        let untranslated = chinese.filter { key, value in value == english[key] && value.range(of: "\\p{Han}", options: .regularExpression) == nil }
        #expect(untranslated.isEmpty, "untranslated: \(untranslated.keys.sorted())")
    }

    @Test func everyKeyUsedInTheAppExists() throws {
        let sources = Self.resources.deletingLastPathComponent().appendingPathComponent("Sources/IceTeaMan")
        let files = try FileManager.default.contentsOfDirectory(at: sources, includingPropertiesForKeys: nil)
        let regex = try NSRegularExpression(pattern: #"localized\("([a-zA-Z.]+)""#)
        var used = Set<String>()
        for file in files where file.pathExtension == "swift" {
            let text = try String(contentsOf: file, encoding: .utf8)
            for match in regex.matches(in: text, range: NSRange(text.startIndex..., in: text)) {
                used.insert(String(text[Range(match.range(at: 1), in: text)!]))
            }
        }
        let missing = used.subtracting(try Self.table("en").keys)
        #expect(!used.isEmpty)
        #expect(missing.isEmpty, "missing: \(missing.sorted())")
    }
}
