import DoppioShared
import Foundation
import Security
import ServiceManagement

typealias ServiceManagementStatus = SMAppService.Status

enum HelperState {
    case notInstalled
    case needsApproval
    case unreachable(String)
    case running(HelperStatus)
}

enum HelperClientError: LocalizedError {
    case badReply
    case timedOut

    var errorDescription: String? {
        switch self {
        case .badReply: return localized("error.badReply")
        case .timedOut: return localized("error.timedOut")
        }
    }
}

final class HelperClient {
    private static let replyTimeout: TimeInterval = 3
    private static let registeredHashKey = "registeredHelperCDHash"

    private let service = SMAppService.daemon(plistName: DoppioIdentity.helperPlistName)
    private var connection: NSXPCConnection?

    var registration: SMAppService.Status { service.status }

    func install() throws {
        try service.register()
        UserDefaults.standard.set(Self.bundledHelperHash(), forKey: Self.registeredHashKey)
    }

    func uninstall() throws {
        connection?.invalidate()
        connection = nil
        try service.unregister()
        UserDefaults.standard.removeObject(forKey: Self.registeredHashKey)
    }

    /// Ad-hoc builds have no team ID, so launchd pins the helper's cdhash at registration and refuses
    /// a rebuilt helper (exit 78) until it is registered again.
    func reregisterIfHelperChanged() -> Bool {
        guard registration == .enabled || registration == .requiresApproval, let current = Self.bundledHelperHash() else { return false }
        guard let registered = UserDefaults.standard.string(forKey: Self.registeredHashKey) else {
            UserDefaults.standard.set(current, forKey: Self.registeredHashKey)
            return false
        }
        guard registered != current else { return false }
        try? uninstall()
        try? install()
        return true
    }

    private static func bundledHelperHash() -> String? {
        let url = Bundle.main.bundleURL.appendingPathComponent("Contents/MacOS/DoppioHelper") as CFURL
        var code: SecStaticCode?
        guard SecStaticCodeCreateWithPath(url, [], &code) == errSecSuccess, let code else { return nil }
        var info: CFDictionary?
        guard SecCodeCopySigningInformation(code, SecCSFlags(rawValue: kSecCSSigningInformation), &info) == errSecSuccess,
              let hash = (info as? [String: Any])?[kSecCodeInfoUnique as String] as? Data else { return nil }
        return hash.map { String(format: "%02x", $0) }.joined()
    }

    func openApprovalSettings() {
        SMAppService.openSystemSettingsLoginItems()
    }

    func fetchState(_ completion: @escaping (HelperState) -> Void) {
        switch service.status {
        case .notRegistered, .notFound:
            completion(.notInstalled)
            return
        case .requiresApproval:
            completion(.needsApproval)
            return
        case .enabled:
            break
        @unknown default:
            break
        }
        call({ $0.fetchStatus(reply: $1) }, completion: completion)
    }

    func apply(_ settings: Settings, completion: @escaping (HelperState) -> Void) {
        guard let data = try? settings.encoded() else {
            completion(.unreachable(HelperClientError.badReply.localizedDescription))
            return
        }
        call({ $0.applySettings(data, reply: $1) }, completion: completion)
    }

    private func call(_ request: (HelperProtocol, @escaping (Data?) -> Void) -> Void, completion: @escaping (HelperState) -> Void) {
        var finished = false
        let finish: (HelperState) -> Void = { state in
            DispatchQueue.main.async {
                guard !finished else { return }
                finished = true
                if case .unreachable = state {
                    self.connection?.invalidate()
                    self.connection = nil
                }
                completion(state)
            }
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + Self.replyTimeout) {
            finish(.unreachable(HelperClientError.timedOut.localizedDescription))
        }
        let proxy = activeConnection().remoteObjectProxyWithErrorHandler { error in
            finish(.unreachable(error.localizedDescription))
        }
        guard let helper = proxy as? HelperProtocol else {
            finish(.unreachable(HelperClientError.badReply.localizedDescription))
            return
        }
        request(helper) { data in
            guard let status = HelperStatus.decode(data) else {
                finish(.unreachable(HelperClientError.badReply.localizedDescription))
                return
            }
            finish(.running(status))
        }
    }

    private func activeConnection() -> NSXPCConnection {
        if let connection { return connection }
        let connection = NSXPCConnection(machServiceName: DoppioIdentity.machServiceName, options: .privileged)
        connection.remoteObjectInterface = NSXPCInterface(with: HelperProtocol.self)
        connection.setCodeSigningRequirement(CodeSigning.requirement(forPeer: DoppioIdentity.helperIdentifier))
        connection.invalidationHandler = { [weak self] in
            DispatchQueue.main.async { self?.connection = nil }
        }
        connection.resume()
        self.connection = connection
        return connection
    }
}
