import DoppioShared
import Foundation

final class HelperService: NSObject, HelperProtocol {
    private let enforcer: Enforcer

    init(enforcer: Enforcer) {
        self.enforcer = enforcer
    }

    func fetchStatus(reply: @escaping (Data?) -> Void) {
        DispatchQueue.main.async {
            reply(try? self.enforcer.reconcile().encoded())
        }
    }

    func applySettings(_ settings: Data, reply: @escaping (Data?) -> Void) {
        DispatchQueue.main.async {
            guard let decoded = try? JSONDecoder().decode(Settings.self, from: settings) else {
                reply(nil)
                return
            }
            reply(try? self.enforcer.update(decoded).encoded())
        }
    }
}

final class ListenerDelegate: NSObject, NSXPCListenerDelegate {
    private let service: HelperService
    private let clientRequirement = CodeSigning.requirement(forPeer: DoppioIdentity.appBundleIdentifier)

    init(service: HelperService) {
        self.service = service
    }

    func listener(_ listener: NSXPCListener, shouldAcceptNewConnection connection: NSXPCConnection) -> Bool {
        connection.setCodeSigningRequirement(clientRequirement)
        connection.exportedInterface = NSXPCInterface(with: HelperProtocol.self)
        connection.exportedObject = service
        connection.resume()
        return true
    }
}

let enforcer = Enforcer()
let listenerDelegate = ListenerDelegate(service: HelperService(enforcer: enforcer))
let listener = NSXPCListener(machServiceName: DoppioIdentity.machServiceName)
listener.delegate = listenerDelegate
listener.resume()

signal(SIGTERM, SIG_IGN)
let termination = DispatchSource.makeSignalSource(signal: SIGTERM, queue: .main)
termination.setEventHandler {
    enforcer.relinquish()
    exit(0)
}
termination.resume()

enforcer.start()
RunLoop.main.run()
