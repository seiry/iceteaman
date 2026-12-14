import DoppioShared
import Foundation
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

    var errorDescription: String? { "The helper sent an unreadable reply." }
}

final class HelperClient {
    private let service = SMAppService.daemon(plistName: DoppioIdentity.helperPlistName)
    private var connection: NSXPCConnection?

    var registration: SMAppService.Status { service.status }

    func install() throws {
        try service.register()
    }

    func uninstall() throws {
        connection?.invalidate()
        connection = nil
        try service.unregister()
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
        let proxy = activeConnection().remoteObjectProxyWithErrorHandler { error in
            DispatchQueue.main.async {
                self.connection = nil
                completion(.unreachable(error.localizedDescription))
            }
        }
        guard let helper = proxy as? HelperProtocol else {
            completion(.unreachable(HelperClientError.badReply.localizedDescription))
            return
        }
        request(helper) { data in
            DispatchQueue.main.async {
                guard let status = HelperStatus.decode(data) else {
                    completion(.unreachable(HelperClientError.badReply.localizedDescription))
                    return
                }
                completion(.running(status))
            }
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
