import DoppioShared
import Foundation

final class HelperService: NSObject, HelperProtocol {
    private let enforcer: Enforcer
    private let log: HelperLog

    init(enforcer: Enforcer, log: HelperLog) {
        self.enforcer = enforcer
        self.log = log
    }

    func fetchStatus(reply: @escaping (Data?) -> Void) {
        DispatchQueue.main.async {
            reply(try? self.enforcer.reconcile(trigger: "app status request").encoded())
        }
    }

    func applySettings(_ settings: Data, reply: @escaping (Data?) -> Void) {
        let clientPID = NSXPCConnection.current()?.processIdentifier ?? 0
        DispatchQueue.main.async {
            guard let decoded = try? JSONDecoder().decode(Settings.self, from: settings) else {
                self.log.write(.error, "rejected unreadable settings from pid \(clientPID)")
                reply(nil)
                return
            }
            do {
                reply(try self.enforcer.update(decoded, clientPID: clientPID).encoded())
            } catch {
                self.log.write(.error, "could not save settings: \(error)")
                reply(nil)
            }
        }
    }
}

final class ListenerDelegate: NSObject, NSXPCListenerDelegate {
    private let service: HelperService
    private let log: HelperLog
    private let clientRequirement = CodeSigning.requirement(forPeer: DoppioIdentity.appBundleIdentifier)

    init(service: HelperService, log: HelperLog) {
        self.service = service
        self.log = log
    }

    func listener(_ listener: NSXPCListener, shouldAcceptNewConnection connection: NSXPCConnection) -> Bool {
        log.write(.client, "connection from pid \(connection.processIdentifier) uid \(connection.effectiveUserIdentifier), requiring: \(clientRequirement)")
        connection.setCodeSigningRequirement(clientRequirement)
        connection.exportedInterface = NSXPCInterface(with: HelperProtocol.self)
        connection.exportedObject = service
        connection.resume()
        return true
    }
}

let log = HelperLog()
let enforcer = Enforcer(log: log)
let listenerDelegate = ListenerDelegate(service: HelperService(enforcer: enforcer, log: log), log: log)
let listener = NSXPCListener(machServiceName: DoppioIdentity.machServiceName)
listener.delegate = listenerDelegate
listener.resume()

signal(SIGTERM, SIG_IGN)
let termination = DispatchSource.makeSignalSource(signal: SIGTERM, queue: .main)
termination.setEventHandler {
    enforcer.relinquish(signal: "SIGTERM")
    exit(0)
}
termination.resume()

enforcer.start()
RunLoop.main.run()
