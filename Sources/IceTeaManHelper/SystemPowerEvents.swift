import Foundation
import IOKit
import IOKit.pwr_mgt

/// Swift cannot import the `iokit_common_msg` macros, so the IOMessage.h values are spelled out.
enum SystemPowerMessage: UInt32 {
    case canSystemSleep = 0xE000_0270
    case systemWillSleep = 0xE000_0280
    case systemWillNotSleep = 0xE000_0290
    case systemHasPoweredOn = 0xE000_0300
    case systemWillRestart = 0xE000_0310
    case systemWillPowerOn = 0xE000_0320
    case systemWillPowerOff = 0xE000_0250
}

final class SystemPowerEvents {
    private let handler: (SystemPowerMessage) -> Void
    private var rootPort: io_connect_t = 0
    private var notifyPort: IONotificationPortRef?
    private var notifier: io_object_t = 0

    init(handler: @escaping (SystemPowerMessage) -> Void) {
        self.handler = handler
    }

    func start() -> Bool {
        let context = Unmanaged.passUnretained(self).toOpaque()
        rootPort = IORegisterForSystemPower(context, &notifyPort, { context, _, messageType, argument in
            guard let context else { return }
            Unmanaged<SystemPowerEvents>.fromOpaque(context).takeUnretainedValue().receive(messageType, argument)
        }, &notifier)
        guard rootPort != 0, let notifyPort else { return false }
        CFRunLoopAddSource(CFRunLoopGetMain(), IONotificationPortGetRunLoopSource(notifyPort).takeUnretainedValue(), .defaultMode)
        return true
    }

    private func receive(_ messageType: natural_t, _ argument: UnsafeMutableRawPointer?) {
        let message = SystemPowerMessage(rawValue: messageType)
        if let message {
            handler(message)
        }
        if message == .canSystemSleep || message == .systemWillSleep {
            IOAllowPowerChange(rootPort, Int(bitPattern: argument))
        }
    }
}
