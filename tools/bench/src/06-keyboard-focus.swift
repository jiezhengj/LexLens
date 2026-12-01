import Cocoa
import ApplicationServices

func attr(_ el: AXUIElement, _ n: String) -> (AXError, CFTypeRef?) {
    var v: CFTypeRef?; let e = AXUIElementCopyAttributeValue(el, n as CFString, &v); return (e, v)
}
final class DG: NSObject, NSApplicationDelegate {
    var win: NSWindow!
    func applicationDidFinishLaunching(_ n: Notification) {
        NSApp.setActivationPolicy(.accessory)
        win = NSWindow(contentRect: NSRect(x: 100, y: 100, width: 500, height: 200), styleMask: [.borderless], backing: .buffered, defer: false)
        win.level = .screenSaver
        win.isOpaque = false
        win.backgroundColor = NSColor(red: 1, green: 1, blue: 0, alpha: 0.25)
        win.ignoresMouseEvents = true
        win.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
        win.orderFrontRegardless()
        print("overlay up. key window of our app:", win.isKeyWindow, " our app active:", NSApp.isActive)
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) { self.measure() }
    }
    func measure() {
        guard let te = NSWorkspace.shared.runningApplications.first(where: { $0.bundleIdentifier == "com.apple.TextEdit" }) else { print("no TextEdit"); exit(0) }
        te.activate()
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) {
            let app = AXUIElementCreateApplication(te.processIdentifier)
            guard let f = attr(app, kAXFocusedUIElementAttribute).1 else { print("no focus"); exit(0) }
            let el = f as! AXUIElement
            let before = (attr(el, kAXValueAttribute as String).1 as? String)?.count ?? -1
            // type "测试ABC" via CGEvent unicode
            let src = CGEventSource(stateID: .hidSystemState)
            for scalar in "测试ABC".unicodeScalars {
                var ch = UniChar(scalar.value > 0xFFFF ? 0x20 : scalar.value)
                let d = CGEvent(keyboardEventSource: src, virtualKey: 0, keyDown: true)
                d?.keyboardSetUnicodeString(stringLength: 1, unicodeString: &ch); d?.post(tap: .cghidEventTap)
                let u = CGEvent(keyboardEventSource: src, virtualKey: 0, keyDown: false)
                u?.keyboardSetUnicodeString(stringLength: 1, unicodeString: &ch); u?.post(tap: .cghidEventTap)
                Thread.sleep(forTimeInterval: 0.05)
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
                let after = (attr(el, kAXValueAttribute as String).1 as? String)?.count ?? -1
                print("TextEdit char count before=\(before) after=\(after) delta=\(after - before)")
                print(after > before ? "键盘输入未被覆盖层打断 ✅" : "输入被吃掉了 ❌")
                exit(0)
            }
        }
    }
}
let app = NSApplication.shared
let dg = DG(); app.delegate = dg; app.run()
