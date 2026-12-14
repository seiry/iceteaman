import Foundation
import Security

public enum DoppioIdentity {
    public static let version = "0.1.0"
    public static let appBundleIdentifier = "dev.seiry.doppio"
    public static let helperIdentifier = "dev.seiry.doppio.helper"
    public static let helperPlistName = "dev.seiry.doppio.helper.plist"
    public static let machServiceName = helperIdentifier
    public static let logSubsystem = "dev.seiry.doppio"
}

public enum CodeSigning {
    /// Pins the peer to our own signing team; ad-hoc builds have no team, so they can only pin the identifier.
    public static func requirement(forPeer identifier: String) -> String {
        guard let team = ownTeamIdentifier() else { return "identifier \"\(identifier)\"" }
        return "anchor apple generic and identifier \"\(identifier)\" and certificate leaf[subject.OU] = \"\(team)\""
    }

    public static func ownTeamIdentifier() -> String? {
        var code: SecCode?
        guard SecCodeCopySelf([], &code) == errSecSuccess, let code else { return nil }
        var staticCode: SecStaticCode?
        guard SecCodeCopyStaticCode(code, [], &staticCode) == errSecSuccess, let staticCode else { return nil }
        var info: CFDictionary?
        let flags = SecCSFlags(rawValue: kSecCSSigningInformation)
        guard SecCodeCopySigningInformation(staticCode, flags, &info) == errSecSuccess else { return nil }
        return (info as? [String: Any])?[kSecCodeInfoTeamIdentifier as String] as? String
    }
}
