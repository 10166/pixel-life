import AppKit
import Carbon.HIToolbox

/// Register just two discrete hot keys. No event tap or keyboard permission is required.
@MainActor
final class Shortcuts {
    private var keyRef: EventHotKeyRef?
    private var escRef: EventHotKeyRef?
    private var handler: EventHandlerRef?
    var pressed: (() -> Void)?
    var escape: (() -> Void)?
    static let labels = ["关闭","⌃⌥ R","⌃⌥ L","⌃⌥ 空格"]
    private static let signature: OSType = 0x504C4946
    init() {
        var kind = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        InstallEventHandler(GetApplicationEventTarget(), { _, event, context in
            guard let event, let context else { return OSStatus(eventNotHandledErr) }
            var key = EventHotKeyID()
            let status = GetEventParameter(event, EventParamName(kEventParamDirectObject),
                                           EventParamType(typeEventHotKeyID), nil,
                                           MemoryLayout<EventHotKeyID>.size, nil, &key)
            guard status == noErr else { return status }
            let id = key.id
            let keys = Unmanaged<Shortcuts>.fromOpaque(context).takeUnretainedValue()
            MainActor.assumeIsolated {
                if id == 1 { keys.pressed?() }
                else if id == 2 { keys.escape?() }
            }
            return noErr
        }, 1, &kind, Unmanaged.passUnretained(self).toOpaque(), &handler)
    }
    @discardableResult func configure(_ index: Int) -> Bool {
        if let keyRef { UnregisterEventHotKey(keyRef); self.keyRef = nil }
        guard index > 0 && index < Self.labels.count else { return true }
        let code = [0,kVK_ANSI_R,kVK_ANSI_L,kVK_Space][index]
        return RegisterEventHotKey(UInt32(code), UInt32(controlKey | optionKey),
                                   EventHotKeyID(signature:Self.signature, id:1), GetApplicationEventTarget(),
                                   0, &keyRef) == noErr
    }
    func cancelKey(_ enabled: Bool) {
        if let escRef { UnregisterEventHotKey(escRef); self.escRef = nil }
        if enabled {
            RegisterEventHotKey(UInt32(kVK_Escape), 0, EventHotKeyID(signature:Self.signature, id:2),
                                GetApplicationEventTarget(), 0, &escRef)
        }
    }
    func stop() {
        cancelKey(false)
        configure(0)
        if let handler { RemoveEventHandler(handler); self.handler = nil }
    }
}
