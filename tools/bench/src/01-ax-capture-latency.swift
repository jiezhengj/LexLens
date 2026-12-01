import Cocoa
import ApplicationServices

func attr(_ el: AXUIElement, _ n: String) -> (AXError, CFTypeRef?) {
    var v: CFTypeRef?; let e = AXUIElementCopyAttributeValue(el, n as CFString, &v); return (e, v)
}
func focusedTextArea(_ bid: String) -> AXUIElement? {
    guard let a = NSWorkspace.shared.runningApplications.first(where: { $0.bundleIdentifier == bid }) else { return nil }
    let app = AXUIElementCreateApplication(a.processIdentifier)
    guard let f = attr(app, kAXFocusedUIElementAttribute).1 else { return nil }
    return (f as! AXUIElement)
}
// drive TextEdit: select chars 1..40 via AX, then read back AXSelectedText
guard let area = focusedTextArea("com.apple.TextEdit") else { print("no TextEdit text area"); exit(1) }
var range = CFRange(location: 0, length: 40)
let rv = AXValueCreate(.cfRange, &range)!
let se = AXUIElementSetAttributeValue(area, kAXSelectedTextRangeAttribute as CFString, rv)
print("set selection err:", se.rawValue)

let t_cap = DispatchTime.now()
guard let sel = attr(area, "AXSelectedText").1 as? String, !sel.isEmpty else { print("no selected text"); exit(2) }
let capMs = Double(DispatchTime.now().uptimeNanoseconds - t_cap.uptimeNanoseconds)/1_000_000
print(String(format: "captured %d chars in %.2f ms: %@", sel.count, capMs, String(sel.prefix(40)) as NSString))

// per-char bounds for alignment
let t_b = DispatchTime.now()
var ok = 0
for i in 0..<min(60, sel.count) {
    var r = CFRange(location: i, length: 1)
    var out: CFTypeRef?
    if let v = AXValueCreate(.cfRange, &r),
       AXUIElementCopyParameterizedAttributeValue(area, kAXBoundsForRangeParameterizedAttribute as CFString, v, &out) == .success { ok += 1 }
}
let bMs = Double(DispatchTime.now().uptimeNanoseconds - t_b.uptimeNanoseconds)/1_000_000
print(String(format: "bounds for %d chars: %d ok, %.2f ms total (%.3f ms/char)", min(60,sel.count), ok, bMs, bMs/Double(min(60,sel.count))))

// overlay first frame
final class V: NSView {
    var s = ""
    override func draw(_ d: NSRect) {
        NSColor.white.setFill(); bounds.fill()
        let p = NSMutableParagraphStyle(); p.lineSpacing = 10
        NSAttributedString(string: s, attributes: [.font: NSFont.systemFont(ofSize: 22), .kern: 3, .paragraphStyle: p, .foregroundColor: NSColor.black])
            .draw(with: NSRect(x: 20, y: 20, width: bounds.width-40, height: bounds.height-40), options: [.usesLineFragmentOrigin, .usesFontLeading])
    }
}
let app = NSApplication.shared
app.setActivationPolicy(.accessory)
var wf = CGRect.zero
if let f = attr(area, "AXFrame").1 { AXValueGetValue(f as! AXValue, .cgRect, &wf) }
let H = NSScreen.screens[0].frame.height
let win = NSWindow(contentRect: NSRect(x: wf.minX, y: H - wf.minY - 300, width: min(760, wf.width), height: 300),
                   styleMask: [.borderless], backing: .buffered, defer: false)
win.level = .screenSaver; win.isOpaque = false; win.hasShadow = true
win.ignoresMouseEvents = true
win.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]
let v = V(frame: win.contentLayoutRect); v.s = sel; win.contentView = v
let t0 = DispatchTime.now()
win.orderFrontRegardless(); v.display()
let ms = Double(DispatchTime.now().uptimeNanoseconds - t0.uptimeNanoseconds)/1_000_000
print(String(format: "overlay first frame: %.2f ms", ms))
print(String(format: "TOTAL capture->visible: %.2f ms", capMs + bMs + ms))
Thread.sleep(forTimeInterval: 1.5)
print("visible:", win.isVisible)
win.orderOut(nil)
print("clean exit")
