import Cocoa
import Carbon.HIToolbox

// Probe: can a background agent-style app register a global hotkey? (Carbon RegisterEventHotKey works without Accessibility)
let app = NSApplication.shared
app.setActivationPolicy(.accessory)

var hotKeyRef: EventHotKeyRef?
let hotKeyID = EventHotKeyID(signature: OSType(0x4C584C53), id: 1)  // 'LXLS'
let status = RegisterEventHotKey(UInt32(kVK_ANSI_L), UInt32(cmdKey | optionKey), hotKeyID, GetApplicationEventTarget(), 0, &hotKeyRef)
print("RegisterEventHotKey(Cmd+Opt+L) status:", status, status == noErr ? "OK" : "FAILED")

// install handler
class Handler: NSObject {
    var fired = 0
}
let h = Handler()
var eventType = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
InstallEventHandler(GetApplicationEventTarget(), { (_, event, userData) -> OSStatus in
    let obj = Unmanaged<Handler>.fromOpaque(userData!).takeUnretainedValue()
    obj.fired += 1
    print("  [hotkey fired #\(obj.fired)]")
    return noErr
}, 1, &eventType, Unmanaged.passUnretained(h).toOpaque(), nil)

// synthesize the hotkey press via CGEvent to prove it fires while another app is frontmost
DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
    print("posting Cmd+Opt+L via CGEvent (simulating user pressing it in another app)")
    let src = CGEventSource(stateID: .hidSystemState)
    let d = CGEvent(keyboardEventSource: src, virtualKey: 37, keyDown: true)  // kVK_ANSI_L = 37
    d?.flags = [.maskCommand, .maskAlternate]
    let u = CGEvent(keyboardEventSource: src, virtualKey: 37, keyDown: false)
    u?.flags = [.maskCommand, .maskAlternate]
    d?.post(tap: .cghidEventTap); u?.post(tap: .cghidEventTap)
}
DispatchQueue.main.asyncAfter(deadline: .now() + 2.2) {
    print(h.fired > 0 ? "GLOBAL HOTKEY WORKS ✅" : "GLOBAL HOTKEY DID NOT FIRE ❌")
    exit(0)
}
app.run()
