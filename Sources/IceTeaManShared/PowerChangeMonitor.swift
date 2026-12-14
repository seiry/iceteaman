import Foundation
import IOKit
import IOKit.ps

/// Fires on power source changes (plug, unplug, battery level) and on lid open or close.
public final class PowerChangeMonitor {
    public enum Change: String {
        case powerSource = "power source change"
        case lid = "lid change"
    }

    /// `kIOPMMessageClamshellStateChange`: Swift cannot import the `iokit_family_msg` macro.
    private static let clamshellStateChange: UInt32 = 0xE003_4100

    private let handler: (Change) -> Void
    private var notifyPort: IONotificationPortRef?
    private var interest: io_object_t = 0

    public init(handler: @escaping (Change) -> Void) {
        self.handler = handler
    }

    public func start() {
        let context = Unmanaged.passUnretained(self).toOpaque()
        if let source = IOPSNotificationCreateRunLoopSource({ context in
            guard let context else { return }
            Unmanaged<PowerChangeMonitor>.fromOpaque(context).takeUnretainedValue().handler(.powerSource)
        }, context)?.takeRetainedValue() {
            CFRunLoopAddSource(CFRunLoopGetMain(), source, .defaultMode)
        }

        let rootDomain = IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching("IOPMrootDomain"))
        guard rootDomain != 0, let port = IONotificationPortCreate(kIOMainPortDefault) else { return }
        defer { IOObjectRelease(rootDomain) }
        notifyPort = port
        CFRunLoopAddSource(CFRunLoopGetMain(), IONotificationPortGetRunLoopSource(port).takeUnretainedValue(), .defaultMode)
        IOServiceAddInterestNotification(port, rootDomain, kIOGeneralInterest, { context, _, messageType, _ in
            guard let context, messageType == PowerChangeMonitor.clamshellStateChange else { return }
            Unmanaged<PowerChangeMonitor>.fromOpaque(context).takeUnretainedValue().handler(.lid)
        }, context, &interest)
    }
}
