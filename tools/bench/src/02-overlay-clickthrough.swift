import Cocoa

let mode = CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "pass"
final class Probe: NSView {
    var hits = 0
    override func mouseDown(with e: NSEvent) { hits += 1 }
    override func hitTest(_ p: NSPoint) -> NSView? { return self }
}
final class Target: NSObject {
    var clicked = 0
    @objc func hit(_ s: Any?) { clicked += 1 }
}
let app = NSApplication.shared
app.setActivationPolicy(.regular)
let t = Target()
let target = NSWindow(contentRect: NSRect(x: 200, y: 300, width: 600, height: 400),
                      styleMask: [.titled], backing: .buffered, defer: false)
let btn = NSButton(title: "Click", target: t, action: #selector(Target.hit(_:)))
btn.frame = NSRect(x: 200, y: 150, width: 160, height: 44)
target.contentView!.addSubview(btn)
target.makeKeyAndOrderFront(nil)
app.activate(ignoringOtherApps: true)

let overlay = NSWindow(contentRect: NSScreen.screens[0].frame, styleMask: [.borderless], backing: .buffered, defer: false)
overlay.level = .screenSaver
overlay.backgroundColor = NSColor.systemBlue.withAlphaComponent(0.2)
overlay.isOpaque = false
let probe = Probe(frame: NSScreen.screens[0].frame)
overlay.contentView = probe
let pass = (mode == "pass")
overlay.ignoresMouseEvents = pass
overlay.orderFrontRegardless()

let r = target.convertToScreen(target.contentView!.convert(btn.frame, to: nil))
let H = NSScreen.screens[0].frame.height
let p = CGPoint(x: r.midX, y: H - r.midY)
print("mode=\(mode) ignoresMouseEvents=\(overlay.ignoresMouseEvents)")
print(String(format: "btn screen(bottom-left)=%.0f,%.0f %.0fx%.0f  click at %.0f,%.0f (top-left)", r.minX, r.minY, r.width, r.height, p.x, p.y))
print("target frame(bottom-left):", target.frame, " overlay frame:", overlay.frame)

DispatchQueue.main.asyncAfter(deadline: .now() + 1.3) {
    let src = CGEventSource(stateID: .hidSystemState)
    CGEvent(mouseEventSource: src, mouseType: .mouseMoved, mouseCursorPosition: p, mouseButton: .left)?.post(tap: .cghidEventTap)
    Thread.sleep(forTimeInterval: 0.2)
    CGEvent(mouseEventSource: src, mouseType: .leftMouseDown, mouseCursorPosition: p, mouseButton: .left)?.post(tap: .cghidEventTap)
    Thread.sleep(forTimeInterval: 0.1)
    CGEvent(mouseEventSource: src, mouseType: .leftMouseUp, mouseCursorPosition: p, mouseButton: .left)?.post(tap: .cghidEventTap)
    DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
        print("  RESULT: overlay mouseDown=\(probe.hits)  buttonFired=\(t.clicked)")
        if pass { print("  => \(t.clicked > 0 && probe.hits == 0 ? "PASS-THROUGH CONFIRMED ✅" : "NOT CONFIRMED ❌")") }
        else { print("  => \(probe.hits > 0 && t.clicked == 0 ? "BLOCKING CONFIRMED (control valid) ✅" : "control invalid ❌")") }
        exit(0)
    }
}
app.run()
