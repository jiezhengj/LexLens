import Cocoa
import ScreenCaptureKit

final class AppDelegate: NSObject, NSApplicationDelegate {
    var win: NSWindow!
    func applicationDidFinishLaunching(_ n: Notification) {
        NSApp.setActivationPolicy(.accessory)
        let primary = NSScreen.screens[0]
        win = NSWindow(contentRect: NSRect(x: 300, y: 300, width: 600, height: 300),
                       styleMask: [.borderless], backing: .buffered, defer: false)
        win.level = .screenSaver
        win.isOpaque = true
        win.hasShadow = false
        win.ignoresMouseEvents = true
        win.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
        let v = NSView(frame: NSRect(x: 0, y: 0, width: 600, height: 300))
        v.wantsLayer = true
        v.layer?.backgroundColor = NSColor(red: 0, green: 1, blue: 0, alpha: 1).cgColor
        win.contentView = v
        win.orderFrontRegardless()

        BLOCK: do { }   // placeholder
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
            if let te = NSWorkspace.shared.runningApplications.first(where: { $0.bundleIdentifier == "com.apple.TextEdit" }) { te.activate() }
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 3.0) {
            let list = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]] ?? []
            let mine = self.win.windowNumber
            var idx = -1
            for (i, w) in list.enumerated() where (w[kCGWindowNumber as String] as? Int ?? -1) == mine { idx = i }
            print("frontmost:", NSWorkspace.shared.frontmostApplication?.localizedName ?? "?")
            print("overlay windowNumber=\(mine) index in front-to-back order: \(idx) (total \(list.count))")
            if idx >= 0 { print("windows above overlay:", list.prefix(idx).compactMap { $0[kCGWindowOwnerName as String] as? String }) }
            else { print("overlay NOT in on-screen window list") }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { self.capture() }
        }
    }
    func capture() {
        let primary = NSScreen.screens[0]
        Task {
            do {
                let c = try await SCShareableContent.excludingDesktopWindows(false, onScreenWindowsOnly: true)
                var chosen: SCDisplay?
                let id = primary.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? CGDirectDisplayID
                for d in c.displays where d.displayID == id { chosen = d }
                guard let d = chosen else { print("no matching display"); exit(0) }
                let cfg = SCStreamConfiguration(); cfg.width = d.width; cfg.height = d.height
                let img = try await SCScreenshotManager.captureImage(contentFilter: SCContentFilter(display: d, excludingWindows: []), configuration: cfg)
                let H = Double(primary.frame.height)
                let ix = 600, iy = Int(H - 450)
                var green = false
                if let cr = img.cropping(to: CGRect(x: ix, y: iy, width: 1, height: 1)),
                   let data = cr.dataProvider?.data, let px = CFDataGetBytePtr(data) {
                    print("pixel at overlay centre (image \(ix),\(iy)): R=\(px[0]) G=\(px[1]) B=\(px[2])")
                    green = px[1] > 200 && px[0] < 80
                }
                print(green ? "OVERLAY VISIBLE ABOVE FRONTMOST APP ✅" : "OVERLAY NOT VISIBLE ❌")
                try NSBitmapImageRep(cgImage: img).representation(using: .png, properties: [:])?
                    .write(to: URL(fileURLWithPath: "/tmp/final_overlay.png"))
            } catch { print("ERR:", error) }
            exit(0)
        }
    }
}
let app = NSApplication.shared
let dg = AppDelegate()
app.delegate = dg
app.run()
