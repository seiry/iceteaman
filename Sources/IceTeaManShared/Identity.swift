import Foundation
import CryptoKit
import Security

public enum AppIdentity {
    public static let displayName = "IceTea, Man!"
    public static let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "dev"
    public static let appBundleIdentifier = "dev.seiry.iceteaman"
    public static let helperIdentifier = "dev.seiry.iceteaman.helper"
    public static let helperPlistName = "dev.seiry.iceteaman.helper.plist"
    public static let machServiceName = helperIdentifier
    public static let logSubsystem = "dev.seiry.iceteaman"
}

public enum CodeSigning {
    /// Pins the peer to whatever signed us: the Apple team, else the same (self-signed) leaf certificate.
    /// Ad-hoc builds have neither, so they can only pin the identifier.
    public static func requirement(forPeer identifier: String) -> String {
        let info = ownSigningInformation()
        if let team = info[kSecCodeInfoTeamIdentifier as String] as? String {
            return "anchor apple generic and identifier \"\(identifier)\" and certificate leaf[subject.OU] = \"\(team)\""
        }
        if let leaf = (info[kSecCodeInfoCertificates as String] as? [SecCertificate])?.first {
            let digest = Insecure.SHA1.hash(data: SecCertificateCopyData(leaf) as Data)
            let hex = digest.map { String(format: "%02X", $0) }.joined()
            return "identifier \"\(identifier)\" and certificate leaf = H\"\(hex)\""
        }
        return "identifier \"\(identifier)\""
    }

    private static func ownSigningInformation() -> [String: Any] {
        var code: SecCode?
        guard SecCodeCopySelf([], &code) == errSecSuccess, let code else { return [:] }
        var staticCode: SecStaticCode?
        guard SecCodeCopyStaticCode(code, [], &staticCode) == errSecSuccess, let staticCode else { return [:] }
        var info: CFDictionary?
        let flags = SecCSFlags(rawValue: kSecCSSigningInformation)
        guard SecCodeCopySigningInformation(staticCode, flags, &info) == errSecSuccess else { return [:] }
        return info as? [String: Any] ?? [:]
    }
}
